import 'package:flutter/widgets.dart';

import 'app.dart';
import 'src/ui/order_page.dart';
import 'src/ui/palette.dart';

/// The demos of this app, each with a clock and stages of its own.
enum Demo {
  /// Cookies that go into a jar.
  jar('Jar'),

  /// An order that goes through four states, on a `GerakTheater`.
  order('Order');

  /// What its tab says.
  final String label;
  const Demo(this.label);
}

/// Shows one [Demo], and a tab for each.
class DemosApp extends StatefulWidget {
  /// Creates the app, on the jar.
  const DemosApp({super.key});

  @override
  State<DemosApp> createState() => _DemosAppState();
}

class _DemosAppState extends State<DemosApp> {
  Demo _shown = Demo.jar;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      fit: StackFit.expand,
      children: [
        switch (_shown) {
          Demo.jar => const JarApp(),
          Demo.order => const OrderApp(),
        },
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [for (final demo in Demo.values) _tab(demo)],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _tab(Demo demo) => Semantics(
    button: true,
    selected: demo == _shown,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _shown = demo),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          demo.label,
          style: TextStyle(
            fontSize: 16,
            color: Palette.ink,
            fontWeight: demo == _shown ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    ),
  );
}
