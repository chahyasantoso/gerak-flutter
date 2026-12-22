import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

/// A 2000-long scrollable page in an 800 x 600 view for testing scroll mechanics.
class _TestScrollPage extends StatelessWidget {
  final ScrollController controller;
  final Axis axis;
  final bool reverse;
  final ScrollPhysics? physics;
  final List<ScrollValue> refresh;
  final GlobalKey? passKey;
  final GlobalKey? pinKey;

  const _TestScrollPage({
    required this.controller,
    this.axis = Axis.vertical,
    this.reverse = false,
    this.physics,
    this.refresh = const [],
    this.passKey,
    this.pinKey,
  });

  Widget _section(GlobalKey? key, double start, double lane, double length) {
    final vertical = axis == Axis.vertical;
    // In a reversed scroll view, leading content sits at the bottom (vertical) or right
    // (horizontal), so we position sections relative to that leading edge.
    if (vertical) {
      return Positioned(
        top: reverse ? null : start,
        bottom: reverse ? start : null,
        left: lane,
        width: 100,
        height: length,
        child: SizedBox(key: key),
      );
    }
    return Positioned(
      left: reverse ? null : start,
      right: reverse ? start : null,
      top: lane,
      width: length,
      height: 100,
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
          reverse: reverse,
          physics: physics,
          child: SizedBox(
            width: vertical ? 800 : 2000,
            height: vertical ? 2000 : 600,
            child: Stack(
              children: [
                _section(passKey, 500, 0, 500),
                _section(pinKey, 500, 120, 1000),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  group('scroll B4', () {
    late ManualClock clock;
    late Engine<Object?> engine;
    late ScrollController controller;

    setUp(() {
      clock = ManualClock();
      engine = createEngine<Object?>(
        clock: clock,
        writer: CollectingWriter<Object?>(clock),
      );
      controller = ScrollController();
    });

    tearDown(() {
      controller.dispose();
      if (!engine.disposed) engine.dispose();
    });

    Future<void> scrollTo(WidgetTester tester, double offset) async {
      controller.jumpTo(offset);
      await tester.pump();
      clock.step(16);
    }

    group('overscroll', () {
      testWidgets(
        'tracks leading and trailing overscroll on BouncingScrollPhysics',
        (tester) async {
          final scroll = scrollValue(engine, controller);
          addTearDown(scroll.stop);

          await tester.pumpWidget(
            _TestScrollPage(
              controller: controller,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              refresh: [scroll],
            ),
          );
          await tester.pump();
          expect(scroll.overscroll.current, 0);

          // Drag down past top (leading edge -> negative overscroll).
          final gesture = await tester.startGesture(const Offset(400, 300));
          await gesture.moveBy(const Offset(0, 120));
          await tester.pump();
          expect(scroll.overscroll.current, lessThan(0));

          await gesture.up();
          await tester.pumpAndSettle();
          expect(scroll.overscroll.current, closeTo(0, 1e-3));

          // Jump to bottom and drag up past trailing edge -> positive overscroll.
          controller.jumpTo(controller.position.maxScrollExtent);
          await tester.pump();
          expect(scroll.overscroll.current, 0);

          final bottomGesture = await tester.startGesture(
            const Offset(400, 300),
          );
          await bottomGesture.moveBy(const Offset(0, -120));
          await tester.pump();
          expect(scroll.overscroll.current, greaterThan(0));

          await bottomGesture.up();
          await tester.pumpAndSettle();
          expect(scroll.overscroll.current, closeTo(0, 1e-3));
        },
      );

      testWidgets(
        'captures ClampingScrollPhysics OverscrollNotification and springs back on release',
        (tester) async {
          final scroll = scrollValue(engine, controller);
          addTearDown(scroll.stop);

          await tester.pumpWidget(
            _TestScrollPage(
              controller: controller,
              physics: const ClampingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              refresh: [scroll],
            ),
          );
          await tester.pump();
          expect(scroll.overscroll.current, 0);

          // Drag down past top on clamping physics -> OverscrollNotification (< 0).
          final gesture = await tester.startGesture(const Offset(400, 300));
          await gesture.moveBy(const Offset(0, 100));
          await tester.pump();
          final pulled = scroll.overscroll.current;
          expect(pulled, lessThan(0));

          // Release triggers ScrollEndNotification -> flingTo([0]) spring back.
          await gesture.up();
          await tester.pump();

          // Advance manual clock so the overscroll spring settles back to 0.
          for (var i = 0; i < 60; i++) {
            clock.step(16);
          }
          expect(scroll.overscroll.current, closeTo(0, 1e-2));

          // Scroll to bottom and pull past trailing edge -> positive overscroll.
          controller.jumpTo(controller.position.maxScrollExtent);
          await tester.pump();
          final bottomGesture = await tester.startGesture(
            const Offset(400, 300),
          );
          await bottomGesture.moveBy(const Offset(0, -100));
          await tester.pump();
          expect(scroll.overscroll.current, greaterThan(0));

          await bottomGesture.up();
          await tester.pump();
          for (var i = 0; i < 60; i++) {
            clock.step(16);
          }
          expect(scroll.overscroll.current, closeTo(0, 1e-2));
        },
      );
    });

    group('scrollSpeed', () {
      testWidgets(
        'reports positive px/s forward, negative px/s backward, works with watch, and settles to 0',
        (tester) async {
          final scroll = scrollValue(engine, controller);
          final speed = scrollSpeed(scroll);
          addTearDown(scroll.stop);

          final watched = <double>[];
          final stopWatch = engine.watch(speed, watched.add);
          addTearDown(stopWatch);

          await tester.pumpWidget(
            _TestScrollPage(
              controller: controller,
              physics: const ClampingScrollPhysics(),
              refresh: [scroll],
            ),
          );
          await tester.pump();
          clock.step(16);

          // Drag forward steadily (scrolling down -> increasing pixels, positive px/s).
          final forward = await tester.startGesture(const Offset(400, 300));
          for (var i = 0; i < 4; i++) {
            await forward.moveBy(const Offset(0, -80));
            await tester.pump();
            clock.step(16);
          }
          expect(speed.current, greaterThan(500));
          expect(watched.any((v) => v > 500), isTrue);
          await forward.up();
          await tester.pumpAndSettle();

          // Advance clock past the 100ms velocity window and let speed settle to 0.
          for (var i = 0; i < 60; i++) {
            clock.step(16);
          }
          expect(speed.current, closeTo(0, 1e-2));

          // Drag backward steadily (scrolling up -> decreasing pixels, negative px/s).
          final backward = await tester.startGesture(const Offset(400, 300));
          for (var i = 0; i < 4; i++) {
            await backward.moveBy(const Offset(0, 60));
            await tester.pump();
            clock.step(16);
          }
          expect(speed.current, lessThan(-500));
          expect(watched.any((v) => v < -500), isTrue);

          // Release to fire ScrollEndNotification, then let spring settle to 0.
          await backward.up();
          await tester.pumpAndSettle();

          for (var i = 0; i < 60; i++) {
            clock.step(16);
          }
          expect(speed.current, closeTo(0, 1e-2));
        },
      );
    });

    group('reverse: true', () {
      testWidgets(
        'tracks whole range and section pass/pin on vertical AxisDirection.up',
        (tester) async {
          final passKey = GlobalKey();
          final pinKey = GlobalKey();
          await tester.pumpWidget(
            _TestScrollPage(
              controller: controller,
              axis: Axis.vertical,
              reverse: true,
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
          addTearDown(() {
            whole.stop();
            pass.stop();
            pin.stop();
          });

          expect(controller.position.axisDirection, AxisDirection.up);
          expect(whole.value.current, 0);
          expect(pass.value.current, closeTo(100 / 1100, 1e-9));
          expect(pin.value.current, 0);

          await scrollTo(tester, 700);
          expect(whole.value.current, closeTo(0.5, 1e-9));
          expect(pass.value.current, closeTo(800 / 1100, 1e-9));
          expect(pin.value.current, closeTo(0.5, 1e-9));

          await scrollTo(tester, 1000);
          expect(pass.value.current, closeTo(1, 1e-9));
          expect(pin.value.current, closeTo(1, 1e-9));

          await scrollTo(tester, 1400);
          expect(whole.value.current, closeTo(1, 1e-9));
        },
      );

      testWidgets(
        'tracks whole range and section pass/pin on horizontal AxisDirection.left',
        (tester) async {
          final passKey = GlobalKey();
          final pinKey = GlobalKey();
          await tester.pumpWidget(
            _TestScrollPage(
              controller: controller,
              axis: Axis.horizontal,
              reverse: true,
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
          addTearDown(() {
            whole.stop();
            pass.stop();
            pin.stop();
          });

          expect(controller.position.axisDirection, AxisDirection.left);
          // View is 800 wide, content 2000 wide -> range 1200.
          await scrollTo(tester, 600);
          expect(whole.value.current, closeTo(0.5, 1e-9));
          expect(pass.value.current, closeTo((800 - (500 - 600)) / 1300, 1e-9));
          expect(pin.value.current, closeTo(100 / 200, 1e-9));

          await scrollTo(tester, 1200);
          expect(whole.value.current, closeTo(1, 1e-9));
        },
      );
    });

    group('nestedScrollValue', () {
      testWidgets(
        'progresses smoothly 0 -> 1 across outer header collapse and inner body scroll',
        (tester) async {
          final outer = ScrollController();
          addTearDown(outer.dispose);

          final nested = nestedScrollValue(engine, outer: outer);
          final speed = scrollSpeed(nested);
          addTearDown(nested.stop);

          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: ScrollValueRefresh(
                scroll: [nested],
                child: NestedScrollView(
                  controller: outer,
                  headerSliverBuilder: (context, innerBoxIsScrolled) => const [
                    SliverToBoxAdapter(child: SizedBox(height: 200)),
                  ],
                  body: ListView.builder(
                    itemCount: 30,
                    itemExtent: 60,
                    itemBuilder: (_, i) =>
                        SizedBox(height: 60, child: Text('$i')),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(nested.value.current, closeTo(0, 1e-6));

          // Drag upward smoothly across outer header collapse into the inner ListView body.
          final gesture = await tester.startGesture(const Offset(400, 400));
          await gesture.moveBy(const Offset(0, -100));
          await tester.pump();
          clock.step(16);
          final afterPartialHeader = nested.value.current;
          expect(afterPartialHeader, greaterThan(0));
          expect(afterPartialHeader, lessThan(0.5));

          await gesture.moveBy(const Offset(0, -200));
          await tester.pump();
          clock.step(16);
          await gesture.moveBy(const Offset(0, -200));
          await tester.pump();
          clock.step(16);
          final afterInnerStart = nested.value.current;
          expect(afterInnerStart, greaterThan(afterPartialHeader));
          expect(afterInnerStart, lessThan(1));
          expect(speed.current, greaterThan(0));

          await gesture.up();
          await tester.pumpAndSettle();

          // Drag all the way to the bottom of the inner ListView.
          for (var i = 0; i < 5; i++) {
            await tester.drag(
              find.byType(NestedScrollView),
              const Offset(0, -500),
            );
            await tester.pumpAndSettle();
          }
          expect(nested.value.current, closeTo(1, 1e-3));
        },
      );
    });

    group('CollapsingHeader', () {
      Widget buildHeaderApp({
        required ScrollController scrollController,
        Engine<Object?>? explicitEngine,
        GerakStage? stage,
        bool snap = true,
        bool disableAnimations = false,
        ScrollPhysics? physics,
        required void Function(double progress, double overscroll) onBuild,
      }) {
        Widget tree = Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: disableAnimations),
            child: CollapsingHeader(
              engine: explicitEngine,
              controller: scrollController,
              expandedHeight: 200,
              collapsedHeight: 60,
              snap: snap,
              builder: (context, progress, overscroll) {
                onBuild(progress, overscroll);
                return ColoredBox(
                  color: const Color(0xFF222222),
                  child: Center(child: Text('${(progress * 100).round()}%')),
                );
              },
              physics: physics ?? const ClampingScrollPhysics(),
              slivers: [
                SliverFixedExtentList.builder(
                  itemCount: 40,
                  itemExtent: 50,
                  itemBuilder: (_, i) =>
                      SizedBox(height: 50, child: Text('Item $i')),
                ),
              ],
            ),
          ),
        );
        if (stage != null) {
          tree = GerakStageScope(stage: stage, child: tree);
        }
        return tree;
      }

      testWidgets(
        'tracks progress 0 -> 1 as scroll collapses header and resolves engine from GerakStageScope',
        (tester) async {
          final stage = GerakStage(clock: clock);
          addTearDown(stage.dispose);

          var lastProgress = -1.0;
          var lastOverscroll = 0.0;

          await tester.pumpWidget(
            buildHeaderApp(
              scrollController: controller,
              stage: stage,
              snap: false,
              onBuild: (p, o) {
                lastProgress = p;
                lastOverscroll = o;
              },
            ),
          );
          await tester.pump();
          expect(lastProgress, closeTo(0, 1e-9));
          expect(lastOverscroll, 0);

          // Collapse range is 200 - 60 = 140.
          controller.jumpTo(70);
          await tester.pump();
          expect(lastProgress, closeTo(0.5, 1e-9));

          controller.jumpTo(140);
          await tester.pump();
          expect(lastProgress, closeTo(1, 1e-9));

          // Further scrolling keeps progress clamped at 1.
          controller.jumpTo(500);
          await tester.pump();
          expect(lastProgress, closeTo(1, 1e-9));
        },
      );

      testWidgets('moves the content as far as the finger while it collapses', (
        tester,
      ) async {
        await tester.pumpWidget(
          buildHeaderApp(
            scrollController: controller,
            explicitEngine: engine,
            snap: false,
            onBuild: (_, _) {},
          ),
        );
        await tester.pump();
        double itemTop() => tester.getTopLeft(find.text('Item 5')).dy;
        final start = itemTop();
        expect(tester.getTopLeft(find.text('Item 0')).dy, 200);

        for (final offset in [35.0, 70.0, 140.0, 200.0]) {
          controller.jumpTo(offset);
          await tester.pump();
          expect(start - itemTop(), closeTo(offset, 1e-6));
        }
      });

      testWidgets('propagates overscroll stretch to builder on pull-down', (
        tester,
      ) async {
        var minOverscroll = 0.0;

        await tester.pumpWidget(
          buildHeaderApp(
            scrollController: controller,
            explicitEngine: engine,
            snap: false,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            onBuild: (_, o) {
              if (o < minOverscroll) minOverscroll = o;
            },
          ),
        );
        await tester.pump();

        final gesture = await tester.startGesture(const Offset(400, 400));
        await gesture.moveBy(const Offset(0, 120));
        await tester.pump();
        expect(minOverscroll, lessThan(0));

        await gesture.up();
        await tester.pumpAndSettle();
      });

      testWidgets('snaps open or shut on release when snap is true', (
        tester,
      ) async {
        await tester.pumpWidget(
          buildHeaderApp(
            scrollController: controller,
            explicitEngine: engine,
            snap: true,
            onBuild: (_, _) {},
          ),
        );
        await tester.pump();

        // Drag slightly (40px < 70px midpoint) and release -> snaps back open to 0.
        final openGesture = await tester.startGesture(const Offset(400, 400));
        await openGesture.moveBy(const Offset(0, -40));
        await tester.pump();
        await openGesture.up();
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(0, 1e-2));

        // Drag past midpoint (100px > 70px) and release -> snaps shut to 140.
        final shutGesture = await tester.startGesture(const Offset(400, 400));
        await shutGesture.moveBy(const Offset(0, -100));
        await tester.pump();
        await shutGesture.up();
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(140, 1e-2));
      });

      testWidgets('does not snap on release when snap is false', (
        tester,
      ) async {
        await tester.pumpWidget(
          buildHeaderApp(
            scrollController: controller,
            explicitEngine: engine,
            snap: false,
            onBuild: (_, _) {},
          ),
        );
        await tester.pump();

        final gesture = await tester.startGesture(const Offset(400, 400));
        await gesture.moveBy(const Offset(0, -60));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(60, 1e-1));
      });

      testWidgets(
        'jumps immediately on snap when MotionPolicy.reduced is active',
        (tester) async {
          engine.policy = MotionPolicy.reduced;

          await tester.pumpWidget(
            buildHeaderApp(
              scrollController: controller,
              explicitEngine: engine,
              snap: true,
              onBuild: (_, _) {},
            ),
          );
          await tester.pump();

          final gesture = await tester.startGesture(const Offset(400, 400));
          await gesture.moveBy(const Offset(0, -100));
          await tester.pump();
          await gesture.up();
          // Single pump (no pumpAndSettle needed) because reduced motion jumps immediately.
          await tester.pump();
          expect(controller.offset, closeTo(140, 1e-2));
        },
      );

      testWidgets(
        'rebinds cleanly when both controller and engine change together',
        (tester) async {
          final nextClock = ManualClock();
          final nextEngine = createEngine<Object?>(
            clock: nextClock,
            writer: CollectingWriter<Object?>(nextClock),
          );
          final nextController = ScrollController();
          addTearDown(() {
            nextController.dispose();
            if (!nextEngine.disposed) nextEngine.dispose();
          });

          var progress = -1.0;
          var overscroll = 0.0;
          void onBuild(double p, double o) {
            progress = p;
            overscroll = o;
          }

          await tester.pumpWidget(
            buildHeaderApp(
              scrollController: controller,
              explicitEngine: engine,
              onBuild: onBuild,
            ),
          );
          await tester.pump();
          controller.jumpTo(70);
          await tester.pump();
          expect(progress, closeTo(0.5, 1e-6));

          // Swap both controller and engine in one rebuild; set nextEngine to reduced motion
          // and verify the new controller drives progress & overscroll on nextEngine while the
          // old controller is detached.
          nextEngine.policy = MotionPolicy.reduced;
          final callsOnNext = <Call<Object?>>[];
          nextEngine.onCall(callsOnNext.add);

          await tester.pumpWidget(
            buildHeaderApp(
              scrollController: nextController,
              explicitEngine: nextEngine,
              onBuild: onBuild,
            ),
          );
          await tester.pump();
          expect(callsOnNext, isNotEmpty);
          expect(controller.hasClients, isFalse);

          final callsBefore = callsOnNext.length;
          nextController.jumpTo(105);
          await tester.pump();
          // Because nextEngine uses MotionPolicy.reduced (whereas the old engine was full),
          // jumpTo(105) triggers an immediate reduced-motion snap to 140 (progress 1.0).
          expect(callsOnNext.length, greaterThan(callsBefore));
          expect(nextController.offset, closeTo(140, 1e-2));
          expect(progress, closeTo(1.0, 1e-6));
          expect(overscroll, isA<double>());
        },
      );

      testWidgets('disposes cleanly without leaving listeners attached', (
        tester,
      ) async {
        await tester.pumpWidget(
          buildHeaderApp(
            scrollController: controller,
            explicitEngine: engine,
            onBuild: (_, _) {},
          ),
        );
        await tester.pump();

        // Unmount CollapsingHeader while controller stays alive.
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    });
  });
}
