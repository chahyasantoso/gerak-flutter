import 'package:flutter/widgets.dart';

import '../palette.dart';

/// The amber "motion engine" badge.
class Badge extends StatelessWidget {
  final String label;

  const Badge({super.key, required this.label});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      color: const Color(0x24E8A33D),
      border: Border.all(color: const Color(0x6BE8A33D)),
    ),
    child: Center(
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: Palette.badgeInk,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 11 * 0.22,
        ),
      ),
    ),
  );
}

/// One letter of the big title.
class Letter extends StatelessWidget {
  final String char;

  const Letter({super.key, required this.char});

  @override
  Widget build(BuildContext context) => Text(
    char,
    style: const TextStyle(
      color: Palette.ink,
      fontSize: 112,
      fontWeight: FontWeight.w800,
      height: 1,
      letterSpacing: -112 * 0.04,
    ),
  );
}

/// The accent bar, amber into coral.
class AccentBar extends StatelessWidget {
  const AccentBar({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(999)),
      gradient: LinearGradient(colors: [Palette.amber, Palette.coral]),
    ),
  );
}

/// The glowing dot that hops along the bar.
class Dot extends StatelessWidget {
  const Dot({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Palette.ink,
      boxShadow: [BoxShadow(color: Color(0xD9E8A33D), blurRadius: 24)],
    ),
  );
}

/// One feature pill.
class Tag extends StatelessWidget {
  final String label;

  const Tag({super.key, required this.label});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      color: const Color(0x0DFFFFFF),
      border: Border.all(color: const Color(0x1FFFFFFF)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: Palette.pillInk,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 13 * 0.08,
        ),
      ),
    ),
  );
}
