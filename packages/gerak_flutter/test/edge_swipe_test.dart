import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

class _TestHandRoute extends GerakPageRoute<void> with HandSwipe<void> {
  _TestHandRoute({required super.builder});
}

void main() {
  testWidgets(
    'EdgeSwipe does not rebuild when MediaQuery viewInsets change (keyboard open)',
    (tester) async {
      final route = _TestHandRoute(builder: (_) => const SizedBox.shrink());
      var edgeBuilds = 0;

      Widget host(double keyboardHeight) => MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          viewInsets: EdgeInsets.only(bottom: keyboardHeight),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              _EdgeSwipeProbe(route: route, onBuild: () => edgeBuilds += 1),
            ],
          ),
        ),
      );

      final prev = debugOnRebuildDirtyWidget;
      var swipeWidgetBuilds = 0;
      debugOnRebuildDirtyWidget = (Element e, bool builtOnce) {
        if (builtOnce && e.widget is EdgeSwipe) swipeWidgetBuilds += 1;
        prev?.call(e, builtOnce);
      };
      addTearDown(() => debugOnRebuildDirtyWidget = prev);

      await tester.pumpWidget(host(0));
      expect(edgeBuilds, 1);
      expect(swipeWidgetBuilds, 0);

      for (var h = 40.0; h <= 320.0; h += 40.0) {
        await tester.pumpWidget(host(h));
      }
      expect(
        swipeWidgetBuilds,
        0,
        reason: 'EdgeSwipe must subscribe only to systemGestureInsets and size',
      );
    },
  );
}

class _EdgeSwipeProbe extends StatelessWidget {
  final HandSwipe<Object?> route;
  final VoidCallback onBuild;
  const _EdgeSwipeProbe({required this.route, required this.onBuild});

  @override
  Widget build(BuildContext context) {
    onBuild();
    return EdgeSwipe(route: route);
  }
}
