// Times frames of Moved widgets in a widget test: `flutter test tool/bench/moved_bench_test.dart`.
// Debug mode on the host, so the numbers compare versions with each other, not with a phone.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

/// Times [frames] frames of [app] after a warm-up: µs, and children painted, per frame.
Future<(double, double)> _time(
  WidgetTester tester,
  Widget app, {
  int frames = 240,
}) async {
  await tester.pumpWidget(app);
  for (var i = 0; i < 30; i++) {
    _clock.step(16);
    await tester.pump(const Duration(milliseconds: 16));
  }
  _Busy.paints = 0;
  final watch = Stopwatch()..start();
  for (var i = 0; i < frames; i++) {
    _clock.step(16);
    await tester.pump(const Duration(milliseconds: 16));
  }
  return (watch.elapsedMicroseconds / frames, _Busy.paints / frames);
}

/// Every engine's clock: stepped once a frame, so each frame moves the nodes by the same amount.
final _clock = ManualClock(0);

class _Many extends StatefulWidget {
  final int count;
  final int moving;
  final bool boundary;
  const _Many({
    required this.count,
    required this.moving,
    this.boundary = false,
  });

  @override
  State<_Many> createState() => _ManyState();
}

class _ManyState extends State<_Many> {
  late final engine = createEngine<GerakNode>(
    clock: _clock,
    writer: WidgetWriter(),
  );
  late final nodes = [
    for (var i = 0; i < widget.count; i++) GerakNode(name: 'n$i'),
  ];

  @override
  void initState() {
    super.initState();
    for (final (i, node) in nodes.indexed) {
      final element = engine.element(node, const {'x': 0, 'opacity': 1});
      if (i < widget.moving) {
        element.run(
          oscillate,
          const OscillateParams(by: {'x': 8, 'opacity': -0.3}, ms: 900),
        );
      }
    }
  }

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Wrap(
      children: [
        for (final node in nodes)
          Moved(
            node: node,
            repaintBoundary: widget.boundary,
            child: SizedBox(
              width: 40,
              height: 20,
              child: CustomPaint(painter: _Busy()),
            ),
          ),
      ],
    ),
  );
}

/// A child that costs something to paint: 40 small rects.
class _Busy extends CustomPainter {
  static int paints = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paints++;
    final paint = Paint()..color = const Color(0xFF3366CC);
    for (var i = 0; i < 40; i++) {
      canvas.drawRect(Rect.fromLTWH(i % 10 * 4.0, i ~/ 10 * 5.0, 3, 4), paint);
    }
  }

  @override
  bool shouldRepaint(_Busy oldDelegate) => false;
}

void main() {
  testWidgets('Moved frame cost', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    final all = await _time(tester, const _Many(count: 300, moving: 300));
    final one = await _time(tester, const _Many(count: 300, moving: 1));
    final oneBoundary = await _time(
      tester,
      const _Many(count: 300, moving: 1, boundary: true),
    );
    final allBoundary = await _time(
      tester,
      const _Many(count: 300, moving: 300, boundary: true),
    );
    // ignore: avoid_print
    print(
      'µs and child paints per frame, 300 Moved: all moving $all, one moving $one, '
      'one moving with repaintBoundary $oneBoundary, all moving with repaintBoundary $allBoundary',
    );
  });
}
