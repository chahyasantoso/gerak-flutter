// Times rebuilding many RollingCounts in a widget test:
// `flutter test tool/bench/rolling_bench_test.dart`. Debug mode on the host, so the numbers
// compare versions with each other, not with a phone.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

final _clock = ManualClock(0);

class _Counts extends StatefulWidget {
  final ValueNotifier<int> tick;
  final bool change;
  const _Counts({super.key, required this.tick, required this.change});

  @override
  State<_Counts> createState() => _CountsState();
}

class _CountsState extends State<_Counts> {
  late final engine = createEngine<GerakNode>(
    clock: _clock,
    writer: WidgetWriter(),
  );

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: ValueListenableBuilder<int>(
      valueListenable: widget.tick,
      builder: (context, tick, _) => Wrap(
        children: [
          for (var i = 0; i < 200; i++)
            RollingCount(
              // Every count rebuilds each frame; with change, one in ten changes its last digit.
              '${1000 + i * 3 + (widget.change && i % 10 == 0 ? tick : 0)}',
              engine: engine,
              style: const TextStyle(fontSize: 14),
            ),
        ],
      ),
    ),
  );
}

Future<double> _time(WidgetTester tester, {required bool change}) async {
  final tick = ValueNotifier(0);
  await tester.pumpWidget(
    _Counts(key: UniqueKey(), tick: tick, change: change),
  );
  Future<void> frame() async {
    tick.value += 1;
    _clock.step(16);
    await tester.pump(const Duration(milliseconds: 16));
  }

  for (var i = 0; i < 20; i++) {
    await frame();
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < 120; i++) {
    await frame();
  }
  return watch.elapsedMicroseconds / 120;
}

void main() {
  testWidgets('RollingCount rebuild cost', (tester) async {
    final same = await _time(tester, change: false);
    final some = await _time(tester, change: true);
    // ignore: avoid_print
    print(
      'µs per frame, 200 RollingCounts rebuilt: none changed ${same.round()}, '
      'one in ten changed ${some.round()}',
    );
  });
}
