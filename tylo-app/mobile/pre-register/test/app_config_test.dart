import 'package:flutter_test/flutter_test.dart';
import 'package:tylo_driver/models/app_config.dart';
import 'package:tylo_driver/models/preregistration.dart';

/// Mirrors `GET /app-config`. These are the contract between the backend's
/// app-content module and every informational screen.
void main() {
  group('AppConfig', () {
    final json = {
      'membershipPlans': [
        {
          'code': 'weekly',
          'name': 'Weekly',
          'priceCents': 3900,
          'interval': 'week',
          'highlights': ['Keep 100% of every fare'],
          'featured': false,
        },
        {
          'code': 'monthly',
          'name': 'Monthly',
          'priceCents': 11900,
          'interval': 'month',
          'highlights': ['Keep 100% of every fare'],
          'featured': true,
        },
      ],
      'requirements': [
        {'title': 'At least 21 years old', 'detail': 'Required to drive.'},
      ],
      'comparison': {
        'competitorCommissionRate': 0.25,
        'defaultTripsPerWeek': 40,
        'defaultAverageFareCents': 1800,
      },
      'cities': [
        {
          'id': 'c1',
          'name': 'Miami-Dade',
          'state': 'FL',
          'driversRegistered': 250,
          'driverGoal': 1000,
          'launchDate': null,
        },
      ],
    };

    test('formats prices for display', () {
      final config = AppConfig.fromJson(json);
      final weekly = config.membershipPlans.first;

      expect(weekly.price, '\$39');
      expect(weekly.per, 'per week');
      expect(config.membershipPlans[1].price, '\$119');
      expect(config.membershipPlans[1].per, 'per month');
    });

    test('exposes the competitor rate as a percentage', () {
      expect(AppConfig.fromJson(json).comparison.competitorPercent, 25);
    });

    test('computes launch progress', () {
      final city = AppConfig.fromJson(json).cityByName('Miami-Dade')!;
      expect(city.progress, 0.25);
    });

    // A progress bar with nothing to fill reads as broken, so the screens hide
    // it instead. Null is the signal for that.
    test('has no progress without a goal', () {
      final city = CityLaunch.fromJson({
        'id': 'c2',
        'name': 'Broward',
        'state': 'FL',
        'driversRegistered': 10,
        'driverGoal': null,
      });
      expect(city.progress, isNull);
    });

    test('never reports more than complete', () {
      final city = CityLaunch.fromJson({
        'id': 'c3',
        'name': 'Overshot',
        'state': 'FL',
        'driversRegistered': 5000,
        'driverGoal': 1000,
      });
      expect(city.progress, 1.0);
    });
  });

  group('WaitlistState', () {
    test('carries the launch target through', () {
      final w = WaitlistState.fromJson({
        'position': 3,
        'totalRegistered': 250,
        'city': 'Miami-Dade',
        'launchDate': null,
        'driverGoal': 1000,
      });

      expect(w.position, 3);
      expect(w.driverGoal, 1000);
      expect(w.launchDate, isNull);
    });

    test('tolerates a server that omits the newer fields', () {
      final w = WaitlistState.fromJson({
        'position': 1,
        'totalRegistered': 5,
        'city': 'Broward',
      });

      expect(w.driverGoal, isNull);
      expect(w.launchDate, isNull);
    });
  });
}
