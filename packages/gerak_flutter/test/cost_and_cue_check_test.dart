import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

final class _CueScene extends StatefulWidget {
  final bool emitCues;

  const _CueScene({this.emitCues = true});

  @override
  State<_CueScene> createState() => _CueSceneState();
}

final class _CueSceneState extends State<_CueScene> {
  late final FrameClock _clock = FrameClock();
  late final Engine<GerakNode> _engine = createEngine<GerakNode>(
    clock: _clock,
    writer: WidgetWriter(),
  );
  late final GerakNode _node = GerakNode(name: 'box');
  late final GerakElement<GerakNode> _element = _engine.element(_node, const {
    'x': 0,
  });

  @override
  void initState() {
    super.initState();
    final run = _element.run(
      springTo,
      const SpringToParams(to: {'x': 80}, stiffness: 2500, damping: 100),
    );
    if (widget.emitCues) {
      _engine.cue('startBeat', at: _clock.now() + 50);
      _engine.cue('landed', run: run);
    }
  }

  @override
  void dispose() {
    _engine.dispose();
    _clock.stop();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Moved(
        node: _node,
        child: const SizedBox(
          width: 60,
          height: 60,
          child: ColoredBox(color: Color(0xFF2E7D32)),
        ),
      ),
    ),
  );
}

/// A `Snapshot` in a scene that rebuilds at each tap.
final class _PictureScene extends StatefulWidget {
  final bool keepsChild;
  final bool changes;

  const _PictureScene({required this.keepsChild, required this.changes});

  @override
  State<_PictureScene> createState() => _PictureSceneState();
}

final class _PictureSceneState extends State<_PictureScene> {
  final GerakStage _stage = GerakStage();
  final SnapshotImage _image = SnapshotImage();
  late final GerakElement<Object?> _cover = _stage.engine.element(_node, const {
    'x': 0,
  });
  final GerakNode _node = GerakNode(name: 'cover');
  late final Widget _kept = _face();
  int _taps = 0;

  @override
  void initState() {
    super.initState();
    _cover.run(
      springTo,
      const SpringToParams(to: {'x': 40}, stiffness: 2500, damping: 100),
    );
  }

  // A painter that asks to repaint whenever it is built again, as many do.
  Widget _face() => CustomPaint(
    size: const Size(100, 60),
    painter: _FacePainter(widget.changes ? _taps : 0),
  );

  @override
  void dispose() {
    _stage.dispose();
    _image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Moved(
            node: _node,
            child: Snapshot(
              image: _image,
              child: widget.keepsChild ? _kept : _face(),
            ),
          ),
          GestureDetector(
            key: const ValueKey('next'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _taps += 1),
            child: const SizedBox(width: 80, height: 80),
          ),
        ],
      ),
    ),
  );
}

final class _FacePainter extends CustomPainter {
  final int shade;

  const _FacePainter(this.shade);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()..color = Color.fromARGB(255, shade * 40, 80, 160),
  );

  @override
  bool shouldRepaint(_FacePainter oldDelegate) => true;
}

final class _OpacityScene extends StatefulWidget {
  final double width;
  final double height;
  final bool fadeScope;
  final bool rawOpacity;
  final double fadeDurationMs;
  final double? holdOpacity;
  final String name;

  const _OpacityScene({
    this.width = 250,
    this.height = 250,
    this.fadeScope = false,
    this.rawOpacity = false,
    this.fadeDurationMs = 400,
    this.holdOpacity,
    this.name = 'panel',
  });

  @override
  State<_OpacityScene> createState() => _OpacitySceneState();
}

final class _OpacitySceneState extends State<_OpacityScene> {
  late final FrameClock _clock = FrameClock();
  late final Engine<GerakNode> _engine = createEngine<GerakNode>(
    clock: _clock,
    writer: WidgetWriter(),
  );
  late final GerakNode _node = GerakNode(name: widget.name);
  late final GerakElement<GerakNode> _element = _engine.element(_node, {
    'opacity': widget.holdOpacity ?? 0.5,
  });

  @override
  void initState() {
    super.initState();
    final element = _element;
    if (widget.holdOpacity == null) {
      final duration = widget.fadeDurationMs;
      element.run(
        Move<void>((t, _, _, _) {
          if (t >= duration + 20) return null;
          final p = (t / duration).clamp(0.0, 1.0);
          return {'opacity': 0.5 + 0.5 * p};
        }, name: 'fade'),
        null,
      );
    } else {
      _engine.draw();
    }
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
    final child = SizedBox(
      width: widget.width,
      height: widget.height,
      child: Builder(
        builder: (context) => ColoredBox(
          color: fadeColour(const Color(0xFF6A1B9A), FadeScope.of(context)),
        ),
      ),
    );
    if (widget.rawOpacity) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Moved(node: _node, child: const SizedBox(width: 20, height: 20)),
            Center(
              child: Opacity(
                opacity: widget.holdOpacity ?? 0.5,
                child: SizedBox(
                  width: widget.width,
                  height: widget.height,
                  child: const ColoredBox(color: Color(0xFF6A1B9A)),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: Moved(node: _node, fadeScope: widget.fadeScope, child: child),
      ),
    );
  }
}

/// A line of text under a node that goes to [to] on [channel].
final class _TextScene extends StatefulWidget {
  final String text;
  final String channel;
  final double to;

  const _TextScene({
    required this.text,
    this.channel = 'scale',
    required this.to,
  });

  @override
  State<_TextScene> createState() => _TextSceneState();
}

final class _TextSceneState extends State<_TextScene> {
  final GerakStage _stage = GerakStage();
  final GerakNode _node = GerakNode(name: 'page');

  @override
  void initState() {
    super.initState();
    _stage.engine
        .element(_node, {widget.channel: widget.channel == 'scale' ? 1 : 0})
        .run(easeTo, EaseToParams(to: {widget.channel: widget.to}, ms: 400));
  }

  @override
  void dispose() {
    _stage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Moved(node: _node, child: Text(widget.text)),
    ),
  );
}

final class _AwakeScene extends StatefulWidget {
  final bool keepAwake;

  const _AwakeScene({required this.keepAwake});

  @override
  State<_AwakeScene> createState() => _AwakeSceneState();
}

final class _AwakeSceneState extends State<_AwakeScene> {
  late final FrameClock _clock = FrameClock();
  late final Engine<GerakNode> _engine = createEngine<GerakNode>(
    clock: _clock,
    writer: WidgetWriter(),
  );
  late final GerakNode _node = GerakNode(name: 'spinner');
  late final GerakElement<GerakNode> _element = _engine.element(_node, const {
    'x': 0,
  });

  @override
  void initState() {
    super.initState();
    if (widget.keepAwake) {
      _element.run(oscillate, const OscillateParams(by: {'x': 12}, ms: 600));
    } else {
      _element.run(
        springTo,
        const SpringToParams(to: {'x': 20}, stiffness: 2500, damping: 100),
      );
    }
  }

  @override
  void dispose() {
    _engine.dispose();
    _clock.stop();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Moved(
        node: _node,
        child: const SizedBox(
          width: 40,
          height: 40,
          child: ColoredBox(color: Color(0xFFD84315)),
        ),
      ),
    ),
  );
}

void main() {
  group('C5 cue capture and reel sidecar JSON', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('gerak_cue_reel_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    testWidgets('checkScene captures TimedCue and RunCue in report and JSON', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _CueScene(),
        SceneScript.parse('{"steps": [{"wait": 500}], "settle": 200}'),
        loadFonts: false,
      );

      expect(report.clean, isTrue, reason: '$report');
      expect(report.cues, hasLength(2));
      expect(report.cues[0], isA<TimedCue>());
      expect(report.cues[0].name, 'startBeat');
      expect(report.cues[1], isA<RunCue>());
      final runCue = report.cues[1] as RunCue;
      expect(runCue.name, 'landed');
      expect(runCue.move, 'springTo');

      final json = report.toJson();
      final jsonCues = json['cues']! as List<Object?>;
      expect(jsonCues, hasLength(2));
      final first = jsonCues[0]! as Map<String, Object?>;
      final second = jsonCues[1]! as Map<String, Object?>;
      expect(first['kind'], 'timed');
      expect(first['name'], 'startBeat');
      expect(first['at'], isA<double>());
      expect(second['kind'], 'run');
      expect(second['name'], 'landed');
      expect(second['move'], 'springTo');
      expect(second['runId'], runCue.runId);
    });

    testWidgets('renderReel captures cues and writes cues.json sidecar', (
      tester,
    ) async {
      final outDir = '${tempDir.path}/reel';
      final report = await renderReel(
        tester,
        () => const _CueScene(),
        ms: 400,
        fps: 30,
        out: outDir,
        loadFonts: false,
      );

      expect(report.clean, isTrue, reason: '$report');
      expect(report.cues, hasLength(2));
      expect(report.cuesFile, '$outDir/cues.json');
      final sidecar = File(report.cuesFile!);
      expect(sidecar.existsSync(), isTrue);

      final decoded = jsonDecode(sidecar.readAsStringSync()) as List<Object?>;
      expect(decoded, hasLength(2));
      final first = decoded[0]! as Map<String, Object?>;
      final second = decoded[1]! as Map<String, Object?>;
      expect(first['name'], 'startBeat');
      expect(first['kind'], 'timed');
      expect(first['frame'], isA<int>());
      expect(second['name'], 'landed');
      expect(second['kind'], 'run');
      expect(second['move'], 'springTo');
      expect(second['runId'], isA<int>());
      expect(second['frame'], isA<int>());

      final reportJson = report.toJson();
      expect(reportJson['cuesFile'], '$outDir/cues.json');
      expect((reportJson['cues']! as List<Object?>), hasLength(2));
    });

    testWidgets('renderReel leaves cuesFile null when no cues fire', (
      tester,
    ) async {
      final outDir = '${tempDir.path}/quiet';
      final report = await renderReel(
        tester,
        () => const _CueScene(emitCues: false),
        ms: 150,
        fps: 30,
        out: outDir,
        loadFonts: false,
      );

      expect(report.clean, isTrue, reason: '$report');
      expect(report.cues, isEmpty);
      expect(report.cuesFile, isNull);
      expect(File('$outDir/cues.json').existsSync(), isFalse);
    });
  });

  group('C6 frame-cost checks', () {
    final script = SceneScript.parse(
      '{"steps": [{"wait": 350}], "settle": 50}',
    );

    testWidgets(
      'flags CostlyOpacityFinding on large fractional Opacity > 10 frames',
      (tester) async {
        final report = await checkScene(
          tester,
          () => const _OpacityScene(width: 250, height: 250, holdOpacity: 0.5),
          script,
          checkCost: true,
          loadFonts: false,
        );

        expect(report.clean, isFalse, reason: '$report');
        final findings = report.structuredFindings
            .whereType<CostlyOpacityFinding>()
            .toList();
        expect(findings, hasLength(1), reason: '$report');
        expect(findings.single.label, 'panel');
        expect(findings.single.frames, greaterThan(10));
        expect(findings.single.area, closeTo(62500, 1));
      },
    );

    testWidgets('flags standalone RenderOpacity outside any Moved', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _OpacityScene(
          width: 250,
          height: 250,
          rawOpacity: true,
          holdOpacity: 0.5,
        ),
        script,
        checkCost: true,
        loadFonts: false,
      );

      expect(report.clean, isFalse, reason: '$report');
      final findings = report.structuredFindings
          .whereType<CostlyOpacityFinding>()
          .toList();
      expect(findings, hasLength(1), reason: '$report');
      expect(findings.single.label, 'RenderOpacity');
    });

    testWidgets(
      'passes CostlyOpacity check when allowed, short, small, or using fadeScope',
      (tester) async {
        final allowed = await checkScene(
          tester,
          () => const _OpacityScene(
            name: 'sheet 0',
            width: 250,
            height: 250,
            holdOpacity: 0.5,
          ),
          script,
          checkCost: true,
          allowCostlyOpacity: const {'sheet *'},
          loadFonts: false,
        );
        expect(allowed.clean, isTrue, reason: '$allowed');

        final shortFade = await checkScene(
          tester,
          () =>
              const _OpacityScene(width: 250, height: 250, fadeDurationMs: 100),
          SceneScript.parse('{"steps": [{"wait": 200}], "settle": 100}'),
          checkCost: true,
          costlyOpacityFrames: 10,
          loadFonts: false,
        );
        expect(shortFade.clean, isTrue, reason: '$shortFade');

        final small = await checkScene(
          tester,
          () => const _OpacityScene(width: 100, height: 100, holdOpacity: 0.5),
          script,
          checkCost: true,
          loadFonts: false,
        );
        expect(small.clean, isTrue, reason: '$small');

        final scoped = await checkScene(
          tester,
          () => const _OpacityScene(
            width: 250,
            height: 250,
            fadeScope: true,
            holdOpacity: 0.5,
          ),
          script,
          checkCost: true,
          loadFonts: false,
        );
        expect(scoped.clean, isTrue, reason: '$scoped');
      },
    );

    testWidgets('a faded page counts until an opaque route covers it', (
      tester,
    ) async {
      final nav = GlobalKey<NavigatorState>();
      Future<SceneReport> check({required bool opaque}) => checkScene(
        tester,
        () => WidgetsApp(
          key: UniqueKey(),
          navigatorKey: nav,
          color: const Color(0xFFFFFFFF),
          onGenerateRoute: (_) => GerakPageRoute<void>(
            builder: (_) =>
                const _OpacityScene(width: 250, height: 250, holdOpacity: 0.5),
          ),
        ),
        SceneScript.parse(
          '{"steps": [{"frame": "push"}, {"wait": 600}], "settle": 50}',
        ),
        atFrame: (_) async {
          nav.currentState!.push<void>(
            GerakPageRoute<void>(
              opaque: opaque,
              transitionDuration: const Duration(milliseconds: 50),
              builder: (_) => const SizedBox.expand(),
            ),
          );
        },
        checkCost: true,
        loadFonts: false,
      );

      final covered = await check(opaque: true);
      expect(covered.clean, isTrue, reason: '$covered');
      final seen = await check(opaque: false);
      expect(
        seen.structuredFindings.whereType<CostlyOpacityFinding>(),
        hasLength(1),
        reason: '$seen',
      );
    });

    group('text that changes size', () {
      Iterable<ResizedTextFinding> resized(SceneReport report) =>
          report.structuredFindings.whereType<ResizedTextFinding>();

      Future<SceneReport> check(
        WidgetTester tester, {
        String text = 'A long line of text on a page',
        String key = 'scale',
        double to = 0.9,
        Set<String> allow = const {},
      }) => checkScene(
        tester,
        () => _TextScene(text: text, channel: key, to: to),
        SceneScript.parse('{"steps": [{"wait": 500}], "settle": 50}'),
        checkCost: true,
        allowResizedText: allow,
        loadFonts: false,
      );

      testWidgets('is flagged by the node that scales it', (tester) async {
        final report = await check(tester);
        final finding = resized(report).single;
        expect(finding.label, 'page');
        expect(finding.sizes, greaterThan(15));
        expect(finding.letters, 22);
        expect(report.clean, isFalse);

        final allowed = await check(tester, allow: const {'page'});
        expect(allowed.clean, isTrue, reason: '$allowed');
      });

      testWidgets('passes when it moves, is short, or hardly changes', (
        tester,
      ) async {
        for (final report in [
          await check(tester, key: 'x', to: 40),
          await check(tester, key: 'rotate', to: 90),
          await check(tester, text: 'Play'),
          await check(tester, to: 0.995),
        ]) {
          expect(resized(report), isEmpty, reason: '$report');
        }
      });

      testWidgets('is flagged with its words after its page has closed', (
        tester,
      ) async {
        final nav = GlobalKey<NavigatorState>();
        final report = await checkScene(
          tester,
          () => WidgetsApp(
            navigatorKey: nav,
            color: const Color(0xFFFFFFFF),
            onGenerateRoute: (_) =>
                GerakPageRoute<void>(builder: (_) => const SizedBox.expand()),
          ),
          SceneScript.parse(
            '{"steps": [{"frame": "push"}, {"wait": 900}, '
            '{"frame": "pop"}, {"wait": 900}], "settle": 50}',
          ),
          atFrame: (name) async {
            if (name == 'pop') return nav.currentState!.pop();
            nav.currentState!.push<void>(
              GerakPageRoute<void>(
                builder: (_) => const _TextScene(
                  text: 'A long line of text on a page',
                  to: 0.9,
                ),
              ),
            );
          },
          checkCost: true,
          loadFonts: false,
        );
        expect(find.byType(_TextScene), findsNothing);
        final finding = resized(report).single;
        expect(finding.label, 'page');
        expect(finding.letters, 22);
        expect(finding.text, 'A long line of text on a...');
      });

      testWidgets('on a page: a live zoom is flagged, a picture passes', (
        tester,
      ) async {
        final nav = GlobalKey<NavigatorState>();
        Future<SceneReport> push(RouteMotion motion) => checkScene(
          tester,
          () => WidgetsApp(
            key: UniqueKey(),
            navigatorKey: nav,
            color: const Color(0xFFFFFFFF),
            onGenerateRoute: (_) => GerakPageRoute<void>(
              builder: (_) => const _TextScene(text: 'home', to: 1),
            ),
          ),
          SceneScript.parse(
            '{"steps": [{"frame": "push"}, {"wait": 900}], "settle": 50}',
          ),
          atFrame: (_) async {
            nav.currentState!.push<void>(
              GerakPageRoute<void>(
                motion: motion,
                builder: (_) =>
                    const Center(child: Text('A long line of text on a page')),
              ),
            );
          },
          checkCost: true,
          loadFonts: false,
        );
        expect(
          resized(await push(RouteMotion.sharedAxisScaled(live: true)))
              .single
              .label,
          'text',
        );
        expect(resized(await push(RouteMotion.sharedAxisScaled())), isEmpty);
        expect(resized(await push(RouteMotion.fadeThrough())), isEmpty);
      });
    });

    group('pictures taken again', () {
      Future<SceneReport> check(
        WidgetTester tester, {
        required bool keepsChild,
        required bool changes,
        Set<String> allow = const {},
      }) => checkScene(
        tester,
        () => _PictureScene(keepsChild: keepsChild, changes: changes),
        SceneScript.parse(
          '{"steps": [{"tap": {"key": "next"}}, {"wait": 50}, '
          '{"tap": {"key": "next"}}, {"wait": 50}, '
          '{"tap": {"key": "next"}}, {"wait": 600}], "settle": 50}',
        ),
        checkCost: true,
        allowSamePictures: allow,
        loadFonts: false,
      );

      testWidgets('with nothing changed are flagged', (tester) async {
        final report = await check(tester, keepsChild: false, changes: false);
        expect(report.clean, isFalse, reason: '$report');
        final finding = report.structuredFindings
            .whereType<SamePictureFinding>()
            .single;
        expect(finding.label, 'cover');
        expect(finding.times, 3);
        expect((finding.width, finding.height), (150, 90));

        final allowed = await check(
          tester,
          keepsChild: false,
          changes: false,
          allow: const {'cover'},
        );
        expect(allowed.clean, isTrue, reason: '$allowed');
      });

      testWidgets('pass when the child changed, or was kept', (tester) async {
        final changed = await check(tester, keepsChild: false, changes: true);
        expect(changed.clean, isTrue, reason: '$changed');
        final kept = await check(tester, keepsChild: true, changes: false);
        expect(kept.clean, isTrue, reason: '$kept');
      });
    });

    testWidgets(
      'flags AwakeAtRestFinding when awake at settle, passes when asleep or idle',
      (tester) async {
        final settleScript = SceneScript.parse(
          '{"steps": [{"wait": 200}], "settle": 150}',
        );

        final awake = await checkScene(
          tester,
          () => const _AwakeScene(keepAwake: true),
          settleScript,
          checkCost: true,
          loadFonts: false,
        );
        expect(awake.clean, isFalse, reason: '$awake');
        expect(awake.awakeAtRest, 1);
        final findings = awake.structuredFindings
            .whereType<AwakeAtRestFinding>()
            .toList();
        expect(findings, hasLength(1), reason: '$awake');
        expect(findings.single.awakeCount, 1);
        expect(findings.single.maxAllowed, 0);
        expect(findings.single.nodes, ['spinner']);
        expect(awake.toJson()['awakeAtRest'], 1);

        final asleep = await checkScene(
          tester,
          () => const _AwakeScene(keepAwake: false),
          SceneScript.parse('{"steps": [{"wait": 600}], "settle": 200}'),
          checkCost: true,
          loadFonts: false,
        );
        expect(asleep.clean, isTrue, reason: '$asleep');
        expect(asleep.awakeAtRest, 0);

        final idled = await checkScene(
          tester,
          () => const _AwakeScene(keepAwake: true),
          settleScript,
          checkCost: true,
          idle: const {'spinner'},
          loadFonts: false,
        );
        expect(idled.clean, isTrue, reason: '$idled');
        expect(idled.awakeAtRest, 0);
      },
    );
  });

  group('SceneFinding sealed hierarchy', () {
    test('supports exhaustive switch across all variants', () {
      const all = <SceneFinding>[
        DrawnDiffersFinding(
          label: 'box',
          at: 16.67,
          changed: ['Opacity'],
          message: 'drawn differs: box',
        ),
        HeldOverTextFinding(
          label: 'badge',
          base: 'badge',
          text: 'Hello',
          at: 300,
          message: 'held over text: badge',
        ),
        DrawnUnmovedFinding(
          label: 'veil',
          since: 0,
          at: 16.67,
          detail: 'opacity 1.000 to 0.000',
          message: 'drawn unmoved: veil',
        ),
        ReducedTravelFinding(
          label: 'card',
          at: 100,
          translationPx: 40,
          rotationDeg: 20,
          scaleDelta: 0.2,
          message: 'reduced travel: card',
        ),
        AutoMotionFinding(
          label: 'beacon',
          durationMs: 5200,
          message: 'auto motion: beacon',
        ),
        CostlyOpacityFinding(
          label: 'panel',
          frames: 15,
          area: 62500,
          message: 'costly opacity: panel',
        ),
        SamePictureFinding(
          label: 'cover',
          times: 4,
          width: 300,
          height: 300,
          message: 'same picture: cover',
        ),
        ResizedTextFinding(
          label: 'page',
          sizes: 14,
          letters: 200,
          text: 'Library',
          message: 'resized text: page',
        ),
        AwakeAtRestFinding(
          awakeCount: 2,
          maxAllowed: 0,
          nodes: ['a', 'b'],
          message: 'awake at rest: 2',
        ),
        DroppedKeysFinding(
          label: 'page',
          move: 'fade',
          keys: ['veil'],
          calm: true,
          at: 100,
          message: 'dropped keys: page',
        ),
        OldPictureFinding(
          label: 'bar',
          where: Rect.fromLTWH(1, 2, 3, 4),
          at: 100,
          message: 'old picture: bar',
        ),
        SameBuildFinding(
          widget: 'ListenableBuilder',
          place: 'counter_page.dart:12',
          frames: 12,
          since: 16.67,
          message: 'same build: ListenableBuilder',
        ),
        HiddenPaintFinding(
          label: 'under',
          frames: 24,
          screenShare: 0.42,
          message: 'hidden paint: under',
        ),
      ];

      final kinds = <String>[];
      for (final finding in all) {
        final summary = switch (finding) {
          DrawnDiffersFinding(:final kind, :final changed) =>
            '$kind:${changed.length}',
          HeldOverTextFinding(:final kind, :final text) => '$kind:$text',
          DrawnUnmovedFinding(:final kind, :final detail) => '$kind:$detail',
          ReducedTravelFinding(:final kind, :final translationPx) =>
            '$kind:$translationPx',
          AutoMotionFinding(:final kind, :final durationMs) =>
            '$kind:$durationMs',
          OldPictureFinding(:final kind, :final at) => '$kind:$at',
          CostlyOpacityFinding(:final kind, :final frames) => '$kind:$frames',
          SamePictureFinding(:final kind, :final times) => '$kind:$times',
          ResizedTextFinding(:final kind, :final sizes) => '$kind:$sizes',
          AwakeAtRestFinding(:final kind, :final awakeCount) =>
            '$kind:$awakeCount',
          DroppedKeysFinding(:final kind, :final keys) => '$kind:$keys',
          SameBuildFinding(:final kind, :final frames) => '$kind:$frames',
          HiddenPaintFinding(:final kind, :final frames) => '$kind:$frames',
        };
        kinds.add(finding.kind);
        expect(summary, startsWith('${finding.kind}:'));
        expect(finding.toJson()['kind'], finding.kind);
        expect(finding.toJson()['message'], finding.message);
        expect(finding.toString(), finding.message);
      }

      expect(kinds, [
        'drawnDiffers',
        'heldOverText',
        'drawnUnmoved',
        'reducedTravel',
        'autoMotion',
        'costlyOpacity',
        'samePicture',
        'resizedText',
        'awakeAtRest',
        'droppedKeys',
        'oldPicture',
        'sameBuild',
        'hiddenPaint',
      ]);
    });
  });
}
