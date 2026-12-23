import 'package:flutter/widgets.dart';

import 'widget.dart';

/// Moves a whole page by [node], and fades it with a veil: [color], drawn over the page as strongly
/// as the pose's `veil` says, from 0 (the page as it is) to 1 (only the colour).
///
/// On a page whose background is that flat colour it looks like a fade, and a phone draws it as one
/// plain rectangle. A fade by the pose's `opacity` has the phone draw the whole page to the side
/// first, on every frame. Let one page go under its veil before the next one comes out of its own,
/// and give a page that is wholly under `opacity: 0`, so that only one is drawn at a time.
///
/// ```dart
/// // The page comes out of the colour over the second half, and isn't drawn before it.
/// Pose pageAt(double t) => {'opacity': t < 0.5 ? 0 : 1, 'veil': (2 - 2 * t).clamp(0, 1)};
///
/// engine.element(page, pageAt(0)).run(onValue, pageAt, time: open);
/// PageVeil(node: page, color: background, child: const DetailPage());
/// ```
class PageVeil extends StatelessWidget {
  /// The node whose pose moves the page, and whose `veil` fades it.
  final GerakNode node;

  /// The flat colour the page lies on.
  final Color color;

  /// The page.
  final Widget child;

  /// Fades [child] into [color] by [node]'s `veil`.
  const PageVeil({
    super.key,
    required this.node,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Moved(
    node: node,
    child: CustomPaint(
      foregroundPainter: _NodeVeil(node, color),
      child: RepaintBoundary(child: child),
    ),
  );
}

class _NodeVeil extends CustomPainter {
  final GerakNode node;
  final Color color;

  _NodeVeil(this.node, this.color) : super(repaint: node);

  @override
  void paint(Canvas canvas, Size size) {
    final veil = (node.pose['veil'] ?? 0).clamp(0.0, 1.0);
    VeilPainter(color.withValues(alpha: color.a * veil)).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_NodeVeil old) => old.node != node || old.color != color;

  @override
  bool hitTest(Offset position) => false;
}

/// Fills its box with [color].
class VeilPainter extends CustomPainter {
  /// The colour, as strong as the veil is.
  final Color color;

  /// Fills with [color].
  const VeilPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
  }

  @override
  bool shouldRepaint(VeilPainter old) => old.color != color;

  @override
  bool hitTest(Offset position) => false;
}
