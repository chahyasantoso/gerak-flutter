import 'package:flutter/widgets.dart';

import '../palette.dart';

/// A dark rounded button; faded and inert when [onTap] is null.
class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const PillButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.4 : 1,
        duration: const Duration(milliseconds: 150),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: Palette.ink,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label, style: const TextStyle(color: Palette.white)),
        ),
      ),
    ),
  );
}
