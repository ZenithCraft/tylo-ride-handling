import 'package:cross_file/cross_file.dart';
import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/token_storage.dart';
import '../models/app_config.dart';
import '../models/preregistration.dart';

class AuthRepository {
  AuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStorage _tokens;

  /// Returns when the code has been sent. `destination` is normalised
  /// server-side, so the caller should use the returned value from then on.
  Future<String> requestOtp({required String channel, required String destination}) async {
    final res = await _api.post(
      '/auth/otp/request',
      body: {'channel': channel, 'destination': destination},
    );
    return res['destination'] as String;
  }

  /// Verifies the code and persists the session. Returns true for a brand-new
  /// account, which the UI uses to decide whether to show onboarding.
  Future<bool> verifyOtp({
    required String channel,
    required String destination,
    required String code,
    String? referralCode,
  }) async {
    final res = await _api.post('/auth/otp/verify', body: {
      'channel': channel,
      'destination': destination,
      'code': code,
      if (referralCode != null && referralCode.isNotEmpty) 'referralCode': referralCode,
    });

    await _tokens.save(
      accessToken: res['accessToken'] as String,
      refreshToken: res['refreshToken'] as String,
    );

    return res['isNewAccount'] as bool? ?? false;
  }

  /// Creates an account and persists the session.
  ///
  /// Returns whether the address is already verified — it never is at
  /// registration, but the same shape comes back from [signIn] and the social
  /// methods, where it can be either, so the caller has one thing to branch on.
  Future<bool> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? referralCode,
  }) async {
    final res = await _api.post('/auth/register', body: {
      'email': email,
      'password': password,
      'fullName': fullName,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (referralCode != null && referralCode.isNotEmpty) 'referralCode': referralCode,
    });
    return _persist(res);
  }

  Future<bool> signIn({required String email, required String password}) async {
    final res =
        await _api.post('/auth/login', body: {'email': email, 'password': password});
    return _persist(res);
  }

  /// Exchanges a provider identity token for a session. The token is verified
  /// server-side against the provider's keys — the app forwards it and asserts
  /// nothing about it.
  Future<bool> signInWithProvider({
    required String provider,
    required String idToken,
    String? fullName,
    String? referralCode,
  }) async {
    final res = await _api.post('/auth/$provider', body: {
      'idToken': idToken,
      if (fullName != null && fullName.isNotEmpty) 'fullName': fullName,
      if (referralCode != null && referralCode.isNotEmpty) 'referralCode': referralCode,
    });
    return _persist(res);
  }

  Future<void> resendVerificationEmail() =>
      _api.post('/auth/email/resend').then((_) {});

  /// Consumes a verification link. Public — the driver may follow it on a
  /// device that has never signed in.
  Future<void> confirmEmail(String token) =>
      _api.post('/auth/email/verify', body: {'token': token}).then((_) {});

  Future<void> requestPasswordReset(String email) =>
      _api.post('/auth/password/forgot', body: {'email': email}).then((_) {});

  Future<bool> _persist(Map<String, dynamic> res) async {
    await _tokens.save(
      accessToken: res['accessToken'] as String,
      refreshToken: res['refreshToken'] as String,
    );
    return res['emailVerified'] as bool? ?? false;
  }

  Future<void> logout() async {
    final refresh = await _tokens.readRefreshToken();
    if (refresh != null) {
      // Best-effort: a failed revoke must not trap the driver in a signed-in
      // state, so local credentials are cleared regardless.
      try {
        await _api.post('/auth/logout', body: {'refreshToken': refresh});
      } catch (_) {}
    }
    await _tokens.clear();
  }
}

class PreregistrationRepository {
  PreregistrationRepository(this._api);

  final ApiClient _api;

  Future<PreregistrationState> fetch() async =>
      PreregistrationState.fromJson(await _api.get('/preregistration/me'));

  Future<List<City>> cities() async {
    final list = await _api.getList('/cities');
    return list.map((e) => City.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<PreregistrationState> savePersonalInfo({
    required String firstName,
    required String lastName,
    required String cityId,
    String? email,
    String? phone,
  }) async =>
      PreregistrationState.fromJson(await _api.put('/preregistration/personal-info', body: {
        'firstName': firstName,
        'lastName': lastName,
        'cityId': cityId,
        if (email != null && email.isNotEmpty) 'email': email,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      }));

  Future<PreregistrationState> saveVehicle({
    required String make,
    required String model,
    required int year,
    String? colour,
    String? plate,
  }) async =>
      PreregistrationState.fromJson(await _api.put('/preregistration/vehicle', body: {
        'make': make,
        'model': model,
        'year': year,
        if (colour != null && colour.isNotEmpty) 'color': colour,
        if (plate != null && plate.isNotEmpty) 'plate': plate,
      }));

  /// Marks the verification step seen. Records no consent — see the backend
  /// controller and `VerificationScreen` for why.
  Future<PreregistrationState> acknowledgeVerification() async =>
      PreregistrationState.fromJson(
        await _api.post('/preregistration/verification/acknowledge'),
      );

  Future<PreregistrationState> submit() async =>
      PreregistrationState.fromJson(await _api.post('/preregistration/submit'));
}

class DocumentsRepository {
  DocumentsRepository(this._api, {http.Client? uploader})
      : _uploader = uploader ?? http.Client();

  final ApiClient _api;
  final http.Client _uploader;

  /// Uploads a document in three steps: ask the API for a presigned PUT, send
  /// the bytes straight to storage, then confirm.
  ///
  /// The bytes never transit the API — that keeps identity documents out of
  /// application logs and off the container's disk, and it is why a failed
  /// confirm leaves the document `missing` rather than falsely `uploaded`.
  ///
  /// Takes an [XFile] rather than a `dart:io` File: `dart:io` does not exist
  /// on the web, where `File.length()` throws `Unsupported operation:
  /// _Namespace`. XFile is the cross-platform handle image_picker already
  /// returns on every target.
  Future<void> upload({
    required DocumentType type,
    required XFile file,
    required String mimeType,
  }) async {
    final bytes = await file.readAsBytes();
    final size = bytes.length;

    final presigned = await _api.post(
      '/documents/${type.wire}/upload-url',
      body: {'mimeType': mimeType, 'sizeBytes': size},
    );

    final uploadUrl = presigned['uploadUrl'] as String;

    final res = await _uploader.put(
      Uri.parse(uploadUrl),
      headers: {'Content-Type': mimeType},
      body: bytes,
    );

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(
        statusCode: res.statusCode,
        code: 'UPLOAD_FAILED',
        message: 'The upload did not complete. Try again.',
      );
    }

    await _api.post('/documents/${type.wire}/complete');
  }
}

class AppConfigRepository {
  AppConfigRepository(this._api);

  final ApiClient _api;

  Future<AppConfig> fetch() async => AppConfig.fromJson(await _api.get('/app-config'));
}

class DevicesRepository {
  DevicesRepository(this._api);

  final ApiClient _api;

  /// Registers this device for launch notifications.
  ///
  /// The backend upserts on the token, so a phone that changes hands is
  /// reassigned rather than rejected, and re-registering on every launch is
  /// cheap and keeps `lastSeenAt` fresh.
  Future<void> register({
    required String token,
    required String platform,
    String? locale,
    String? appVersion,
  }) =>
      _api.post('/devices', body: {
        'token': token,
        'platform': platform,
        if (locale != null) 'locale': locale,
        if (appVersion != null) 'appVersion': appVersion,
      });

  Future<void> unregister(String token) => _api.delete('/devices/$token');
}

class AccountRepository {
  AccountRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> profile() => _api.get('/account/me');

  Future<void> setLocale(String locale) => _api.patch('/account/locale', body: {'locale': locale});

  /// Required by App Store Guideline 5.1.1(v). The backend revokes every
  /// session immediately and purges after a grace window.
  Future<DateTime> deleteAccount() async {
    final res = await _api.delete('/account', body: {'confirm': 'DELETE'});
    return DateTime.parse(res['purgeAt'] as String);
  }
}
