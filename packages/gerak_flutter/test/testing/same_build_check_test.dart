import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

/// A widget that listens to a [GerakNode] with `ListenableBuilder` and shows a rounded number
/// that stays the same across many frames.
final class _RoundedCounterScene extends StatefulWidget {
  final bool usePosed;
  final bool changesLook;

  const _RoundedCounterScene({this.usePosed = false, this.changesLook = false});

  @override
  State<_RoundedCounterScene> createState() => _RoundedCounterSceneState();
}

final class _RoundedCounterSceneState extends State<_RoundedCounterScene> {
  final GerakStage _stage = GerakStage();
  final GerakNode _node = GerakNode(name: 'counter');

  @override
  void initState() {
    super.initState();
    _stage.engine
        .element(_node, const {'v': 0})
        .run(easeTo, const EaseToParams(to: {'v': 0.4}, ms: 400));
  }

  @override
  void dispose() {
    _stage.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget readout;
    if (widget.usePosed) {
      readout = Posed(
        node: _node,
        pick: (pose) => (pose['v'] ?? 0).round(),
        builder: (context, rounded, _) => Text('$rounded'),
      );
    } else if (widget.changesLook) {
      readout = ListenableBuilder(
        listenable: _node,
        builder: (context, _) {
          final v = _node.read('v');
          return SizedBox(
            width: 100,
            height: 20,
            child: ColoredBox(
              color: Color.fromARGB(
                255,
                (v * 500).round().clamp(0, 255),
                80,
                160,
              ),
            ),
          );
        },
      );
    } else {
      readout = ListenableBuilder(
        listenable: _node,
        builder: (context, _) => Text('${_node.read('v').round()}'),
      );
    }
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: Moved(node: _node, child: readout),
      ),
    );
  }
}

/// A widget that calls `setState` only when tapped (an input step).
final class _TapRebuildScene extends StatefulWidget {
  const _TapRebuildScene();

  @override
  State<_TapRebuildScene> createState() => _TapRebuildSceneState();
}

final class _TapRebuildSceneState extends State<_TapRebuildScene> {
  final GerakStage _stage = GerakStage();
  final GerakNode _node = GerakNode(name: 'box');
  int _taps = 0;

  @override
  void initState() {
    super.initState();
    _stage.engine
        .element(_node, const {'x': 0})
        .run(easeTo, const EaseToParams(to: {'x': 40}, ms: 200));
  }

  @override
  void dispose() {
    _stage.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Moved(
            node: _node,
            child: const SizedBox(
              width: 40,
              height: 40,
              child: ColoredBox(color: Color(0xFF1565C0)),
            ),
          ),
          GestureDetector(
            key: const ValueKey('tap'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _taps += 1),
            child: SizedBox(
              width: 80,
              height: 40,
              child: Text('${_taps > 100 ? _taps : 0}'),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Two independent `ListenableBuilder`s that both rebuild with unchanged pixels.
final class _TwoCausesScene extends StatefulWidget {
  const _TwoCausesScene();

  @override
  State<_TwoCausesScene> createState() => _TwoCausesSceneState();
}

final class _TwoCausesSceneState extends State<_TwoCausesScene> {
  final GerakStage _stage = GerakStage();
  final GerakNode _first = GerakNode(name: 'first');
  final GerakNode _second = GerakNode(name: 'second');

  @override
  void initState() {
    super.initState();
    _stage.engine
        .element(_first, const {'v': 0})
        .run(easeTo, const EaseToParams(to: {'v': 0.4}, ms: 400));
    _stage.engine
        .element(_second, const {'v': 0})
        .run(easeTo, const EaseToParams(to: {'v': 0.4}, ms: 400));
  }

  @override
  void dispose() {
    _stage.dispose();
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Moved(
            node: _first,
            child: ListenableBuilder(
              listenable: _first,
              builder: (context, _) => Text('${_first.read('v').round()}'),
            ),
          ),
          Moved(
            node: _second,
            child: ListenableBuilder(
              listenable: _second,
              builder: (context, _) => Text('${_second.read('v').round()}'),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  final waitScript = SceneScript.parse(
    '{"steps": [{"wait": 450}], "settle": 100}',
  );

  group('SameBuildFinding', () {
    testWidgets(
      'flags ListenableBuilder that rebuilds with a rounded unchanged number',
      (tester) async {
        final report = await checkScene(
          tester,
          () => const _RoundedCounterScene(),
          waitScript,
          checkCost: true,
          loadFonts: false,
        );

        final findings = report.structuredFindings
            .whereType<SameBuildFinding>()
            .toList();
        expect(findings, hasLength(1), reason: '$report');
        final finding = findings.single;
        expect(finding.widget, 'ListenableBuilder');
        expect(finding.place, contains('same_build_check_test.dart:'));
        expect(finding.frames, greaterThanOrEqualTo(10));
        expect(finding.since, greaterThanOrEqualTo(0));
        expect(finding.message, contains('ListenableBuilder'));
        expect(finding.message, contains('same_build_check_test.dart:'));
      },
    );

    testWidgets('passes when Posed gates rebuilds on the rounded value', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _RoundedCounterScene(usePosed: true),
        waitScript,
        checkCost: true,
        loadFonts: false,
      );

      expect(
        report.structuredFindings.whereType<SameBuildFinding>(),
        isEmpty,
        reason: '$report',
      );
    });

    testWidgets('passes when the builder output actually changes', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _RoundedCounterScene(changesLook: true),
        waitScript,
        checkCost: true,
        loadFonts: false,
      );

      expect(
        report.structuredFindings.whereType<SameBuildFinding>(),
        isEmpty,
        reason: '$report',
      );
    });

    testWidgets('does not flag builds caused by input steps', (tester) async {
      final tapScript = SceneScript.parse('''
        {"steps": [
          {"tap": {"key": "tap"}},
          {"tap": {"key": "tap"}},
          {"tap": {"key": "tap"}},
          {"tap": {"key": "tap"}},
          {"tap": {"key": "tap"}},
          {"tap": {"key": "tap"}}
        ], "settle": 100}
      ''');

      final report = await checkScene(
        tester,
        () => const _TapRebuildScene(),
        tapScript,
        checkCost: true,
        loadFonts: false,
      );

      expect(
        report.structuredFindings.whereType<SameBuildFinding>(),
        isEmpty,
        reason: '$report',
      );
    });

    testWidgets('reports two findings when two causes rebuild at once', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _TwoCausesScene(),
        waitScript,
        checkCost: true,
        loadFonts: false,
      );

      final findings = report.structuredFindings
          .whereType<SameBuildFinding>()
          .toList();
      expect(findings, hasLength(2), reason: '$report');
    });

    testWidgets('passes on a spring tail that settles to sub-pixel steps', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _SpringScaleScene(),
        SceneScript.parse('{"steps": [{"wait": 700}], "settle": 200}'),
        checkCost: true,
        loadFonts: false,
      );

      expect(
        report.structuredFindings.whereType<SameBuildFinding>(),
        isEmpty,
        reason: '$report',
      );
    });

    testWidgets(
      'passes when a builder stays the same for 12 frames and then changes in the same run',
      (tester) async {
        final report = await checkScene(
          tester,
          () => const _DelayedChangeScene(),
          SceneScript.parse('{"steps": [{"wait": 450}], "settle": 100}'),
          checkCost: true,
          loadFonts: false,
        );

        expect(
          report.structuredFindings.whereType<SameBuildFinding>(),
          isEmpty,
          reason: '$report',
        );
      },
    );
  });
}

/// A `ListenableBuilder` scaling a box on a spring, whose tail has many sub-pixel frames.
final class _SpringScaleScene extends StatefulWidget {
  const _SpringScaleScene();

  @override
  State<_SpringScaleScene> createState() => _SpringScaleSceneState();
}

final class _SpringScaleSceneState extends State<_SpringScaleScene> {
  final GerakStage _stage = GerakStage();
  final GerakNode _node = GerakNode(name: 'spring');

  @override
  void initState() {
    super.initState();
    _stage.engine
        .element(_node, const {'v': 0})
        .run(
          springTo,
          const SpringToParams(to: {'v': 1}, stiffness: 200, damping: 24),
        );
  }

  @override
  void dispose() {
    _stage.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Moved(
        node: _node,
        child: ListenableBuilder(
          listenable: _node,
          builder: (context, _) {
            final scale = 0.5 + 0.5 * _node.read('v');
            return Transform.scale(
              scale: scale,
              child: const SizedBox(
                width: 80,
                height: 80,
                child: ColoredBox(color: Color(0xFF1565C0)),
              ),
            );
          },
        ),
      ),
    ),
  );
}

/// A `ListenableBuilder` that stays visually unchanged for >12 frames and then changes in the same
/// continuous run.
final class _DelayedChangeScene extends StatefulWidget {
  const _DelayedChangeScene();

  @override
  State<_DelayedChangeScene> createState() => _DelayedChangeSceneState();
}

final class _DelayedChangeSceneState extends State<_DelayedChangeScene> {
  final GerakStage _stage = GerakStage();
  final GerakNode _node = GerakNode(name: 'delayed');

  @override
  void initState() {
    super.initState();
    _stage.engine
        .element(_node, const {'v': 0})
        .run(easeTo, const EaseToParams(to: {'v': 1}, ms: 400));
  }

  @override
  void dispose() {
    _stage.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Moved(
        node: _node,
        child: ListenableBuilder(
          listenable: _node,
          builder: (context, _) {
            // Stays blue for the first ~250 ms (>12 frames), then flips to green.
            final color = _node.read('v') > 0.6
                ? const Color(0xFF2E7D32)
                : const Color(0xFF1565C0);
            return SizedBox(
              width: 60,
              height: 60,
              child: ColoredBox(color: color),
            );
          },
        ),
      ),
    ),
  );
}
