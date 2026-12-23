import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

class _RouteProbe extends StatefulWidget {
  final Engine<Object?> engine;
  final void Function(RouteValue rv) onReady;
  final Value? bind;

  const _RouteProbe({required this.engine, required this.onReady, this.bind});

  @override
  State<_RouteProbe> createState() => _RouteProbeState();
}

class _RouteProbeState extends State<_RouteProbe> {
  RouteValue? _rv;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_rv != null) return;
    final route = ModalRoute.of(context);
    if (route == null) return;
    _rv = routeValue(widget.engine, route, value: widget.bind);
    widget.onReady(_rv!);
  }

  @override
  void dispose() {
    _rv?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _HandRoute extends GerakPageRoute<void> with HandSwipe<void> {
  _HandRoute({super.builder, super.transitionDuration, super.onRoute});
}

void main() {
  late ManualClock clock;
  late Engine<Object> engine;

  setUp(() {
    clock = ManualClock();
    engine = createEngine(
      clock: clock,
      writer: CollectingWriter<Object>(clock),
    );
  });

  tearDown(() => engine.dispose());

  group('routeValue', () {
    testWidgets(
      'drives a value of the app\'s own, bound on open and let go on stop',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final share = engine.value(0.5);
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            home: const Scaffold(body: Text('home')),
          ),
        );
        RouteValue? bound;
        navKey.currentState!.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => _RouteProbe(
              engine: engine,
              bind: share,
              onReady: (rv) => bound = rv,
            ),
          ),
        );
        await tester.pump();
        expect(identical(bound!.value, share), isTrue);
        expect(
          share.current,
          lessThan(0.5),
          reason: 'set to the route at once',
        );
        await tester.pumpAndSettle();
        expect(share.current, 1);
        navKey.currentState!.pop();
        await tester.pumpAndSettle();
        expect(share.current, 0, reason: 'followed the close');
      },
    );

    testWidgets(
      'tracks MaterialPageRoute animation, secondaryAnimation, and crossings',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        RouteValue? pageOne;
        final crossings = <Direction>[];

        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            home: const Scaffold(body: Text('home')),
          ),
        );

        final routeOne = MaterialPageRoute<void>(
          builder: (_) => _RouteProbe(
            engine: engine,
            onReady: (rv) {
              pageOne = rv;
              rv.cross(0.5, crossings.add);
            },
          ),
        );
        navKey.currentState!.push<void>(routeOne);
        await tester.pump();
        expect(pageOne, isNotNull);
        expect(pageOne!.value.current, 0);
        expect(pageOne!.secondary.current, 0);

        await tester.pumpAndSettle();
        clock.step(16);
        expect(pageOne!.value.current, 1);
        expect(crossings, [Direction.forward]);

        // Push a second MaterialPageRoute over pageOne: secondaryAnimation goes 0 -> 1.
        navKey.currentState!.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('two')),
          ),
        );
        await tester.pumpAndSettle();
        clock.step(16);
        expect(pageOne!.secondary.current, 1);

        // Pop second route: secondaryAnimation returns to 0.
        navKey.currentState!.pop();
        await tester.pumpAndSettle();
        clock.step(16);
        expect(pageOne!.secondary.current, 0);

        // Pop pageOne: step three quarters into its reverse transition, past the crossing at 0.5
        // and before dispose calls stop(). The theme sets the length (800 ms with Android's fade
        // forwards), so read it from the route rather than assume one.
        navKey.currentState!.pop();
        await tester.pump();
        await tester.pump(routeOne.reverseTransitionDuration * 0.75);
        clock.step(16);
        expect(crossings, [Direction.forward, Direction.back]);

        await tester.pumpAndSettle();
        clock.step(16);
        expect(pageOne!.value.current, 0);
      },
    );

    testWidgets('tracks showModalBottomSheet animation cleanly', (
      tester,
    ) async {
      RouteValue? sheetRv;
      late BuildContext homeContext;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                homeContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      showModalBottomSheet<void>(
        context: homeContext,
        builder: (_) => SizedBox(
          height: 200,
          child: _RouteProbe(engine: engine, onReady: (rv) => sheetRv = rv),
        ),
      );
      await tester.pump();
      expect(sheetRv, isNotNull);
      expect(sheetRv!.value.current, lessThan(1));

      await tester.pumpAndSettle();
      clock.step(16);
      expect(sheetRv!.value.current, 1);

      Navigator.of(homeContext).pop();
      await tester.pumpAndSettle();
      clock.step(16);
      expect(sheetRv!.value.current, 0);
    });
  });

  group('GerakPageRoute', () {
    for (final waits in [true, false]) {
      testWidgets(
        waits
            ? 'stands still while its page is built, then opens evenly'
            : 'sets off at once with waitsForPage false',
        (tester) async {
          final navKey = GlobalKey<NavigatorState>();
          await tester.pumpWidget(
            MaterialApp(navigatorKey: navKey, home: const Text('home')),
          );
          var open = 0.0;
          var shown = 0;
          navKey.currentState!.push<void>(
            GerakPageRoute<void>(
              transitionDuration: const Duration(milliseconds: 200),
              waitsForPage: waits,
              onRoute: (t) => open = t,
              onShown: () => shown++,
              builder: (_) => const Text('page'),
            ),
          );
          await tester.pump();
          // The page took 50 ms to build, so the next frame comes that late.
          await tester.pump(const Duration(milliseconds: 50));
          expect(open, closeTo(waits ? 1 / 24 : 0.25, 0.001));
          await tester.pump(const Duration(milliseconds: 20));
          expect(open, closeTo(waits ? 1 / 24 + 0.1 : 0.35, 0.001));
          await tester.pumpAndSettle();
          expect((open, shown), (1.0, 1));
          navKey.currentState!.pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          expect(open, closeTo(waits ? 1 - 1 / 24 : 0.75, 0.001));
          await tester.pump(const Duration(milliseconds: 20));
          expect(open, closeTo(waits ? 0.9 - 1 / 24 : 0.65, 0.001));
          await tester.pumpAndSettle();
        },
      );
    }

    testWidgets('a page that takes very long is not waited for whole', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navKey, home: const Text('home')),
      );
      var open = 0.0;
      navKey.currentState!.push<void>(
        GerakPageRoute<void>(
          transitionDuration: const Duration(milliseconds: 400),
          onRoute: (t) => open = t,
          builder: (_) => const Text('page'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(open, closeTo(0.25, 0.001), reason: '250 ms are given up');
      await tester.pumpAndSettle();
    });

    testWidgets('a late frame on the way holds the page, up to 150 ms in all', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navKey, home: const Text('home')),
      );
      var open = 0.0;
      navKey.currentState!.push<void>(
        GerakPageRoute<void>(
          transitionDuration: const Duration(milliseconds: 1000),
          onRoute: (t) => open = t,
          builder: (_) => const Text('page'),
        ),
      );
      Future<double> step(int ms) async {
        final before = open;
        await tester.pump(Duration(milliseconds: ms));
        return (open - before) * 1000;
      }

      await tester.pump();
      await step(8);
      expect(await step(16), closeTo(16, 0.01));
      // 100 ms late: it goes on by two frames, and gives up the rest.
      expect(await step(100), closeTo(33.33, 0.01));
      expect(await step(16), closeTo(16, 0.01));
      // 83.33 ms of the 150 are left.
      expect(await step(200), closeTo(116.67, 0.01));
      expect(await step(100), closeTo(100, 0.01), reason: 'nothing left');
      await tester.pumpAndSettle();
      expect(open, 1);

      // The way back too.
      navKey.currentState!.pop();
      await tester.pump();
      expect(await step(184), closeTo(-8.33, 0.01));
      expect(await step(100), closeTo(-33.33, 0.01));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });

    testWidgets('a page let go by hand closes from there at once', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navKey, home: const Text('home')),
      );
      var open = 0.0;
      final route = _HandRoute(
        transitionDuration: const Duration(milliseconds: 400),
        onRoute: (t) => open = t,
        builder: (_) => const Text('page'),
      );
      navKey.currentState!.push<void>(route);
      await tester.pumpAndSettle();
      route.swipeStart();
      route.swipeTo(0.6);
      await tester.pump();
      expect(open, closeTo(0.4, 0.001));
      route.swipeSettle(close: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(open, closeTo(0.2, 0.001));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });

    testWidgets('calls onRoute, onGone, and onDispose on push and pop', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      final values = <double>[];
      var goneCount = 0;
      var removedCount = 0;
      var disposeCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          home: const Scaffold(body: Text('home')),
        ),
      );

      navKey.currentState!.push<void>(
        GerakPageRoute<void>(
          transitionDuration: const Duration(milliseconds: 200),
          onRoute: values.add,
          onGone: () => goneCount++,
          onRemoved: () => removedCount++,
          onDispose: () => disposeCount++,
          builder: (_) => const SizedBox.expand(),
        ),
      );
      await tester.pumpAndSettle();
      expect(values, isNotEmpty);
      expect(values.last, 1.0);
      expect(goneCount, 0);
      expect(disposeCount, 0);

      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(values.last, 0.0);
      expect(goneCount, 1);
      expect(removedCount, 0);
      expect(disposeCount, 1);
    });

    testWidgets('calls onShown once the page has landed, not before', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      final values = <double>[];
      final shownAt = <double>[];
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          home: const Scaffold(body: Text('home')),
        ),
      );
      navKey.currentState!.push<void>(
        GerakPageRoute<void>(
          transitionDuration: const Duration(milliseconds: 200),
          onRoute: values.add,
          onShown: () => shownAt.add(values.last),
          builder: (_) => const SizedBox.expand(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(shownAt, isEmpty, reason: 'halfway open');
      await tester.pumpAndSettle();
      expect(shownAt, [1.0]);
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(shownAt, [1.0], reason: 'closing does not call it');
    });

    testWidgets(
      'calls onRemoved instead of onGone when removed without reverse animation',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        var goneCount = 0;
        var removedCount = 0;
        var disposeCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            home: const Scaffold(body: Text('home')),
          ),
        );

        final route = GerakPageRoute<void>(
          transitionDuration: const Duration(milliseconds: 200),
          onGone: () => goneCount++,
          onRemoved: () => removedCount++,
          onDispose: () => disposeCount++,
          builder: (_) => const SizedBox.expand(),
        );
        navKey.currentState!.push<void>(route);
        await tester.pumpAndSettle();

        navKey.currentState!.removeRoute(route);
        await tester.pump();
        expect(goneCount, 0);
        expect(removedCount, 1);
        expect(disposeCount, 1);
      },
    );
  });
}
