import 'package:flutter/widgets.dart';

import 'app_state.dart';

/// Makes [AppState] available to the tree and rebuilds dependents when it
/// changes. Deliberately hand-rolled rather than pulling in a state-management
/// package — this app has exactly one store.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing from the widget tree');
    return scope!.notifier!;
  }

  /// Reads without subscribing — for callbacks that only dispatch.
  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing from the widget tree');
    return scope!.notifier!;
  }
}
