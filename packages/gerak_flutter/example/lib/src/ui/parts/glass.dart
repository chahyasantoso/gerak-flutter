import 'package:flutter/widgets.dart';

import '../palette.dart';

/// The jar's glass: open at the top, rounded at the bottom.
class Glass extends StatelessWidget {
  const Glass({super.key});

  static const _edge = BorderSide(color: Palette.glassEdge, width: 4);

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.glass,
      border: Border(left: _edge, right: _edge, bottom: _edge),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
    ),
  );
}
