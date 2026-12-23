import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

/// An un-gated timed linear move that ignores `start.calm`, for testing reduced-motion checks.
Move<void> _ungatedLinear(String key, double from, double to, double ms) =>
    Move<void>((t, _, _, _) {
      if (t >= ms) return null;
      final p = (t / ms).clamp(0.0, 1.0);
      return {key: from + (to - from) * p};
    }, name: 'ungatedLinear');

/// An un-gated continuous pulse that ignores `start.calm`, staying within spatial limits.
final _ungatedPulse = Move<void>((t, _, _, _) {
  final phase = math.sin(t * 2 * math.pi / 800);
  return {'opacity': 0.55 + 0.35 * phase};
}, name: 'ungatedPulse');

final class _MotionBox extends StatefulWidget {
  final void Function(GerakElement<GerakNode> element, Engine<GerakNode> engine)
  onStart;
  final String name;
  final Pose rest;
  final bool useMotionScope;

  const _MotionBox({
    required this.onStart,
    this.name = 'box',
    this.rest = const {},
    this.useMotionScope = false,
  });

  @override
  State<_MotionBox> createState() => _MotionBoxState();
}

final class _MotionBoxState extends State<_MotionBox> {
  late final FrameClock _clock = FrameClock();
  late final Engine<GerakNode> _engine = createEngine<GerakNode>(
    clock: _clock,
    writer: WidgetWriter(),
  );
  late final GerakNode _node = GerakNode(name: widget.name, rest: widget.rest);
  late final GerakElement<GerakNode> _element = _engine.element(
    _node,
    widget.rest,
  );
  bool _started = false;

  @override
  void initState() {
    super.initState();
    // Ensure the element is registered and written at rest on frame 0.
    _element;
    if (!widget.useMotionScope) {
      _started = true;
      widget.onStart(_element, _engine);
    }
    _engine.draw();
  }

  @override
  void dispose() {
    _engine.dispose();
    _clock.stop();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget content = Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: GestureDetector(
          key: const ValueKey<String>('trigger'),
          onTap: () {
            if (!_started) {
              _started = true;
              widget.onStart(_element, _engine);
            }
          },
          child: Moved(
            node: _node,
            child: const SizedBox(
              width: 80,
              height: 80,
              child: ColoredBox(color: Color(0xFF1565C0)),
            ),
          ),
        ),
      ),
    );
    if (widget.useMotionScope) {
      content = GerakMotionScope(engine: _engine, child: content);
    }
    return content;
  }
}

final class _ScrolledListScene extends StatefulWidget {
  const _ScrolledListScene();

  @override
  State<_ScrolledListScene> createState() => _ScrolledListSceneState();
}

final class _ScrolledListSceneState extends State<_ScrolledListScene> {
  late final FrameClock _clock = FrameClock();
  late final Engine<GerakNode> _engine = createEngine<GerakNode>(
    clock: _clock,
    writer: WidgetWriter(),
  );
  late final List<GerakNode> _nodes = [
    for (var i = 0; i < 20; i += 1) GerakNode(name: 'row $i'),
  ];

  @override
  void initState() {
    super.initState();
    for (final node in _nodes) {
      _engine.element(node, const {});
    }
    _engine.draw();
  }

  @override
  void dispose() {
    _engine.dispose();
    _clock.stop();
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: ListView.builder(
      key: const ValueKey<String>('list'),
      itemCount: _nodes.length,
      itemBuilder: (_, index) => SizedBox(
        height: 80,
        child: Moved(
          node: _nodes[index],
          child: ColoredBox(
            color: index.isEven
                ? const Color(0xFFBBDEFB)
                : const Color(0xFFE3F2FD),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('checkScene calm reduced-motion checks', () {
    final shortScript = SceneScript.parse(
      '{"steps": [{"wait": 400}], "settle": 200}',
    );

    testWidgets('flags ReducedTravelFinding for un-gated slide > 8 px', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => _MotionBox(
          onStart: (el, _) => el.run(_ungatedLinear('x', 0, 48, 300), null),
        ),
        shortScript,
        calm: true,
        loadFonts: false,
      );

      expect(report.clean, isFalse, reason: '$report');
      final findings = report.structuredFindings
          .whereType<ReducedTravelFinding>()
          .toList();
      expect(findings, hasLength(1), reason: '$report');
      expect(findings.single.label, 'box');
      expect(findings.single.translationPx, greaterThan(8.0));
      expect(report.findings.single, contains('reduced travel'));
    });

    testWidgets('flags ReducedTravelFinding for un-gated rotation > 15 deg', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => _MotionBox(
          onStart: (el, _) =>
              el.run(_ungatedLinear('rotate', 0, 45, 300), null),
        ),
        shortScript,
        calm: true,
        loadFonts: false,
      );

      expect(report.clean, isFalse, reason: '$report');
      final findings = report.structuredFindings
          .whereType<ReducedTravelFinding>()
          .toList();
      expect(findings, hasLength(1), reason: '$report');
      expect(findings.single.rotationDeg, greaterThan(15.0));
    });

    testWidgets('flags ReducedTravelFinding for un-gated scale > 10%', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => _MotionBox(
          onStart: (el, _) =>
              el.run(_ungatedLinear('scale', 1.0, 1.3, 300), null),
        ),
        shortScript,
        calm: true,
        loadFonts: false,
      );

      expect(report.clean, isFalse, reason: '$report');
      final findings = report.structuredFindings
          .whereType<ReducedTravelFinding>()
          .toList();
      expect(findings, hasLength(1), reason: '$report');
      expect(findings.single.scaleDelta, greaterThan(0.10));
    });

    testWidgets('passes clean for <= 8 px micro-move', (tester) async {
      final report = await checkScene(
        tester,
        () => _MotionBox(
          onStart: (el, _) => el.run(_ungatedLinear('x', 0, 7.5, 300), null),
        ),
        shortScript,
        calm: true,
        loadFonts: false,
      );

      expect(report.clean, isTrue, reason: '$report');
      expect(report.structuredFindings, isEmpty);
    });

    testWidgets('passes clean for fade-only animation', (tester) async {
      final report = await checkScene(
        tester,
        () => _MotionBox(
          rest: const {'opacity': 0.2},
          onStart: (el, _) =>
              el.run(_ungatedLinear('opacity', 0.2, 1.0, 300), null),
        ),
        shortScript,
        calm: true,
        loadFonts: false,
      );

      expect(report.clean, isTrue, reason: '$report');
      expect(report.structuredFindings, isEmpty);
    });

    testWidgets(
      'passes clean for springTo snap cuts under MotionPolicy.reduced',
      (tester) async {
        final tapScript = SceneScript.parse(
          '{"steps": [{"tap": {"key": "trigger"}}, {"wait": 400}], "settle": 200}',
        );
        final report = await checkScene(
          tester,
          () => _MotionBox(
            useMotionScope: true,
            onStart: (el, _) => el.run(
              springTo,
              const SpringToParams(to: {'x': 120, 'rotate': 45, 'scale': 1.4}),
            ),
          ),
          tapScript,
          calm: true,
          loadFonts: false,
        );

        expect(report.clean, isTrue, reason: '$report');
        expect(report.structuredFindings, isEmpty);
      },
    );

    testWidgets(
      'passes clean for a scrolled ListView without false positives',
      (tester) async {
        final scrollScript = SceneScript.parse(
          '{"steps": [{"drag": {"key": "list"}, "by": [0, -240], "ms": 300}, {"wait": 200}], "settle": 200}',
        );
        final report = await checkScene(
          tester,
          () => const _ScrolledListScene(),
          scrollScript,
          calm: true,
          loadFonts: false,
        );

        expect(report.clean, isTrue, reason: '$report');
        expect(report.structuredFindings, isEmpty);
      },
    );

    testWidgets(
      'flags AutoMotionFinding for continuous loop > 5000 ms, passes when allowed or stopped',
      (tester) async {
        final longScript = SceneScript.parse(
          '{"steps": [{"wait": 5400}], "settle": 100}',
        );

        final flagged = await checkScene(
          tester,
          () => _MotionBox(
            name: 'beacon',
            onStart: (el, _) => el.run(_ungatedPulse, null),
          ),
          longScript,
          calm: true,
          fps: 30,
          loadFonts: false,
        );
        expect(flagged.clean, isFalse, reason: '$flagged');
        final autoFindings = flagged.structuredFindings
            .whereType<AutoMotionFinding>()
            .toList();
        expect(autoFindings, hasLength(1), reason: '$flagged');
        expect(autoFindings.single.label, 'beacon');
        expect(autoFindings.single.durationMs, greaterThan(5000.0));

        final allowed = await checkScene(
          tester,
          () => _MotionBox(
            name: 'beacon',
            onStart: (el, _) => el.run(_ungatedPulse, null),
          ),
          longScript,
          calm: true,
          fps: 30,
          allowAutoMotion: const {'beacon'},
          loadFonts: false,
        );
        expect(allowed.clean, isTrue, reason: '$allowed');
        expect(allowed.structuredFindings, isEmpty);

        final stopped = await checkScene(
          tester,
          () => _MotionBox(
            name: 'beacon',
            onStart: (el, _) => el.run(
              oscillate,
              const OscillateParams(by: {'opacity': 0.3}, ms: 800),
            ),
          ),
          longScript,
          calm: true,
          fps: 30,
          loadFonts: false,
        );
        expect(stopped.clean, isTrue, reason: '$stopped');
        expect(stopped.structuredFindings, isEmpty);
      },
    );

    testWidgets(
      'passes clean when repositioning while invisible (opacity < 0.05) under calm mode',
      (tester) async {
        final script = SceneScript.parse(
          '{"steps": [{"wait": 400}], "settle": 100}',
        );
        final report = await checkScene(
          tester,
          () => _MotionBox(
            name: 'underline',
            rest: const {'x': 0, 'opacity': 1},
            onStart: (el, _) => el.run(
              keyframes,
              const KeyframesParams(
                stops: [
                  Keyframe(at: 120, to: {'x': 0, 'opacity': 0}),
                  Keyframe(at: 121, to: {'x': 200, 'opacity': 0}),
                  Keyframe(at: 240, to: {'x': 200, 'opacity': 1}),
                ],
              ),
            ),
          ),
          script,
          calm: true,
          fps: 60,
          loadFonts: false,
        );
        expect(
          report.structuredFindings.whereType<ReducedTravelFinding>(),
          isEmpty,
          reason: '$report',
        );
        expect(report.clean, isTrue, reason: '$report');
      },
    );

    testWidgets(
      'does not flag resting onValue-bound node as AutoMotionFinding under calm mode',
      (tester) async {
        final longScript = SceneScript.parse(
          '{"steps": [{"wait": 5400}], "settle": 100}',
        );
        final report = await checkScene(
          tester,
          () => _MotionBox(
            name: 'sheet',
            rest: const {'opacity': 1},
            onStart: (el, engine) {
              final route = engine.value(1);
              el.run(onValue, (double v) => {'opacity': v}, time: route);
            },
          ),
          longScript,
          calm: true,
          fps: 30,
          loadFonts: false,
        );
        expect(
          report.structuredFindings.whereType<AutoMotionFinding>(),
          isEmpty,
          reason: '$report',
        );
        expect(report.clean, isTrue, reason: '$report');
      },
    );

    testWidgets(
      'allowReducedTravel allows an explicitly named node under calm mode',
      (tester) async {
        final script = SceneScript.parse(
          '{"steps": [{"wait": 300}], "settle": 100}',
        );
        final report = await checkScene(
          tester,
          () => _MotionBox(
            name: 'header name',
            rest: const {'scale': 1},
            onStart: (el, _) =>
                el.run(_ungatedLinear('scale', 1.0, 0.65, 200), null),
          ),
          script,
          calm: true,
          allowReducedTravel: const {'header name'},
          fps: 60,
          loadFonts: false,
        );
        expect(
          report.structuredFindings.whereType<ReducedTravelFinding>(),
          isEmpty,
          reason: '$report',
        );
        expect(report.clean, isTrue, reason: '$report');
      },
    );
  });

  group('a calm step', () {
    /// A page fade whose veil is left out when calm, resting where it is fully veiled.
    Widget veiled({required bool whole}) => _MotionBox(
      rest: const {'opacity': 1, 'veil': 1},
      useMotionScope: true,
      onStart: (el, engine) {
        final open = engine.value(0);
        el.run(
          Move<void>(
            (t, start, _, _) => start.calm
                ? {'opacity': 1, if (whole) 'veil': 0}
                : {'opacity': 1, 'veil': 1 - t},
            name: 'fade',
          ),
          null,
          time: open,
        );
        open.set(1);
      },
    );
    SceneScript script(String steps) =>
        SceneScript.parse('{"steps": [$steps], "settle": 300}');
    const tap = '{"tap": {"key": "trigger"}}, {"wait": 100}';

    testWidgets('finds a key left out once motion is reduced', (tester) async {
      final report = await checkScene(
        tester,
        () => veiled(whole: false),
        script('$tap, {"calm": true}'),
        loadFonts: false,
      );
      final finding = report.structuredFindings.single as DroppedKeysFinding;
      expect(finding.label, 'box');
      expect(finding.move, 'fade');
      expect(finding.keys, ['veil']);
      expect(finding.calm, isTrue);
      expect(report.clean, isFalse);

      final allowed = await checkScene(
        tester,
        () => veiled(whole: false),
        script('$tap, {"calm": true}'),
        allowDroppedKeys: const {'box'},
        loadFonts: false,
      );
      expect(allowed.findings, isEmpty);
    });

    testWidgets('is clean when the calm pose has the same keys', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => veiled(whole: true),
        script('$tap, {"calm": true}, {"wait": 100}, {"calm": false}'),
        loadFonts: false,
      );
      expect(report.findings, isEmpty);
      expect(report.errors, isEmpty);
    });

    testWidgets('looks for travel only while motion is reduced', (
      tester,
    ) async {
      Widget slide() => _MotionBox(
        onStart: (el, _) => el.run(_ungatedLinear('x', 0, 96, 300), null),
      );
      final before = await checkScene(
        tester,
        slide,
        script('{"wait": 400}, {"calm": true}, {"wait": 100}'),
        loadFonts: false,
      );
      expect(before.findings, isEmpty);
      final during = await checkScene(
        tester,
        slide,
        script('{"wait": 100}, {"calm": true}, {"wait": 400}'),
        loadFonts: false,
      );
      expect(during.structuredFindings.single, isA<ReducedTravelFinding>());
      final after = await checkScene(
        tester,
        slide,
        script('{"calm": true}, {"calm": false}, {"wait": 400}'),
        loadFonts: false,
      );
      expect(after.findings, isEmpty);
    });

    testWidgets('counts auto motion from when motion was reduced', (
      tester,
    ) async {
      Future<SceneReport> pulse(int calmMs) => checkScene(
        tester,
        () => _MotionBox(onStart: (el, _) => el.run(_ungatedPulse, null)),
        script('{"wait": 4000}, {"calm": true}, {"wait": $calmMs}'),
        loadFonts: false,
      );
      expect((await pulse(2000)).findings, isEmpty);
      expect(
        (await pulse(6000)).structuredFindings.single,
        isA<AutoMotionFinding>(),
      );
    });

    testWidgets('switches the app in a reel too', (tester) async {
      final seen = <bool>[];
      final out = Directory.systemTemp.createTempSync('gerak_calm_reel');
      addTearDown(() => out.deleteSync(recursive: true));
      final report = await renderReel(
        tester,
        () => Builder(
          builder: (context) {
            seen.add(MediaQuery.disableAnimationsOf(context));
            return veiled(whole: true);
          },
        ),
        script: script('{"wait": 60}, {"calm": true}, {"wait": 60}'),
        out: out.path,
        size: const Size(80, 80),
        verify: true,
        loadFonts: false,
      );
      expect(report.errors, isEmpty);
      expect(report.same, isTrue);
      expect(seen, [false, true, false, true]);
    });

    test('must be true or false', () {
      expect(() => script('{"calm": 1}'), throwsFormatException);
    });
  });
}
