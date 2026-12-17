import 'package:flutter/widgets.dart';

import '../palette.dart';

/// A rounded button, lit when [selected]; faded and inert when [onTap] is null.
class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  const PillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    enabled: onTap != null,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.4 : 1,
        duration: const Duration(milliseconds: 150),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? Palette.active : Palette.panel,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Palette.night : Palette.text,
              fontSize: 14,
            ),
          ),
        ),
      ),
    ),
  );
}
