import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/chapters.dart';
import '../palette.dart';

/// A chapter's card: frosted glass with its eyebrow, title, words and maybe a button, shown at its
/// node's pose. Tells [onHover] when the pointer comes onto it or leaves.
class ChapterCard extends StatelessWidget {
  final Chapter chapter;
  final GerakNode node;
  final double viewWidth;
  final ValueChanged<bool> onHover;
  final VoidCallback? onAction;

  const ChapterCard({
    super.key,
    required this.chapter,
    required this.node,
    required this.viewWidth,
    required this.onHover,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final titleSize = (viewWidth * 0.04).clamp(32.0, 48.0);
    final action = chapter.action;
    return MouseRegion(
      onEnter: (_) => onHover(true),
      onExit: (_) => onHover(false),
      child: Moved(
        node: node,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(20)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x73000000),
                  blurRadius: 60,
                  offset: Offset(0, 24),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(20)),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Palette.card,
                    borderRadius: const BorderRadius.all(Radius.circular(20)),
                    border: Border.all(color: const Color(0x1AFFFFFF)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 34,
                      vertical: 32,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chapter.eyebrow.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.4,
                            color: chapter.warm ? Palette.amber : Palette.cyan,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          chapter.title,
                          style: TextStyle(
                            fontSize: titleSize,
                            height: 1.04,
                            letterSpacing: -0.03 * titleSize,
                            fontWeight: FontWeight.w700,
                            color: Palette.ink,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          chapter.body,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.6,
                            color: Palette.muted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (action == null)
                          if (chapter == chapters.first)
                            const Text(
                              'SCROLL TO WALK ↓',
                              style: TextStyle(
                                fontSize: 12,
                                letterSpacing: 1.7,
                                color: Palette.faint,
                              ),
                            )
                          else
                            const SizedBox.shrink()
                        else
                          _Pill(label: '$action ↑', onTap: onAction),
                      ],
                    ),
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

class _Pill extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _Pill({required this.label, this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(999)),
            color: const Color(0x1FFDE047),
            border: Border.all(color: const Color(0x73FDE047)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Palette.gold,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
