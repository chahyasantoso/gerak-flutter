import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';

void main() {
  testWidgets(
    'RepaintTracker counts direct boundary repaints and ignores nested boundaries',
    (tester) async {
      final parentKey = GlobalKey();
      final childKey = GlobalKey();
      final childSignal = ValueNotifier<int>(0);
      final parentSignal = ValueNotifier<int>(0);
      addTearDown(childSignal.dispose);
      addTearDown(parentSignal.dispose);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: parentKey,
            child: CustomPaint(
              painter: _SignalPainter(parentSignal),
              child: RepaintBoundary(
                key: childKey,
                child: CustomPaint(
                  painter: _SignalPainter(childSignal),
                  child: const SizedBox(width: 40, height: 40),
                ),
              ),
            ),
          ),
        ),
      );

      final parent = RepaintTracker.of(
        tester.renderObject(find.byKey(parentKey)),
      );
      final child = RepaintTracker.of(
        tester.renderObject(find.byKey(childKey)),
      );

      // Repainting the nested child boundary must not count against the parent.
      childSignal.value = 1;
      await tester.pump();
      expect(parent.sample(), isFalse);
      expect(child.sample(), isTrue);
      expect(parent.repaints, 0);
      expect(child.repaints, 1);

      // Repainting the parent boundary counts against the parent, not the child.
      parentSignal.value = 1;
      await tester.pump();
      expect(parent.sample(), isTrue);
      expect(child.sample(), isFalse);
      expect(parent.repaints, 1);
      expect(child.repaints, 1);

      parent.reset();
      expect(parent.repaints, 0);
    },
  );

  testWidgets(
    'fractionalOpacityLayerCount counts only 0 < alpha < 255 layers',
    (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              Opacity(opacity: 0, child: SizedBox(width: 20, height: 20)),
              Opacity(opacity: 1, child: SizedBox(width: 20, height: 20)),
              Opacity(opacity: 0.5, child: SizedBox(width: 20, height: 20)),
              Opacity(opacity: 0.25, child: SizedBox(width: 20, height: 20)),
            ],
          ),
        ),
      );
      expect(fractionalOpacityLayerCount(tester), 2);
    },
  );
}

class _SignalPainter extends CustomPainter {
  final ValueNotifier<int> signal;
  _SignalPainter(this.signal) : super(repaint: signal);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color(0xFF000000 + signal.value),
    );
  }

  @override
  bool shouldRepaint(_SignalPainter old) => !identical(old.signal, signal);
}
