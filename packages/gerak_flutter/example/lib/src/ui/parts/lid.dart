import 'package:flutter/widgets.dart';

import '../palette.dart';

/// The jar's lid, a flat bar.
class Lid extends StatelessWidget {
  const Lid({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.lid,
      borderRadius: BorderRadius.circular(6),
    ),
  );
}
