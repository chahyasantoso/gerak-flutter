import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart' show InspectableEngine, MotionPolicy;

/// Reduced motion for the app under a check, switched on and off as the phone's setting would be: in
/// its `MediaQuery`, and on every engine it made.
final class CalmSwitch {
  /// The app's live engines.
  final Set<InspectableEngine> engines = Set<InspectableEngine>.identity();
  final ValueNotifier<bool> _on;

  /// A switch that starts at [on].
  CalmSwitch({bool on = false}) : _on = ValueNotifier(on);

  /// Whether motion is reduced now.
  bool get on => _on.value;

  set on(bool value) {
    if (value == on) return;
    _on.value = value;
    for (final engine in engines.toList()) {
      if (engine.disposed) continue;
      engine.policy = value ? MotionPolicy.reduced : MotionPolicy.full;
    }
  }

  /// Takes in an engine the app just made.
  void add(InspectableEngine engine) {
    engines.add(engine);
    if (on && !engine.disposed) engine.policy = MotionPolicy.reduced;
  }

  /// [app] under a `MediaQuery` that follows the switch.
  Widget wrap(WidgetTester tester, Widget app) => ValueListenableBuilder<bool>(
    valueListenable: _on,
    child: app,
    builder: (context, on, child) {
      final data =
          MediaQuery.maybeOf(context) ?? MediaQueryData.fromView(tester.view);
      return MediaQuery(
        data: on ? data.copyWith(disableAnimations: true) : data,
        child: child!,
      );
    },
  );
}
