import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

/// A 2000-long page in an 800 x 600 view, with three sections starting at 500: one 500 long, one
/// 1000 long and one 200 long. Scroll range 1400.
class Page extends StatelessWidget {
  final ScrollController controller;
  final Axis axis;
  final List<ScrollValue> refresh;
  final GlobalKey? passKey, pinKey, shortKey;

  const Page({
    super.key,
    required this.controller,
    this.axis = Axis.vertical,
    this.refresh = const [],
    this.passKey,
    this.pinKey,
    this.shortKey,
  });

  Widget _section(GlobalKey? key, double start, double lane, double length) {
    final vertical = axis == Axis.vertical;
    return Positioned(
      top: vertical ? start : lane,
      left: vertical ? lane : start,
      width: vertical ? 100 : length,
      height: vertical ? length : 100,
      child: SizedBox(key: key),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vertical = axis == Axis.vertical;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ScrollValueRefresh(
        scroll: refresh,
        child: SingleChildScrollView(
          controller: controller,
          scrollDirection: axis,
          child: SizedBox(
            width: vertical ? 800 : 2000,
            height: vertical ? 2000 : 600,
            child: Stack(
              children: [
                _section(passKey, 500, 0, 500),
                _section(pinKey, 500, 120, 1000),
                _section(shortKey, 500, 240, 200),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  late ManualClock clock;
  late Engine<Object> engine;
  late ScrollController controller;

  setUp(() {
    clock = ManualClock();
    engine = createEngine(
      clock: clock,
      writer: CollectingWriter<Object>(clock),
    );
    controller = ScrollController();
  });
  tearDown(() => controller.dispose());

  Future<void> scrollTo(WidgetTester tester, double offset) async {
    controller.jumpTo(offset);
    await tester.pump();
    clock.step(16);
  }

  group('scrollShare', () {
    test('is the share of the scroll range, and 0 with no range', () {
      expect(
        scrollShare(pixels: 350, minExtent: 0, maxExtent: 1400, viewSize: 600),
        0.25,
      );
      expect(
        scrollShare(pixels: 9000, minExtent: 0, maxExtent: 1400, viewSize: 600),
        1,
      );
      expect(
        scrollShare(pixels: 0, minExtent: 0, maxExtent: 0, viewSize: 600),
        0,
      );
    });

    test(
      'maps a section pass and pin, and steps a short pin section without NaN',
      () {
        double share(double start, double size, ScrollSpan span) => scrollShare(
          pixels: 0,
          minExtent: 0,
          maxExtent: 1400,
          viewSize: 600,
          sectionStart: start,
          sectionSize: size,
          span: span,
        );
        expect(share(600, 500, ScrollSpan.pass), 0);
        expect(share(-500, 500, ScrollSpan.pass), 1);
        expect(share(0, 1000, ScrollSpan.pin), 0);
        expect(share(-200, 1000, ScrollSpan.pin), 0.5);
        expect(share(-400, 1000, ScrollSpan.pin), 1);
        expect(share(1, 200, ScrollSpan.pin), 0);
        expect(share(0, 200, ScrollSpan.pin), 1);
        expect(share(0, 600, ScrollSpan.pin), 1);
      },
    );
  });

  testWidgets('tracks the whole scroll range, read at creation', (
    tester,
  ) async {
    await tester.pumpWidget(Page(controller: controller));
    controller.jumpTo(350);
    await tester.pump();
    final scroll = scrollValue(engine, controller);
    expect(scroll.value.current, 0.25);
    await scrollTo(tester, 1400);
    expect(scroll.value.current, 1);
    await scrollTo(tester, 0);
    expect(scroll.value.current, 0);
    scroll.stop();
  });

  testWidgets(
    'reads 0 before the scroll view exists, then its share once it lays out',
    (tester) async {
      final scroll = scrollValue(engine, controller);
      expect(scroll.value.current, 0);
      controller = ScrollController(initialScrollOffset: 700);
      final late = scrollValue(engine, controller);
      await tester.pumpWidget(Page(controller: controller, refresh: [late]));
      await tester.pump();
      expect(late.value.current, 0.5);
      scroll.stop();
      late.stop();
    },
  );

  testWidgets('maps section pass and pin spans at known scroll positions', (
    tester,
  ) async {
    final passKey = GlobalKey();
    final pinKey = GlobalKey();
    final shortKey = GlobalKey();
    await tester.pumpWidget(
      Page(
        controller: controller,
        passKey: passKey,
        pinKey: pinKey,
        shortKey: shortKey,
      ),
    );
    final pass = scrollValue(engine, controller, section: passKey);
    final pin = scrollValue(
      engine,
      controller,
      section: pinKey,
      span: ScrollSpan.pin,
    );
    final short = scrollValue(
      engine,
      controller,
      section: shortKey,
      span: ScrollSpan.pin,
    );

    expect(pass.value.current, closeTo(100 / 1100, 1e-9));
    expect(pin.value.current, 0);
    expect(short.value.current, 0);

    await scrollTo(tester, 700);
    expect(pass.value.current, closeTo(800 / 1100, 1e-9));
    expect(pin.value.current, closeTo(0.5, 1e-9));
    expect(short.value.current, 1);

    await scrollTo(tester, 1000);
    expect(pass.value.current, 1);
    expect(pin.value.current, closeTo(1, 1e-9));

    await scrollTo(tester, 499);
    expect(pin.value.current, 0);
    expect(short.value.current, 0);
    for (final s in [pass, pin, short]) {
      s.stop();
    }
  });

  testWidgets('reads again when the view changes size', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scroll = scrollValue(engine, controller);
    await tester.pumpWidget(Page(controller: controller, refresh: [scroll]));
    controller.jumpTo(700);
    await tester.pump();
    expect(scroll.value.current, 0.5);

    tester.view.physicalSize = const Size(800, 1000);
    await tester.pump();
    await tester.pump();
    expect(scroll.value.current, closeTo(700 / 1000, 1e-9));
    scroll.stop();
  });

  testWidgets(
    'fires cross once per direction, never at creation, and stops on stop()',
    (tester) async {
      await tester.pumpWidget(Page(controller: controller));
      controller.jumpTo(1400);
      await tester.pump();
      final scroll = scrollValue(engine, controller);
      final log = <Direction>[];
      scroll.cross(0.5, log.add);
      clock.step(16);
      expect(log, isEmpty);

      await scrollTo(tester, 0);
      await scrollTo(tester, 100);
      await scrollTo(tester, 800);
      await scrollTo(tester, 900);
      expect(log, [Direction.back, Direction.forward]);

      final off = scroll.cross(0.25, log.add);
      off();
      scroll.stop();
      await scrollTo(tester, 0);
      expect(log, [Direction.back, Direction.forward]);
      expect(scroll.value.current, closeTo(900 / 1400, 1e-9));
      expect(scroll.cross(0.1, log.add), isA<void Function()>());
    },
  );

  testWidgets('a fast jump past several crossings fires them in pass order', (
    tester,
  ) async {
    await tester.pumpWidget(Page(controller: controller));
    final scroll = scrollValue(engine, controller);
    final log = <String>[];
    for (final at in [0.75, 0.25, 0.5]) {
      scroll.cross(at, (d) => log.add('$at ${d.name}'));
    }
    await scrollTo(tester, 1400);
    expect(log, ['0.25 forward', '0.5 forward', '0.75 forward']);
    log.clear();
    await scrollTo(tester, 0);
    expect(log, ['0.75 back', '0.5 back', '0.25 back']);
    scroll.stop();
  });

  testWidgets('reads a sideways scroll view on its own axis', (tester) async {
    final passKey = GlobalKey();
    final pinKey = GlobalKey();
    await tester.pumpWidget(
      Page(
        controller: controller,
        axis: Axis.horizontal,
        passKey: passKey,
        pinKey: pinKey,
      ),
    );
    final whole = scrollValue(engine, controller);
    final pass = scrollValue(engine, controller, section: passKey);
    final pin = scrollValue(
      engine,
      controller,
      section: pinKey,
      span: ScrollSpan.pin,
    );
    // The view is 800 wide, so the range is 1200.
    await scrollTo(tester, 600);
    expect(whole.value.current, 0.5);
    expect(pass.value.current, closeTo((800 - (500 - 600)) / 1300, 1e-9));
    expect(pin.value.current, closeTo(100 / 200, 1e-9));
    for (final s in [whole, pass, pin]) {
      s.stop();
    }
  });

  testWidgets('reducedMotion reads the platform setting', (tester) async {
    late bool reduced;
    Widget probe(bool off) => MediaQuery(
      data: MediaQueryData(disableAnimations: off),
      child: Builder(
        builder: (context) {
          reduced = reducedMotion(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(probe(true));
    expect(reduced, isTrue);
    await tester.pumpWidget(probe(false));
    expect(reduced, isFalse);
  });
}
