import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

void main() {
  group('PoseKey', () {
    test('is zero-cost String compatible and exposes all 23 standard keys', () {
      const String asString = PoseKey.opacity;
      expect(asString, equals('opacity'));
      expect(PoseKey.x.name, equals('x'));
      expect(PoseKey.standardKeys.length, equals(23));
      expect(PoseKey.isStandard(PoseKey.morphProgress), isTrue);
      expect(PoseKey.isStandard('radiusBL'), isTrue);
      expect(PoseKey.isStandard('melt'), isFalse);

      final Pose map = {PoseKey.x: 12, PoseKey.scale: 1.5};
      expect(map['x'], equals(12.0));
      expect(map[PoseKey.scale], equals(1.5));
    });

    test('does not shadow Pose.of (Map.of)', () {
      final original = pose(x: 10, opacity: 0.5);
      final copy = Pose.of(original);
      expect(copy, equals(original));
      expect(identical(copy, original), isFalse);
    });
  });

  group('pose builder', () {
    test('builds Pose from typed num parameters and custom entries', () {
      final built = pose(
        x: 10,
        y: -20.5,
        z: 3,
        rotate: 45,
        rotateX: 10,
        rotateY: 20,
        rotateZ: 30,
        scale: 1.2,
        scaleX: 1,
        scaleY: 2,
        skewX: 5,
        skewY: -5,
        opacity: 0.75,
        blur: 4,
        glow: 0.5,
        width: 240,
        height: 120,
        radius: 16,
        radiusTL: 8,
        radiusTR: 9,
        radiusBR: 10,
        radiusBL: 11,
        morphProgress: 0.5,
        custom: const {'melt': 1, 'spark': 0.25},
      );

      expect(built.length, equals(25));
      expect(built[PoseKey.x], equals(10.0));
      expect(built[PoseKey.y], equals(-20.5));
      expect(built[PoseKey.morphProgress], equals(0.5));
      expect(built['melt'], equals(1.0));
      expect(built['spark'], equals(0.25));
    });

    test('returns empty Pose when no arguments are passed', () {
      expect(pose(), isEmpty);
    });
  });

  group('PoseTypedRead', () {
    test('valueOf returns stored value or identity fallback', () {
      final p = pose(x: 42, scale: 2);
      expect(p.valueOf(PoseKey.x), equals(42.0));
      expect(p.valueOf(PoseKey.scale), equals(2.0));
      expect(p.valueOf(PoseKey.y), equals(0.0));
      expect(p.valueOf(PoseKey.opacity), equals(1.0));
      expect(p.valueOf(PoseKey.scaleX), equals(1.0));
      expect(p.valueOf(PoseKey.width), equals(0.0));
    });
  });

  group('unknownPoseKeys and suggestPoseKey', () {
    test('unknownPoseKeys returns sorted non-standard, non-allowed keys', () {
      final values = <String, double>{
        'x': 10,
        'zebra': 1,
        'alpha': 2,
        'melt': 0.5,
        'opacity': 1,
      };
      expect(unknownPoseKeys(values), equals(['alpha', 'melt', 'zebra']));
      expect(
        unknownPoseKeys(values, allowed: const {'melt'}),
        equals(['alpha', 'zebra']),
      );
    });

    test('suggestPoseKey finds typos within edit distance 2 and returns null otherwise', () {
      expect(suggestPoseKey('opactiy'), equals('opacity'));
      expect(suggestPoseKey('sacel'), equals('scale'));
      expect(suggestPoseKey('melt'), isNull);
      expect(suggestPoseKey(''), isNull);
      expect(suggestPoseKey('opacity'), isNull);
    });
  });

  group('checkedPose', () {
    tearDown(() {
      debugOnUnknownPoseKey = null;
    });

    test('is silent when debugOnUnknownPoseKey and onUnknown are null', () {
      debugOnUnknownPoseKey = null;
      final raw = const {'opactiy': 0.5, 'melt': 1.0};
      expect(checkedPose(raw), same(raw));
    });

    test('invokes debugOnUnknownPoseKey when set and respects allowed', () {
      final seen = <(String, String?)>[];
      debugOnUnknownPoseKey = (key, suggestion) {
        seen.add((key, suggestion));
      };

      final raw = const {'x': 10.0, 'opactiy': 0.5, 'melt': 1.0};
      expect(checkedPose(raw, allowed: const {'melt'}), same(raw));
      expect(seen, equals([('opactiy', 'opacity')]));
    });

    test('prefers per-call onUnknown over debugOnUnknownPoseKey', () {
      var globalCalls = 0;
      debugOnUnknownPoseKey = (_, _) => globalCalls += 1;

      final localSeen = <(String, String?)>[];
      final raw = const {'sacel': 1.2, 'melt': 0.5};
      final result = checkedPose(
        raw,
        onUnknown: (key, suggestion) => localSeen.add((key, suggestion)),
      );

      expect(result, same(raw));
      expect(globalCalls, equals(0));
      expect(localSeen, equals([('melt', null), ('sacel', 'scale')]));
    });
  });
}
