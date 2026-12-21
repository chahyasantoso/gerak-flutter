import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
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

  testWidgets('atFrame runs at each frame step, with no sheet too', (
    tester,
  ) async {
    final labels = <String>[];
    final report = await checkScene(
      tester,
      () => const BoxScene(onTap: springRight),
      _tapAndWait,
      atFrame: (label) async {
        labels.add(label);
        await tester.pump();
      },
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(labels, ['start', 'end']);
  });

  testWidgets('time keeps step with the script while every engine rests', (
    tester,
  ) async {
    // Nothing moves before the tap, so no frame is asked for: the check must still count time
    // from the fake clock, not from the last frame drawn.
    final at = <String, DateTime>{};
    final report = await checkScene(
      tester,
      () => const BoxScene(onTap: springRight),
      SceneScript.parse('''
{"steps": [{"frame": "start"}, {"wait": 2000}, {"frame": "rested"},
  {"tap": {"key": "go"}}, {"wait": 1500}, {"frame": "end"}]}
'''),
      atFrame: (label) async => at[label] = tester.binding.clock.now(),
    );
    expect(report.clean, isTrue, reason: '$report');
    Matcher near(int ms) => inInclusiveRange(ms - 20, ms + 20);
    expect(at['rested']!.difference(at['start']!).inMilliseconds, near(2000));
    expect(
      at['end']!.difference(at['start']!).inMilliseconds,
      near(2000 + 17 + 1500),
    );
    expect(report.moved, 1, reason: 'the box sprang on the tap');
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

  testWidgets('a finding names the named node it is drawn inside', (
    tester,
  ) async {
    final row = GerakNode(name: 'row 3');
    final report = await checkScene(
      tester,
      () => Moved(
        node: row,
        child: const BoxScene(onTap: easeThenJump),
      ),
      _tapAndWait,
    );
    expect(
      report.jumps.single,
      startsWith('box (in row 3) drawn position jumps 1 time'),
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
    expect(
      report.findings.single,
      contains('AnimatedOpacity animates on its own ticker'),
    );
    expect(report.findings.single, contains('use Eased in its place'));
  });

  testWidgets('the same fade made with Eased is followed and clean', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => BoxScene(
        onTap: (_) {},
        wrapBox: (box) => _Fading(eased: true, child: box),
      ),
      _tapAndWait,
    );
    expect(
      report.findings.where((f) => f.startsWith('drawn differs')),
      isEmpty,
      reason: '$report',
    );
    expect(report.jumps, isEmpty, reason: '$report');
  });

  testWidgets(
    'a Moved drawn as it is until its element fades it in one frame is drawn unmoved',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const BoxScene(onTap: springRight, loose: true, looseOnTap: true),
        _tapAndWait,
      );
      expect(report.clean, isFalse);
      expect(
        report.findings.single,
        startsWith(
          'drawn unmoved: loose shows as it is from 0 ms, before the engine first writes it at '
          '16.67 ms (opacity 1.000 to 0.000)',
        ),
      );

      final hidden = await checkScene(
        tester,
        () => const BoxScene(
          onTap: springRight,
          loose: true,
          looseOnTap: true,
          looseRest: {'opacity': 0},
        ),
        _tapAndWait,
      );
      expect(
        hidden.clean,
        isTrue,
        reason: 'unseen from its rest pose: $hidden',
      );
      expect(hidden.warnings, isEmpty, reason: '$hidden');
    },
  );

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

      // `name *` covers the node and those named after it, but not a name that only starts alike.
      final family = await checkScene(
        tester,
        () => const BoxScene(onTap: springRight, textUnder: true),
        _tapAndWait,
        allowOverlap: {'box *'},
      );
      expect(family.findings, isEmpty, reason: '$family');
      final unlike = await checkScene(
        tester,
        () => const BoxScene(onTap: springRight, textUnder: true),
        _tapAndWait,
        allowOverlap: {'bo *'},
      );
      expect(unlike.findings, hasLength(1), reason: '$unlike');
    },
  );

  testWidgets('a node turned in place is held over text by its upright box', (
    tester,
  ) async {
    // Turned 45 degrees about its centre, the 40 px square's box is about 57 px wide and would
    // reach 8 px into the text; upright, it ends where the text starts.
    Future<SceneReport> turnTo(double x) => checkScene(
      tester,
      () => BoxScene(
        onTap: (box) =>
            box.run(easeTo, EaseToParams(to: {'x': x, 'rotate': 45}, ms: 300)),
        textUnder: true,
        text: 'Hi',
        boxAlignment: Alignment.center,
      ),
      _tapAndWait,
    );
    final beside = await turnTo(238);
    expect(beside.findings, isEmpty, reason: '$beside');
    final over = await turnTo(262);
    expect(
      over.findings.single,
      startsWith('held over text: box rests over "Hi"'),
    );
  });

  testWidgets('text that cannot be seen is not held over', (tester) async {
    for (final (what, scene) in <(String, BoxScene)>[
      (
        'under a solid panel',
        const BoxScene(onTap: springRight, textUnder: true, coverText: true),
      ),
      (
        'under a solid panel whose rounded corners are clear of it',
        BoxScene(
          onTap: springRight,
          textUnder: true,
          cover: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
      (
        'at an opacity of 0',
        BoxScene(
          onTap: springRight,
          textUnder: true,
          wrapText: (text) => Opacity(opacity: 0, child: text),
        ),
      ),
      (
        'offstage',
        BoxScene(
          onTap: springRight,
          textUnder: true,
          wrapText: (text) => Offstage(child: text),
        ),
      ),
      (
        'scrolled out of its list',
        BoxScene(
          onTap: springRight,
          textUnder: true,
          wrapText: (text) => SizedBox(
            width: 200,
            height: 20,
            child: ListView(
              controller: ScrollController(initialScrollOffset: 200),
              children: [text, const SizedBox(height: 400)],
            ),
          ),
        ),
      ),
    ]) {
      final report = await checkScene(tester, () => scene, _tapAndWait);
      expect(
        report.findings.where((f) => f.startsWith('held over text')),
        isEmpty,
        reason: 'text $what: $report',
      );
    }
  });

  testWidgets('text at the rounded corner of a panel over it is held over', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => const BoxScene(
        onTap: springRight,
        textUnder: true,
        cover: DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFFFFFFFF),
            borderRadius: BorderRadius.only(topLeft: Radius.circular(48)),
          ),
        ),
      ),
      _tapAndWait,
    );
    expect(
      report.findings.where((f) => f.startsWith('held over text')),
      isNotEmpty,
      reason: '$report',
    );
  });

  testWidgets('an idle loop is not waited for or listed as still moving', (
    tester,
  ) async {
    void breathe(GerakElement<GerakNode> box) => box.run(
      oscillate,
      const OscillateParams(by: {'scale': 0.05}, ms: 1200),
    );
    final busy = await checkScene(
      tester,
      () => BoxScene(onTap: breathe),
      _tapAndWait,
    );
    expect(busy.stillMoving, ['box']);
    expect('$busy', contains('pass a name in idle if it loops on purpose'));

    final idle = await checkScene(
      tester,
      () => BoxScene(onTap: breathe),
      _tapAndWait,
      idle: {'box'},
    );
    expect(idle.stillMoving, isEmpty, reason: '$idle');
    expect(idle.frames, lessThan(busy.frames), reason: 'it settles at once');
  });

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

  testWidgets('a type step types into the field a letter at a time', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'Leg ');
    addTearDown(controller.dispose);
    final seen = <String>[];
    final report = await checkScene(
      tester,
      () => _Field(controller: controller, onChanged: seen.add),
      SceneScript.parse(
        '{"steps": [{"type": {"key": "name"}, "text": "day", "ms": 100}], "settle": 100}',
      ),
      fps: 30,
    );
    // Nothing here is moved by gerak, so that is the one error.
    expect(report.errors, everyElement(startsWith('followed no Moved node')));
    expect(controller.text, 'Leg day');
    expect(seen, ['Leg d', 'Leg da', 'Leg day']);
  });

  testWidgets('a hold presses long enough for a long press, then moves', (
    tester,
  ) async {
    var held = 0;
    var moved = Offset.zero;
    final report = await checkScene(
      tester,
      () => Directionality(
        textDirection: TextDirection.ltr,
        child: GestureDetector(
          key: const ValueKey('card'),
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (_) => held += 1,
          onLongPressMoveUpdate: (d) => moved = d.offsetFromOrigin,
          child: const SizedBox.expand(),
        ),
      ),
      SceneScript.parse(
        '{"steps": [{"hold": {"key": "card"}, "ms": 700, "by": [0, 90], "moveMs": 200}], "settle": 100}',
      ),
    );
    // Nothing here is moved by gerak, so that is the one error.
    expect(report.errors, everyElement(startsWith('followed no Moved node')));
    expect(held, 1);
    expect(moved.dy, closeTo(90, 1));
  });

  testWidgets('a type step with no field in its target is an error', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => const BoxScene(onTap: springRight),
      SceneScript.parse(
        '{"steps": [{"type": {"key": "go"}, "text": "hi"}], "settle": 100}',
      ),
    );
    expect(
      report.errors.single,
      contains('no text field to type in with key "go"'),
    );
  });

  testWidgets('a reel types and holds as the scene check does', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final report = await renderReel(
      tester,
      () => _Field(controller: controller, onChanged: (_) {}),
      script: SceneScript.parse(
        '{"steps": [{"type": {"key": "name"}, "text": "Back day", "ms": 200}, {"hold": {"key": "name"}, "ms": 100}], "settle": 100}',
      ),
      fps: 30,
      out: '${temp.path}/typed',
    );
    expect(report.errors, isEmpty);
    expect(controller.text, 'Back day');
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
    final typed = SceneScript.parse(
      '[{"type": {"key": "a"}, "text": "abc"}, {"hold": {"key": "a"}}]',
    ).steps;
    expect((typed[0] as TypeStep).ms, 180);
    expect((typed[1] as HoldStep).ms, 700);
    expect(
      () => SceneScript.parse('[{"type": {"key": "a"}}]'),
      throwsA(isA<FormatException>()),
    );
  });

  testWidgets('a reel renders frames, an mp4 and a sheet, and verifies', (
    tester,
  ) async {
    final out = '${temp.path}/reel';
    final hasFfmpeg = _hasFfmpeg();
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

  testWidgets('a cut on a parent Moved splits runs for nested children too', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => const _ParentCutScene(),
      _tapAndWait,
    );
    expect(report.jumps, isEmpty, reason: '$report');
  });

  testWidgets(
    'a child Moved hidden under an opaque ancestor opacity is ignored',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const _ParentHiddenScene(),
        _tapAndWait,
      );
      expect(report.jumps, isEmpty, reason: '$report');
      expect(report.findings, isEmpty, reason: '$report');
    },
  );

  testWidgets(
    'a Moved node hidden underneath an opaque layer is not held over text',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const _CoveredMovedScene(),
        _tapAndWait,
      );
      expect(report.findings, isEmpty, reason: '$report');
    },
  );

  testWidgets('semantics targets work for tap and drag steps', (tester) async {
    var tapped = 0;
    var dragged = 0.0;
    final report = await checkScene(
      tester,
      () => _SemanticsScene(
        onTap: () => tapped += 1,
        onDrag: (dy) => dragged += dy,
      ),
      SceneScript.parse('''
        {"steps": [
          {"tap": {"semantics": "Where it goes"}},
          {"drag": {"semantics": "Where it goes"}, "by": [0, -100], "ms": 200}
        ]}
      '''),
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
    expect(tapped, 1);
    expect(dragged, closeTo(-100, 30));
  });

  testWidgets(
    'steady motion crossing the fade-in threshold before stopping is not a jump',
    (tester) async {
      void runMove(GerakElement<GerakNode> box, {required bool jump}) {
        box
          ..set(const {'x': 0, 'opacity': 0})
          ..run(
            keyframes,
            KeyframesParams(
              stops: [
                const Keyframe(at: 0, to: {'x': 0, 'opacity': 0}),
                const Keyframe(at: 16.67, to: {'x': 12, 'opacity': 0.02}),
                const Keyframe(at: 33.34, to: {'x': 24, 'opacity': 0.08}),
                const Keyframe(at: 50, to: {'x': 24, 'opacity': 1}),
                if (jump) ...const [
                  Keyframe(at: 120, to: {'x': 24, 'opacity': 1}),
                  Keyframe(at: 121, to: {'x': 90, 'opacity': 1}),
                ],
              ],
            ),
          );
      }

      final clean = await checkScene(
        tester,
        () => BoxScene(onTap: (box) => runMove(box, jump: false)),
        _tapAndWait,
      );
      expect(clean.jumps, isEmpty, reason: '$clean');

      final jumped = await checkScene(
        tester,
        () => BoxScene(onTap: (box) => runMove(box, jump: true)),
        _tapAndWait,
      );
      expect(jumped.jumps, isNotEmpty, reason: '$jumped');
    },
  );
}

bool _hasFfmpeg() {
  try {
    return Process.runSync('ffmpeg', const ['-version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

/// Fades its child out when tapped anywhere above it, with its own animation: a second owner.
class _Fading extends StatefulWidget {
  final Widget child;

  /// Fades with gerak's `Eased` in place of `AnimatedOpacity`.
  final bool eased;
  const _Fading({required this.child, this.eased = false});

  @override
  State<_Fading> createState() => _FadingState();
}

class _FadingState extends State<_Fading> {
  var faded = false;
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => faded = true);
    });
  }

  @override
  Widget build(BuildContext context) => widget.eased
      ? Eased(
          engine: engine,
          opacity: faded ? 0.3 : 1,
          ms: 300,
          name: 'fade',
          child: widget.child,
        )
      : AnimatedOpacity(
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

class _Field extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  const _Field({required this.controller, required this.onChanged});

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 200,
          child: EditableText(
            key: const ValueKey('name'),
            controller: widget.controller,
            focusNode: _focus,
            style: const TextStyle(fontSize: 16),
            cursorColor: const Color(0xFF000000),
            backgroundCursorColor: const Color(0xFF888888),
            onChanged: widget.onChanged,
          ),
        ),
      ),
    ),
  );
}

class _ParentCutScene extends StatefulWidget {
  const _ParentCutScene();

  @override
  State<_ParentCutScene> createState() => _ParentCutSceneState();
}

class _ParentCutSceneState extends State<_ParentCutScene> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  final parentNode = GerakNode(name: 'parent');
  final childNode = GerakNode(name: 'child');
  late final parent = engine.element(parentNode, const {'x': 0, 'y': 0});
  late final child = engine.element(childNode, const {'x': 0});

  @override
  void initState() {
    super.initState();
    // Made at once, so both nodes are written before the first frame.
    parent;
    child;
  }

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          child: Moved(
            node: parentNode,
            child: Moved(
              node: childNode,
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
        Positioned(
          left: 0,
          bottom: 0,
          child: GestureDetector(
            key: const ValueKey('go'),
            onTap: () {
              parent.set(const {'x': 300, 'y': 200});
              child.run(easeTo, const EaseToParams(to: {'x': 50}, ms: 200));
            },
            child: const SizedBox(width: 80, height: 40),
          ),
        ),
      ],
    ),
  );
}

class _ParentHiddenScene extends StatefulWidget {
  const _ParentHiddenScene();

  @override
  State<_ParentHiddenScene> createState() => _ParentHiddenSceneState();
}

class _ParentHiddenSceneState extends State<_ParentHiddenScene> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  final parentNode = GerakNode(name: 'parent');
  final childNode = GerakNode(name: 'child');
  late final parent = engine.element(parentNode, const {'opacity': 0});
  late final child = engine.element(childNode, const {'x': 0});

  @override
  void initState() {
    super.initState();
    // Made at once, so both nodes are written before the first frame.
    parent;
    child;
  }

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        const Positioned(
          left: 280,
          top: 0,
          child: Text('Covered background text'),
        ),
        Positioned(
          left: 0,
          top: 0,
          child: Moved(
            node: parentNode,
            child: Moved(
              node: childNode,
              child: Container(
                width: 40,
                height: 40,
                color: const Color(0xFF3366CC),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          bottom: 0,
          child: GestureDetector(
            key: const ValueKey('go'),
            onTap: () {
              parent.set(const {'opacity': 0});
              easeThenJump(child);
            },
            child: const SizedBox(width: 80, height: 40),
          ),
        ),
      ],
    ),
  );
}

class _CoveredMovedScene extends StatefulWidget {
  const _CoveredMovedScene();

  @override
  State<_CoveredMovedScene> createState() => _CoveredMovedSceneState();
}

class _CoveredMovedSceneState extends State<_CoveredMovedScene> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  final node = GerakNode(name: 'under');
  late final box = engine.element(node, const {'x': 0, 'y': 0});

  @override
  void initState() {
    super.initState();
    box;
  }

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          child: Moved(
            node: node,
            alignment: Alignment.topLeft,
            child: Container(
              width: 40,
              height: 40,
              color: const Color(0xFF3366CC),
            ),
          ),
        ),
        const Positioned.fill(child: ColoredBox(color: Color(0xFFFFFFFF))),
        const Positioned(left: 280, top: 0, child: Text('Top overlay label')),
        Positioned(
          left: 0,
          bottom: 0,
          child: GestureDetector(
            key: const ValueKey('go'),
            onTap: () => springRight(box),
            child: const SizedBox(width: 80, height: 40),
          ),
        ),
      ],
    ),
  );
}

class _SemanticsScene extends StatefulWidget {
  final VoidCallback onTap;
  final void Function(double dy) onDrag;
  const _SemanticsScene({required this.onTap, required this.onDrag});

  @override
  State<_SemanticsScene> createState() => _SemanticsSceneState();
}

class _SemanticsSceneState extends State<_SemanticsScene> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  final node = GerakNode(name: 'card');
  late final el = engine.element(node, const {'x': 0});

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned(
          left: 40,
          top: 40,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              widget.onTap();
              el.run(springTo, const SpringToParams(to: {'x': 80}));
            },
            onVerticalDragUpdate: (d) => widget.onDrag(d.delta.dy),
            child: Moved(
              node: node,
              child: Semantics(
                label: 'Where it goes',
                excludeSemantics: true,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('WHERE IT GOES'),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
