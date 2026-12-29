import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'widget.dart';

/// A dimming backdrop driven by [node]'s opacity without widget rebuilds or an offscreen `Opacity`
/// layer.
///
/// Paints a flat rectangle of [color] scaled by [node.opacity] inside a [RepaintBoundary] and a
/// [Moved] (`selfFade: true`), quantising alpha to 8-bit steps so non-opacity pose changes and
/// sub-1/255 spring tails do not trigger redundant repaints.
///
/// When [onTap] is provided, tapping the visible scrim invokes it and blocks touches from reaching
/// widgets below. When [absorbPointers] is true and [onTap] is null, touches on the visible scrim
/// are absorbed without invoking a callback. In both cases [Moved]'s [hiddenBelow] lets touches
/// pass through once the scrim fades below that threshold or leaves.
///
/// ```dart
/// Positioned.fill(
///   child: Scrim(
///     node: sheet.scrim,
///     color: const Color(0x66000000),
///     onTap: closeSheet,
///   ),
/// )
/// ```
class Scrim extends StatelessWidget {
  /// The node whose opacity (0..1) scales [color].
  final GerakNode node;

  /// The scrim colour at full opacity (`node.opacity == 1`).
  final Color color;

  /// Called when the visible scrim is tapped. Also blocks touches from reaching widgets below.
  final VoidCallback? onTap;

  /// Whether to absorb touches while visible when [onTap] is null. Defaults to false so a passive
  /// backdrop dim lets touches pass through.
  final bool absorbPointers;

  /// Opacity threshold below which pointer hit-testing and semantics are suppressed. Forwarded to
  /// [Moved.hiddenBelow]. Defaults to `0.05`.
  final double hiddenBelow;

  /// Optional widget placed inside the scrim.
  final Widget? child;

  /// Creates a dimming backdrop driven by [node]'s opacity.
  const Scrim({
    super.key,
    required this.node,
    required this.color,
    this.onTap,
    this.absorbPointers = false,
    this.hiddenBelow = 0.05,
    this.child,
  }) : assert(hiddenBelow >= 0 && hiddenBelow <= 1);

  @override
  Widget build(BuildContext context) {
    Widget surface = _ScrimPaint(node: node, color: color, child: child);
    if (onTap != null) {
      surface = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: surface,
      );
    } else if (absorbPointers) {
      surface = AbsorbPointer(child: surface);
    }
    return RepaintBoundary(
      child: Moved(
        node: node,
        selfFade: true,
        hiddenBelow: hiddenBelow,
        child: surface,
      ),
    );
  }
}

final class _ScrimPaint extends SingleChildRenderObjectWidget {
  final GerakNode node;
  final Color color;

  const _ScrimPaint({required this.node, required this.color, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderScrimPaint(node, color);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderScrimPaint renderObject,
  ) {
    renderObject
      ..node = node
      ..color = color;
  }
}

final class _RenderScrimPaint extends RenderProxyBox {
  GerakNode _node;
  Color _color;
  int _alpha;

  _RenderScrimPaint(this._node, this._color)
    : _alpha = _quantizedAlpha(_color, _node);

  static int _quantizedAlpha(Color color, GerakNode node) =>
      (color.a * node.opacity * 255).round().clamp(0, 255);

  set node(GerakNode value) {
    if (identical(value, _node)) return;
    if (attached) _node.removeListener(_update);
    _node = value;
    if (attached) _node.addListener(_update);
    _update();
  }

  set color(Color value) {
    if (value == _color) return;
    _color = value;
    _alpha = _quantizedAlpha(_color, _node);
    markNeedsPaint();
  }

  void _update() {
    final next = _quantizedAlpha(_color, _node);
    if (next == _alpha) return;
    _alpha = next;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _node.addListener(_update);
    _update();
  }

  @override
  void detach() {
    _node.removeListener(_update);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_alpha > 0) {
      context.canvas.drawRect(
        offset & size,
        Paint()..color = _color.withAlpha(_alpha),
      );
    }
    super.paint(context, offset);
  }
}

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
