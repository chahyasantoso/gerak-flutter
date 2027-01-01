// What a painter shows has no place on screen to measure, so the scene check follows its numbers.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

/// Goes to 1 in 400 ms, but leaps in the middle.
final _leaping = Move<String>((t, _, key, _) {
  if (t >= 400) return null;
  return {key: t < 200 ? t / 2000 : 0.5 + t / 800};
}, name: 'leaping');

/// Halfway all the time, but for one frame.
final _blinking = Move<String>((t, _, key, _) {
  if (t >= 400) return null;
  return {key: (t - 200).abs() < 8 ? 1 : 0.5 + t / 8000};
}, name: 'blinking');

enum _Shows { painted, builder, posed, ownPainter }

/// A bar that is painted as full as its node says; a tap runs [onTap] on it.
class _Bar extends StatefulWidget {
  final void Function(Engine<GerakNode> engine, GerakElement<GerakNode> bar)
  onTap;
  final _Shows shows;
  final Pose rest;
  const _Bar({
    required this.onTap,
    this.shows = _Shows.painted,
    this.rest = const {'fill': 0},
  });

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: WidgetWriter(),
  );
  late final node = GerakNode(name: 'bar', rest: widget.rest);
  late final bar = engine.element(node, widget.rest);

  @override
  void initState() {
    super.initState();
    bar;
  }

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  static void _draw(Canvas canvas, Size size, Pose numbers) => canvas.drawRect(
    Offset.zero & Size(size.width * (numbers['fill'] ?? 0), size.height),
    Paint()..color = const Color(0xFF804000),
  );

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: GestureDetector(
      key: const ValueKey('go'),
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onTap(engine, bar),
      child: Center(
        child: SizedBox(
          width: 200,
          height: 20,
          child: switch (widget.shows) {
            _Shows.painted => Painted(node: node, paint: _draw),
            _Shows.builder => Moved(
              node: node,
              builder: (context, pose, _) => FractionallySizedBox(
                widthFactor: (pose['fill'] ?? 0).clamp(0, 1),
                child: const ColoredBox(color: Color(0xFF804000)),
              ),
            ),
            _Shows.posed => Posed(
              node: node,
              pick: (pose) => pose['fill'] ?? 0,
              builder: (context, fill, _) => FractionallySizedBox(
                widthFactor: fill.clamp(0, 1),
                child: const ColoredBox(color: Color(0xFF804000)),
              ),
            ),
            _Shows.ownPainter => CustomPaint(painter: _OwnPainter(node)),
          },
        ),
      ),
    ),
  );
}

final class _OwnPainter extends CustomPainter {
  final GerakNode node;
  _OwnPainter(this.node) : super(repaint: node);

  @override
  void paint(Canvas canvas, Size size) =>
      _BarState._draw(canvas, size, node.pose);

  @override
  bool shouldRepaint(_OwnPainter old) => old.node != node;
}

final _tapAndWait = SceneScript.parse('''
{"steps": [{"wait": 100}, {"tap": {"key": "go"}}, {"wait": 800}]}
''');

void main() {
  for (final shows in _Shows.values) {
    testWidgets('finds a leap of a number shown by ${shows.name}', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => _Bar(shows: shows, onTap: (_, bar) => bar.run(_leaping, 'fill')),
        _tapAndWait,
      );
      expect(report.errors, isEmpty);
      expect(report.clean, isFalse);
      expect(
        report.jumps.single,
        startsWith('bar number fill jumps 1 time, the largest 0.66, the first'),
      );
    });
  }

  testWidgets('finds a number that is another one for a single frame', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => _Bar(
        rest: const {'fill': 0.5},
        onTap: (_, bar) => bar.run(_blinking, 'fill'),
      ),
      _tapAndWait,
    );
    expect(
      report.jumps.single,
      startsWith('bar number fill is another one for a single frame 1 time'),
    );
  });

  final fine =
      <
        String,
        void Function(Engine<GerakNode> engine, GerakElement<GerakNode> bar)
      >{
        'a move that goes its way': (_, bar) => bar.springTo({'fill': 1}),
        'a number set on purpose': (_, bar) => bar.set({'fill': 1}),
        'a jump on purpose later': (engine, bar) =>
            bar.jumpTo({'fill': 1}, at: engine.time().current + 200),
        'a number that comes in on the way': (_, bar) => bar.set({'glow': 40}),
        'a leap while it is faded out': (_, bar) => bar
          ..set({'opacity': 0})
          ..run(_leaping, 'fill'),
      };
  for (final MapEntry(key: name, value: onTap) in fine.entries) {
    testWidgets('$name is no jump', (tester) async {
      final report = await checkScene(
        tester,
        () => _Bar(onTap: onTap),
        _tapAndWait,
      );
      expect(report.clean, isTrue, reason: '$report');
    });
  }

  for (final allow in ['bar', 'bar.fill']) {
    testWidgets('allowNumberJumps lets $allow pass', (tester) async {
      final report = await checkScene(
        tester,
        () => _Bar(onTap: (_, bar) => bar.run(_leaping, 'fill')),
        _tapAndWait,
        allowNumberJumps: {allow},
      );
      expect(report.clean, isTrue, reason: '$report');
    });
  }

  testWidgets('allowNumberJumps of one number keeps the others', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => _Bar(
        rest: const {'fill': 0, 'glow': 0},
        onTap: (_, bar) => bar
          ..run(_leaping, 'fill')
          ..run(_leaping, 'glow', lane: 'glow'),
      ),
      _tapAndWait,
      allowNumberJumps: {'bar.glow'},
    );
    expect(report.jumps.single, startsWith('bar number fill jumps'));
  });

  testWidgets('a box that is measured on screen is not told twice', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => const _LeapingBox(),
      _tapAndWait,
    );
    expect(report.jumps.single, startsWith('box drawn size jumps 1 time'));
  });
}

/// A [MorphBox] whose width leaps on a tap.
class _LeapingBox extends StatefulWidget {
  const _LeapingBox();

  @override
  State<_LeapingBox> createState() => _LeapingBoxState();
}

class _LeapingBoxState extends State<_LeapingBox> {
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: WidgetWriter(),
  );
  final node = GerakNode(name: 'box', rest: const {'width': 100, 'height': 50});
  late final box = engine.element(node, node.rest);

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
    child: GestureDetector(
      key: const ValueKey('go'),
      behavior: HitTestBehavior.opaque,
      onTap: () => box.run(
        Move<void>(
          (t, _, _, _) => t >= 400
              ? null
              : {
                  'width': t < 200 ? 100 + t / 100 : 200 + t / 100,
                  'height': 50,
                },
        ),
        null,
      ),
      child: Center(
        child: MorphBox(
          node: node,
          color: const Color(0xFF335577),
          child: const SizedBox(),
        ),
      ),
    ),
  );
}
