import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/catalogue.dart';
import '../state/shop_controller.dart';
import 'look.dart';

/// All, then one chip per category, in a row that scrolls sideways; the chosen one is dark.
class FilterChips extends StatelessWidget {
  const FilterChips({super.key});

  /// The row's height.
  static const height = 40.0;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ShopController>();
    final filter = controller.state.filter;
    return SizedBox(
      height: height,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _Chip(
            key: const ValueKey<String>('chip all'),
            label: 'All',
            on: filter == null,
            onTap: () => controller.choose(null),
          ),
          for (final category in ToyCategory.values)
            _Chip(
              key: ValueKey<String>('chip ${category.name}'),
              label: category.label,
              on: filter == category,
              onTap: () => controller.choose(category),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;

  const _Chip({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: on ? look.accent : look.chip,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: on ? look.onAccent : look.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
