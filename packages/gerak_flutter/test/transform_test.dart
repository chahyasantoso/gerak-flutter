import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

Offset mapped(Matrix4 matrix, Offset point) =>
    MatrixUtils.transformPoint(matrix, point);

void main() {
  group('poseTransform', () {
    test('is null for a pose with no transform keys', () {
      expect(poseTransform(const {'opacity': 0.5, 'hue': 3}), isNull);
    });

    test('moves by x and y', () {
      final matrix = poseTransform(const {'x': 10, 'y': -4})!;
      expect(mapped(matrix, Offset.zero), const Offset(10, -4));
    });

    test('turns after moving, clockwise in degrees, as CSS does', () {
      final matrix = poseTransform(const {'x': 10, 'rotate': 90})!;
      final point = mapped(matrix, const Offset(1, 0));
      expect(point.dx, closeTo(10, 1e-9));
      expect(point.dy, closeTo(1, 1e-9));
    });

    test('scales last, with scaleX and scaleY on top of scale', () {
      final matrix = poseTransform(const {'x': 5, 'scale': 2, 'scaleX': 1.5})!;
      expect(mapped(matrix, const Offset(1, 1)), const Offset(8, 2));
    });

    test('skips a number that is not finite', () {
      final matrix = poseTransform(const {'x': double.nan, 'y': 3})!;
      expect(mapped(matrix, Offset.zero), const Offset(0, 3));
    });
  });
}
