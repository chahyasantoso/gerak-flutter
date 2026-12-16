import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

import 'scenes.dart';

final _tapAndWait = SceneScript.parse('''
{"steps": [{"frame": "start"}, {"tap": {"key": "go"}}, {"wait": 1500}, {"frame": "end"}]}
''');

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('scene_check_'));
  tearDown(() => temp.deleteSync(recursive: true));

  testWidgets('a spring on tap is clean, followed, and draws a sheet', (
    tester,
  ) async {
    final sheet = '${temp.path}/sheet.png';
    final report = await checkScene(
      tester,
      () => const BoxScene(onTap: springRight),
      _tapAndWait,
      sheet: sheet,
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(report.nodes, 1);
    expect(report.moved, 1);
    expect(File(sheet).lengthSync(), greaterThan(1000));
    expect(report.toJson()['followed'], {'nodes': 1, 'moved': 1});
  });

  testWidgets('a move that leaps mid-run is a jump', (tester) async {
    final report = await checkScene(
      tester,
      () => const BoxScene(onTap: easeThenJump),
      _tapAndWait,
    );
    expect(report.clean, isFalse);
    expect(
      report.jumps.single,
      startsWith('box drawn position jumps 1 time, the largest 6'),
    );
  });

  testWidgets('a loop that wraps round out of view is no jump', (tester) async {
    final script = SceneScript.parse(
      '{"steps": [{"tap": {"key": "go"}}, {"wait": 4200}], "settle": 100}',
    );
    final hidden = await checkScene(
      tester,
      () => const BoxScene(onTap: wrapOffScreen),
      script,
    );
    expect(hidden.jumps, isEmpty, reason: '$hidden');

    final seen = await checkScene(
      tester,
      () => const BoxScene(onTap: wrapOnScreen),
      script,
    );
    expect(seen.jumps.single, startsWith('box drawn position jumps'));
  });

  testWidgets('a layout slot that moves for one frame is a blink', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => const BlinkScene(),
      SceneScript.parse('{"steps": [{"wait": 600}], "settle": 100}'),
    );
    expect(report.jumps, hasLength(1), reason: '$report');
    expect(
      report.jumps.single,
      contains('item is drawn somewhere else for one frame 1 time'),
    );
  });

  testWidgets('an opacity changed beside the pose is drawn differs', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => BoxScene(
        onTap: (_) {},
        wrapBox: (box) => _Fading(child: box),
      ),
      _tapAndWait,
    );
    expect(report.findings.single, startsWith('drawn differs: box'));
    expect(
      report.findings.single,
      contains('(FadeTransition in AnimatedOpacity)'),
      reason: 'names the widget that changed it',
    );
  });

  testWidgets('a Moved whose node no element moves is a warning, not a fault', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => const BoxScene(onTap: springRight, loose: true),
      _tapAndWait,
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(
      report.warnings.single,
      startsWith('no element: the engine never wrote loose'),
    );
    expect('$report', contains('warnings:'));
  });

  testWidgets('padding gives the view a notch and home bar for the check', (
    tester,
  ) async {
    EdgeInsets? seen;
    final report = await checkScene(
      tester,
      () => Builder(
        builder: (context) {
          seen = MediaQueryData.fromView(View.of(context)).padding;
          return const BoxScene(onTap: springRight);
        },
      ),
      _tapAndWait,
      padding: const EdgeInsets.only(top: 47, bottom: 34),
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(seen, const EdgeInsets.only(top: 47, bottom: 34));
  });

  testWidgets(
    'a transform or opacity at rest that comes or goes draws nothing different',
    (tester) async {
      final report = await checkScene(
        tester,
        () => BoxScene(
          onTap: (_) {},
          wrapBox: (box) => _Dropping(child: box),
        ),
        _tapAndWait,
      );
      expect(
        report.findings.where((f) => f.startsWith('drawn differs')),
        isEmpty,
        reason: '$report',
      );
    },
  );

  testWidgets(
    'a node that comes to rest over text is held over text, unless allowed',
    (tester) async {
      final over = await checkScene(
        tester,
        () => const BoxScene(onTap: springRight, textUnder: true),
        _tapAndWait,
      );
      expect(
        over.findings.single,
        startsWith('held over text: box rests over "Hello there, reader"'),
      );

      final allowed = await checkScene(
        tester,
        () => const BoxScene(onTap: springRight, textUnder: true),
        _tapAndWait,
        allowOverlap: {'box'},
      );
      expect(allowed.findings, isEmpty, reason: '$allowed');
    },
  );

  testWidgets('a target that matches nothing is an error', (tester) async {
    final report = await checkScene(
      tester,
      () => const BoxScene(onTap: springRight),
      SceneScript.parse('{"steps": [{"tap": {"text": "Nope"}}]}'),
    );
    expect(report.errors.single, contains('no widget to tap with text "Nope"'));
  });

  testWidgets('a drag moves the pointer over the frames', (tester) async {
    var drags = 0.0;
    final report = await checkScene(
      tester,
      () => Directionality(
        textDirection: TextDirection.ltr,
        child: GestureDetector(
          key: const ValueKey('pad'),
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (d) => drags += d.delta.dy,
          child: BoxScene(onTap: springRight),
        ),
      ),
      SceneScript.parse(
        '{"steps": [{"drag": {"key": "pad"}, "by": [0, -120], "ms": 200}]}',
      ),
    );
    expect(report.errors, isEmpty);
    expect(drags, closeTo(-120, 30));
  });

  test('a scene script that does not fit names the step', () {
    expect(
      () => SceneScript.parse(
        '{"steps": [{"wait": 10}, {"drag": {"key": "a"}}]}',
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('step 2'),
        ),
      ),
    );
    expect(
      () => SceneScript.parse('{"steps": [{"tap": {"id": "a"}}]}'),
      throwsA(isA<FormatException>()),
    );
    expect(SceneScript.parse('[{"wait": 10}]').steps.single, isA<WaitStep>());
  });

  testWidgets('a reel renders frames, an mp4 and a sheet, and verifies', (
    tester,
  ) async {
    final out = '${temp.path}/reel';
    final hasFfmpeg = Process.runSync('which', ['ffmpeg']).exitCode == 0;
    final report = await renderReel(
      tester,
      () => const ReelScene(),
      ms: 500,
      fps: 30,
      out: out,
      verify: true,
      sheet: '${temp.path}/reel.png',
      mp4: hasFfmpeg ? '${temp.path}/reel.mp4' : null,
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(report.frames, 16);
    expect(report.same, isTrue);
    expect(File('$out/frame-00000.png').existsSync(), isTrue);
    expect(File('$out/frame-00015.png').existsSync(), isTrue);
    expect(File('${temp.path}/reel.png').existsSync(), isTrue);
    if (hasFfmpeg) {
      expect(File('${temp.path}/reel.mp4').lengthSync(), greaterThan(500));
    }
  });

  testWidgets('a reel plays a script: its tap moves the box, and verifies', (
    tester,
  ) async {
    late GerakElement<GerakNode> box;
    final report = await renderReel(
      tester,
      () => BoxScene(
        onTap: (element) {
          box = element;
          springRight(element);
        },
      ),
      script: SceneScript.parse(
        '{"steps": [{"wait": 100}, {"tap": {"key": "go"}}, {"frame": "x"}], "settle": 1500}',
      ),
      fps: 30,
      out: '${temp.path}/scripted',
      verify: true,
    );
    expect(report.clean, isTrue, reason: '$report');
    // 100 ms, the tap's frame and 1500 ms to settle at 30 frames a second, and the first frame.
    expect(report.frames, 50);
    expect(report.same, isTrue);
    expect(box.node.pose['x'], closeTo(300, 1));
  });

  testWidgets('a reel names a scripted tap with nothing to tap', (
    tester,
  ) async {
    final report = await renderReel(
      tester,
      () => BoxScene(onTap: springRight),
      script: SceneScript.parse(
        '{"steps": [{"tap": {"key": "nothing"}}], "settle": 100}',
      ),
      fps: 30,
      out: '${temp.path}/missing',
    );
    expect(report.clean, isFalse);
    expect(
      report.errors.single,
      'tap at 0 ms: no widget to tap with key "nothing"',
    );
  });

  testWidgets('a reel that draws differently each render fails verify', (
    tester,
  ) async {
    var renders = 0;
    final report = await renderReel(
      tester,
      () => ReelScene(drift: () => (renders++) * 40.0),
      ms: 200,
      fps: 30,
      out: '${temp.path}/drift',
      verify: true,
    );
    expect(report.clean, isFalse);
    expect(report.same, isFalse);
    expect(
      report.differences.first,
      'frame 0 (0 ms) differed on the second render',
    );
  });
}

/// Fades its child out when tapped anywhere above it, with its own animation: a second owner.
class _Fading extends StatefulWidget {
  final Widget child;
  const _Fading({required this.child});

  @override
  State<_Fading> createState() => _FadingState();
}

class _FadingState extends State<_Fading> {
  var faded = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => faded = true);
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: faded ? 0.3 : 1,
    duration: const Duration(milliseconds: 300),
    child: widget.child,
  );
}

/// Holds a still opacity of 1 and a transform that moves nothing round its child, then drops
/// both after 300 ms, as a page that leaves a `PageView` takes a plain switch with it.
class _Dropping extends StatefulWidget {
  final Widget child;
  const _Dropping({required this.child});

  @override
  State<_Dropping> createState() => _DroppingState();
}

class _DroppingState extends State<_Dropping> {
  var dropped = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => dropped = true);
    });
  }

  @override
  Widget build(BuildContext context) => dropped
      ? widget.child
      : Opacity(
          opacity: 1,
          child: Transform(transform: Matrix4.identity(), child: widget.child),
        );
}
