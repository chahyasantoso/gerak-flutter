import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/motion_scope.dart';

import 'support/drawn.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

Widget _mediaHost({required bool disableAnimations, required Widget child}) =>
    MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    );

void main() {
  group(GerakMotionScope, () {
    late ManualClock clock;
    late Engine<GerakNode> engine;

    setUp(() {
      clock = ManualClock(0);
      engine = createEngine(clock: clock, writer: WidgetWriter());
    });

    tearDown(() {
      engine.dispose();
    });

    testWidgets(
      'syncs engine.policy live with MediaQueryData.disableAnimations',
      (tester) async {
        final policyCalls = <MotionPolicy>[];
        final stop = engine.onCall((call) {
          if (call is PolicyCall<GerakNode>) policyCalls.add(call.policy);
        });
        addTearDown(stop);

        await tester.pumpWidget(
          _mediaHost(
            disableAnimations: false,
            child: GerakMotionScope(
              engine: engine,
              child: const SizedBox.shrink(),
            ),
          ),
        );
        expect(engine.policy, MotionPolicy.full);
        expect(policyCalls, isEmpty, reason: 'does not write redundant policy');

        await tester.pumpWidget(
          _mediaHost(
            disableAnimations: true,
            child: GerakMotionScope(
              engine: engine,
              child: const SizedBox.shrink(),
            ),
          ),
        );
        expect(engine.policy, MotionPolicy.reduced);
        expect(policyCalls, [MotionPolicy.reduced]);

        await tester.pumpWidget(
          _mediaHost(
            disableAnimations: false,
            child: GerakMotionScope(
              engine: engine,
              child: const SizedBox.shrink(),
            ),
          ),
        );
        expect(engine.policy, MotionPolicy.full);
        expect(policyCalls, [MotionPolicy.reduced, MotionPolicy.full]);
      },
    );

    testWidgets('explicit policy overrides MediaQuery', (tester) async {
      await tester.pumpWidget(
        _mediaHost(
          disableAnimations: false,
          child: GerakMotionScope(
            engine: engine,
            policy: MotionPolicy.reduced,
            child: const SizedBox.shrink(),
          ),
        ),
      );
      expect(engine.policy, MotionPolicy.reduced);

      await tester.pumpWidget(
        _mediaHost(
          disableAnimations: true,
          child: GerakMotionScope(
            engine: engine,
            policy: MotionPolicy.full,
            child: const SizedBox.shrink(),
          ),
        ),
      );
      expect(engine.policy, MotionPolicy.full);
    });

    testWidgets('didUpdateWidget swaps engine and policy cleanly', (
      tester,
    ) async {
      final second = createEngine(clock: clock, writer: WidgetWriter());
      addTearDown(second.dispose);

      await tester.pumpWidget(
        _mediaHost(
          disableAnimations: true,
          child: GerakMotionScope(
            engine: engine,
            policy: MotionPolicy.full,
            child: const SizedBox.shrink(),
          ),
        ),
      );
      expect(engine.policy, MotionPolicy.full);
      expect(second.policy, MotionPolicy.full);

      // Clearing policy falls back to MediaQuery (disableAnimations: true).
      await tester.pumpWidget(
        _mediaHost(
          disableAnimations: true,
          child: GerakMotionScope(
            engine: engine,
            child: const SizedBox.shrink(),
          ),
        ),
      );
      expect(engine.policy, MotionPolicy.reduced);

      // Swapping to a new engine syncs the new engine immediately.
      await tester.pumpWidget(
        _mediaHost(
          disableAnimations: true,
          child: GerakMotionScope(
            engine: second,
            child: const SizedBox.shrink(),
          ),
        ),
      );
      expect(second.policy, MotionPolicy.reduced);
    });
  });

  group('widget reduced defaults follow engine.policy', () {
    late ManualClock clock;
    late Engine<GerakNode> engine;

    setUp(() {
      clock = ManualClock(0);
      engine = createEngine(clock: clock, writer: WidgetWriter());
    });

    tearDown(() {
      engine.dispose();
    });

    group(Eased, () {
      Widget buildEased({required bool open, bool? reduced}) => Directionality(
        textDirection: TextDirection.ltr,
        child: Eased(
          engine: engine,
          opacity: open ? 1 : 0,
          ms: 200,
          reduced: reduced,
          child: const SizedBox.square(dimension: 20),
        ),
      );

      testWidgets('follows engine.policy when reduced is omitted', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildEased(open: true));
        await tester.pumpWidget(buildEased(open: false));
        clock.step(16);
        await tester.pump();
        expect(movedOpacity(tester), 0);
      });

      testWidgets('respects explicit reduced: false and reduced: true', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildEased(open: false, reduced: false));
        await tester.pumpWidget(buildEased(open: true, reduced: false));
        clock.step(100);
        await tester.pump();
        final mid = movedOpacity(tester);
        expect(mid, greaterThan(0.1));
        expect(mid, lessThan(0.9));

        engine.policy = MotionPolicy.full;
        await tester.pumpWidget(buildEased(open: false, reduced: true));
        clock.step(16);
        await tester.pump();
        expect(movedOpacity(tester), 0);
      });
    });

    group(EasedValue, () {
      Widget buildColor(Color value, {bool? reduced}) => Directionality(
        textDirection: TextDirection.ltr,
        child: EasedValue.color(
          engine: engine,
          value: value,
          ms: 200,
          reduced: reduced,
          builder: (context, color, child) => ColoredBox(
            key: const ValueKey('swatch'),
            color: color,
            child: child,
          ),
          child: const SizedBox.square(dimension: 20),
        ),
      );

      Color shownColor(WidgetTester tester) =>
          tester.widget<ColoredBox>(find.byKey(const ValueKey('swatch'))).color;

      testWidgets('follows engine.policy when reduced is omitted', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildColor(_red));
        await tester.pumpWidget(buildColor(_blue));
        clock.step(16);
        await tester.pump();
        expect(shownColor(tester), _blue);
      });

      testWidgets('respects explicit reduced: false and reduced: true', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildColor(_red, reduced: false));
        await tester.pumpWidget(buildColor(_blue, reduced: false));
        clock.step(100);
        await tester.pump();
        final mid = shownColor(tester);
        expect(mid.r, greaterThan(0.1));
        expect(mid.b, greaterThan(0.1));

        engine.policy = MotionPolicy.full;
        await tester.pumpWidget(buildColor(_red, reduced: true));
        clock.step(16);
        await tester.pump();
        expect(shownColor(tester), _red);
      });
    });

    group(GerakSwitcher, () {
      Widget buildSwitcher(String label, {bool? reduced}) => Directionality(
        textDirection: TextDirection.ltr,
        child: GerakSwitcher(
          engine: engine,
          ms: 200,
          reduced: reduced,
          child: Text(label, key: ValueKey(label)),
        ),
      );

      testWidgets('follows engine.policy when reduced is omitted', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildSwitcher('First'));
        await tester.pumpWidget(buildSwitcher('Second'));
        clock.step(100);
        await tester.pump();

        // Reduced mode only fades; scale stays at 1.
        for (final moved in tester.widgetList<Moved>(find.byType(Moved))) {
          expect(moved.node.pose['scale'] ?? 1, closeTo(1, 1e-6));
        }
      });

      testWidgets('respects explicit reduced: false and reduced: true', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildSwitcher('First', reduced: false));
        await tester.pumpWidget(buildSwitcher('Second', reduced: false));
        clock.step(50);
        await tester.pump();

        final scaled = tester
            .widgetList<Moved>(find.byType(Moved))
            .any((m) => (m.node.pose['scale'] ?? 1) < 0.99);
        expect(scaled, isTrue);

        // Complete swap, then test reduced: true under MotionPolicy.full.
        clock.step(300);
        await tester.pump();
        await tester.pump();

        engine.policy = MotionPolicy.full;
        await tester.pumpWidget(buildSwitcher('Third', reduced: true));
        clock.step(50);
        await tester.pump();
        for (final moved in tester.widgetList<Moved>(find.byType(Moved))) {
          expect(moved.node.pose['scale'] ?? 1, closeTo(1, 1e-6));
        }
      });

      testWidgets('excludes leaving child from semantics while exiting', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(buildSwitcher('Play'));
          expect(find.semantics.byLabel('Play'), findsOne);

          await tester.pumpWidget(buildSwitcher('Pause'));
          clock.step(100);
          await tester.pump();

          // Both text widgets are still mounted mid-swap, but only the entering child is semantic.
          expect(find.text('Play'), findsOneWidget);
          expect(find.text('Pause'), findsOneWidget);
          expect(find.semantics.byLabel('Play'), findsNothing);
          expect(find.semantics.byLabel('Pause'), findsOne);
        } finally {
          semantics.dispose();
        }
      });
    });

    group(RollingCount, () {
      Widget buildCount(String text, {bool? reduced}) => Directionality(
        textDirection: TextDirection.ltr,
        child: RollingCount(
          text,
          engine: engine,
          reduced: reduced,
          style: const TextStyle(fontSize: 20),
        ),
      );

      bool anyRolling(WidgetTester tester) => tester
          .widgetList<Moved>(find.byType(Moved))
          .any(
            (m) =>
                (m.node.pose['opacity'] ?? 1) > 0.01 &&
                (m.node.pose['y'] ?? 0).abs() > 2,
          );

      testWidgets('follows engine.policy when reduced is omitted', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildCount('11'));
        clock.step(16);
        await tester.pump();

        await tester.pumpWidget(buildCount('18'));
        clock.step(100);
        await tester.pump();
        expect(anyRolling(tester), isFalse);
      });

      testWidgets('respects explicit reduced: false under reduced policy', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildCount('11', reduced: false));
        clock.step(16);
        await tester.pump();

        await tester.pumpWidget(buildCount('18', reduced: false));
        clock.step(100);
        await tester.pump();
        expect(anyRolling(tester), isTrue);
      });

      testWidgets('respects explicit reduced: true under full policy', (
        tester,
      ) async {
        engine.policy = MotionPolicy.full;
        await tester.pumpWidget(buildCount('18', reduced: true));
        clock.step(16);
        await tester.pump();

        await tester.pumpWidget(buildCount('29', reduced: true));
        clock.step(100);
        await tester.pump();
        expect(anyRolling(tester), isFalse);
      });
    });

    group(SwapText, () {
      Widget buildSwap(String text, {bool? reduced}) => Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 200,
          height: 40,
          child: SwapText(
            text,
            engine: engine,
            reduced: reduced,
            style: const TextStyle(fontSize: 20),
          ),
        ),
      );

      bool anyDisplaced(WidgetTester tester) => tester
          .widgetList<Moved>(find.byType(Moved))
          .any((m) => (m.node.pose['y'] ?? 0).abs() > 0.5);

      testWidgets('follows engine.policy when reduced is omitted', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildSwap('Hi'));
        clock.step(50);
        await tester.pump();
        expect(anyDisplaced(tester), isFalse);
      });

      testWidgets('respects explicit reduced: false and reduced: true', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildSwap('Hi', reduced: false));
        clock.step(50);
        await tester.pump();
        expect(anyDisplaced(tester), isTrue);

        clock.step(800);
        await tester.pump();
        await tester.pump();

        engine.policy = MotionPolicy.full;
        await tester.pumpWidget(buildSwap('Go', reduced: true));
        clock.step(50);
        await tester.pump();
        expect(anyDisplaced(tester), isFalse);
      });
    });

    group(TypedText, () {
      Widget buildTyped(String text, {bool? reduced}) => Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 200,
          height: 40,
          child: TypedText(
            text: text,
            onChanged: (_) {},
            engine: engine,
            style: const TextStyle(fontSize: 20),
            caret: _blue,
            reduced: reduced,
          ),
        ),
      );

      bool anyDropping(WidgetTester tester) => tester
          .widgetList<Moved>(find.byType(Moved))
          .any((m) => (m.node.pose['y'] ?? 0).abs() > 1);

      testWidgets('follows engine.policy when reduced is omitted', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildTyped('A'));
        await tester.pumpWidget(buildTyped('AB'));
        clock.step(40);
        await tester.pump();
        expect(anyDropping(tester), isFalse);
      });

      testWidgets('respects explicit reduced: false and reduced: true', (
        tester,
      ) async {
        engine.policy = MotionPolicy.reduced;
        await tester.pumpWidget(buildTyped('A', reduced: false));
        await tester.pumpWidget(buildTyped('AB', reduced: false));
        clock.step(40);
        await tester.pump();
        expect(anyDropping(tester), isTrue);

        clock.step(700);
        await tester.pump();

        engine.policy = MotionPolicy.full;
        await tester.pumpWidget(buildTyped('ABC', reduced: true));
        clock.step(40);
        await tester.pump();
        expect(anyDropping(tester), isFalse);
      });
    });
  });
}
