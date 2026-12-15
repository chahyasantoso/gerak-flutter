import 'dart:math' as math;

import 'package:gerak/moves.dart';
import 'package:test/test.dart';

final throwsRange = throwsA(isA<RangeError>());

double _distance(Point3d a, Point3d b) => math.sqrt(
  math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2) + math.pow(a.z - b.z, 2),
);

void main() {
  test(
    'owns the ZXY order and matches the Rz * Rx * Ry matrix on [1, 0, 0]',
    () {
      expect(eulerOrder3d, 'ZXY');
      final m = matrixFromEuler3d(rotate: 20, rotateX: 30, rotateY: 40);
      expect(m[0], closeTo(0.609923, 1e-6));
      expect(m[3], closeTo(0.564014, 1e-6));
      expect(m[6], closeTo(-0.55667, 1e-6));
    },
  );

  test(
    'reads the turn back from its matrix, and at a quarter turn of rotateX',
    () {
      for (final (z, x, y) in [
        (20.0, 30.0, 40.0),
        (-120.0, -60.0, 170.0),
        (0.0, 0.0, 0.0),
      ]) {
        final e = euler3dFromMatrix(
          matrixFromEuler3d(rotate: z, rotateX: x, rotateY: y),
        );
        expect(e.rotate, closeTo(z, 1e-9));
        expect(e.rotateX, closeTo(x, 1e-9));
        expect(e.rotateY, closeTo(y, 1e-9));
      }
      final gimbal = matrixFromEuler3d(rotate: 30, rotateX: 90, rotateY: 15);
      final e = euler3dFromMatrix(gimbal);
      expect(e.rotateY, 0);
      final again = matrixFromEuler3d(
        rotate: e.rotate,
        rotateX: e.rotateX,
        rotateY: e.rotateY,
      );
      for (var i = 0; i < 9; i++) {
        expect(again[i], closeTo(gimbal[i], 1e-9));
      }
      expect(() => euler3dFromMatrix([1, 0, 0]), throwsRange);
    },
  );

  group('unproject3d', () {
    const stage = Stage3d(1280, 720);
    const lens = Lens3d(
      x: 3.69,
      y: 2.78,
      z: 7.91,
      rotateX: -14,
      rotateY: 25,
      fov: 40,
    );

    test('inverts project3d at the same depth, for both handednesses', () {
      for (final l in [
        lens,
        const Lens3d(
          x: 1,
          y: 2,
          z: -6,
          rotateX: 10,
          rotateY: -20,
          fov: 50,
          leftHanded: true,
        ),
      ]) {
        for (final point in const [
          Point3d(0, 0, 0),
          Point3d(1.2, -0.7, 2.5),
          Point3d(-3, 2, -1),
        ]) {
          final seen = project3d(point, l, stage);
          final back = unproject3d(
            (x: seen.x, y: seen.y),
            l,
            stage,
            seen.depth,
          );
          expect(_distance(back, point), lessThan(1e-9));
        }
      }
    });

    test('refuses a depth at or behind the lens', () {
      expect(() => unproject3d((x: 0, y: 0), lens, stage, 0), throwsRange);
    });
  });

  test('a right-handed lens looks along -z and a left-handed one along +z, both with +x right', () {
    const stage = Stage3d(800, 600);
    const right = Lens3d(fov: 45);
    const left = Lens3d(fov: 45, leftHanded: true);
    final r = project3d(const Point3d(1, 1, -5), right, stage);
    final l = project3d(const Point3d(1, 1, 5), left, stage);
    for (final p in [r, l]) {
      expect(p.visible, isTrue);
      expect(p.depth, closeTo(5, 1e-12));
      expect(p.x, greaterThan(400));
      expect(p.y, lessThan(300));
    }
    expect(r.x, closeTo(l.x, 1e-9));
    expect(project3d(const Point3d(0, 0, 5), right, stage).visible, isFalse);
    expect(project3d(const Point3d(0, 0, -5), left, stage).visible, isFalse);
  });

  group('viewSize3d', () {
    test('matches the world span between unprojected corners across fovs, depths and sizes', () {
      for (final fov in [30.0, 36.0, 55.0]) {
        final lens = Lens3d(
          x: 1.5,
          y: 1.6,
          z: 5.7,
          rotateX: -12,
          rotateY: 15,
          fov: fov,
        );
        for (final stage in const [Stage3d(1440, 900), Stage3d(390, 844)]) {
          for (final depth in [1.5, 5.2, 12.0]) {
            final size = viewSize3d(lens, stage, depth);
            final tl = unproject3d((x: 0, y: 0), lens, stage, depth);
            final tr = unproject3d((x: stage.width, y: 0), lens, stage, depth);
            final bl = unproject3d((x: 0, y: stage.height), lens, stage, depth);
            expect(size.width, closeTo(_distance(tr, tl), 1e-9));
            expect(size.height, closeTo(_distance(bl, tl), 1e-9));
            expect(size.unitsPerPx, closeTo(size.height / stage.height, 1e-12));
            expect(size.unitsPerPx, closeTo(size.width / stage.width, 1e-12));
          }
        }
      }
    });

    test('refuses an invalid fov, depth or stage size', () {
      const lens = Lens3d(z: 5, fov: 40);
      const stage = Stage3d(1440, 900);
      expect(() => viewSize3d(lens.copyWith(fov: 0), stage, 5), throwsRange);
      expect(() => viewSize3d(lens.copyWith(fov: 180), stage, 5), throwsRange);
      expect(() => viewSize3d(lens, stage, 0), throwsRange);
      expect(() => viewSize3d(lens, stage, double.infinity), throwsRange);
      expect(() => viewSize3d(lens, const Stage3d(0, 900), 5), throwsRange);
      expect(() => viewSize3d(lens, const Stage3d(1440, -1), 5), throwsRange);
      expect(
        () => project3d(const Point3d(double.nan, 0, 0), lens, stage),
        throwsRange,
      );
    });

    test('uses the lens aspect when given, else the stage\'s, and refuses a bad aspect', () {
      const stage = Stage3d(800, 800);
      const base = Lens3d(z: 5, fov: 50);
      final wide = base.copyWith(aspect: 2);
      final baseSize = viewSize3d(base, stage, 5);
      final wideSize = viewSize3d(wide, stage, 5);
      expect(wideSize.height, closeTo(baseSize.height, 1e-9));
      expect(wideSize.width, closeTo(baseSize.height * 2, 1e-9));

      const point = Point3d(1.5, -0.5, 1);
      final pBase = project3d(point, base, stage);
      final pWide = project3d(point, wide, stage);
      expect(pWide.y, closeTo(pBase.y, 1e-9));
      expect(pWide.x - 400, closeTo((pBase.x - 400) / 2, 1e-9));
      final back = unproject3d(
        (x: pWide.x, y: pWide.y),
        wide,
        stage,
        pWide.depth,
      );
      expect(_distance(back, point), lessThan(1e-9));

      expect(() => viewSize3d(base.copyWith(aspect: 0), stage, 5), throwsRange);
      expect(
        () => viewSize3d(base.copyWith(aspect: -1), stage, 5),
        throwsRange,
      );
      expect(
        () => project3d(point, base.copyWith(aspect: double.nan), stage),
        throwsRange,
      );
    });
  });
}
