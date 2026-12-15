import 'package:arm/src/ui/arm_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  final origin = vm.Vector3(-1.4, 0.4, 0);
  const size = Size(800, 600);

  test('a tap lands on the point of the arm plane drawn under it', () {
    final camera = armCamera();
    for (final (x, y) in [(2.6, -1.0), (0.9, 3.0), (-1.6, 2.0), (0.0, 0.0)]) {
      final screen = camera.worldToScreen(
        vm.Vector3(origin.x + x, origin.y + y, 0),
        size,
      )!;
      final at = planePointAt(camera, screen, size, origin)!;
      expect(at.x, closeTo(x, 1e-3));
      expect(at.y, closeTo(y, 1e-3));
    }
  });

  test(
    'a tap at the top of the view, where the plane is far, still lands on it',
    () {
      final at = planePointAt(armCamera(), const Offset(400, 0), size, origin);
      expect(at, isNotNull);
      expect(at!.y, greaterThan(3));
    },
  );
}
