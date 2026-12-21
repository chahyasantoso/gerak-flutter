import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

class _FlingBoxScene extends StatefulWidget {
  final ValueChanged<Velocity>? onDragEnd;
  const _FlingBoxScene({this.onDragEnd});

  @override
  State<_FlingBoxScene> createState() => _FlingBoxSceneState();
}

class _FlingBoxSceneState extends State<_FlingBoxScene> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  final node = GerakNode(name: 'card');
  late final card = engine.element(node, const {'x': 0, 'y': 0});
  var _x = 0.0;

  @override
  void dispose() {
    writer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned(
          left: 100,
          top: 100,
          child: Moved(
            node: node,
            child: GestureDetector(
              key: const ValueKey<String>('card'),
              onHorizontalDragUpdate: (details) {
                _x += details.delta.dx;
                card.set({'x': _x, 'y': 0});
              },
              onHorizontalDragEnd: (details) {
                widget.onDragEnd?.call(details.velocity);
                final target = details.velocity.pixelsPerSecond.dx >= 0
                    ? 240.0
                    : -80.0;
                card.run(springTo, SpringToParams(to: {'x': target, 'y': 0}));
                _x = target;
              },
              child: const ColoredBox(
                color: Color(0xFF3366CC),
                child: SizedBox(width: 80, height: 80),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

void main() {
  group('SceneScript.parse fling', () {
    test('parses fling with explicit speed', () {
      final script = SceneScript.parse('''
{"steps": [{"fling": {"key": "list"}, "by": [0, -200], "speed": 1200}]}
''');
      expect(script.steps, hasLength(1));
      final step = script.steps.single as FlingStep;
      expect(step.target.by, 'key');
      expect(step.target.value, 'list');
      expect(step.by, const Offset(0, -200));
      expect(step.speed, 1200);
    });

    test('parses fling with default speed of 1000', () {
      final script = SceneScript.parse('''
{"steps": [{"fling": {"text": "Card"}, "by": [150, 0]}]}
''');
      final step = script.steps.single as FlingStep;
      expect(step.target.by, 'text');
      expect(step.target.value, 'Card');
      expect(step.by, const Offset(150, 0));
      expect(step.speed, 1000);
    });

    test('rejects invalid by values', () {
      for (final raw in [
        '{"steps": [{"fling": {"key": "a"}, "by": [0, 0]}]}',
        '{"steps": [{"fling": {"key": "a"}, "by": [10]}]}',
        '{"steps": [{"fling": {"key": "a"}, "by": ["x", 10]}]}',
        '{"steps": [{"fling": {"key": "a"}}]}',
      ]) {
        expect(
          () => SceneScript.parse(raw),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains('"by" must be a non-zero [dx, dy]'),
            ),
          ),
        );
      }
    });

    test('rejects invalid speed values', () {
      for (final raw in [
        '{"steps": [{"fling": {"key": "a"}, "by": [100, 0], "speed": 0}]}',
        '{"steps": [{"fling": {"key": "a"}, "by": [100, 0], "speed": -500}]}',
        '{"steps": [{"fling": {"key": "a"}, "by": [100, 0], "speed": "fast"}]}',
      ]) {
        expect(
          () => SceneScript.parse(raw),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains('"speed" must be a number above 0'),
            ),
          ),
        );
      }
    });

    test('mentions fling in unknown step error', () {
      expect(
        () => SceneScript.parse('{"steps": [{"unknown": 1}]}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('"fling"'),
          ),
        ),
      );
    });
  });

  group('checkScene FlingStep', () {
    testWidgets('delivers release velocity near requested speed', (
      tester,
    ) async {
      Velocity? observed;
      final script = SceneScript.parse('''
{"steps": [{"fling": {"key": "card"}, "by": [200, 0], "speed": 1200}]}
''');
      final report = await checkScene(
        tester,
        () => _FlingBoxScene(onDragEnd: (v) => observed = v),
        script,
        loadFonts: false,
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
      expect(report.moved, 1);
      expect(observed, isNotNull);
      expect(observed!.pixelsPerSecond.dx, inInclusiveRange(900, 1500));
    });

    testWidgets('reports missing target error', (tester) async {
      final script = SceneScript.parse('''
{"steps": [{"fling": {"key": "missing"}, "by": [0, -200]}]}
''');
      final report = await checkScene(
        tester,
        () => const _FlingBoxScene(),
        script,
        loadFonts: false,
      );
      expect(report.clean, isFalse);
      expect(
        report.errors,
        contains(
          matches(r'^fling at .*: no widget to fling with key "missing"$'),
        ),
      );
    });

    testWidgets('reports invalid programmatic FlingStep parameters', (
      tester,
    ) async {
      const script = SceneScript([
        FlingStep(SceneTarget('key', 'card'), Offset.zero),
        FlingStep(SceneTarget('key', 'card'), Offset(100, 0), speed: 0),
      ]);
      final report = await checkScene(
        tester,
        () => const _FlingBoxScene(),
        script,
        loadFonts: false,
      );
      expect(report.clean, isFalse);
      expect(report.errors, hasLength(2));
    });
  });

  group('renderReel FlingStep', () {
    testWidgets('renders cleanly with FlingStep', (tester) async {
      final dir = Directory.systemTemp.createTempSync('fling_reel_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      Velocity? observed;
      final script = SceneScript.parse('''
{"steps": [{"fling": {"key": "card"}, "by": [200, 0], "speed": 1200}], "settle": 200}
''');
      final report = await renderReel(
        tester,
        () => _FlingBoxScene(onDragEnd: (v) => observed = v),
        script: script,
        out: dir.path,
        loadFonts: false,
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
      expect(report.frames, greaterThan(1));
      expect(observed, isNotNull);
      expect(observed!.pixelsPerSecond.dx, inInclusiveRange(900, 1500));
    });
  });
}
