import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Pose;

import 'widget.dart';

/// Paints with the numbers of a [GerakNode], such as how full a glass is, and builds nothing.
///
/// It paints again when one of [GerakNode.numbers] has changed, [repaint] tells so, or it is built
/// with another [paint]. So a node that only moves, turns or fades paints nothing again: what
/// [paint] needs of those has to come through [repaint].
///
/// ```dart
/// Moved(
///   node: glass,
///   repaintBoundary: true,
///   child: Painted(
///     node: glass,
///     size: const Size(40, 60),
///     paint: (canvas, size, numbers) => canvas.drawRect(
///       Offset.zero & Size(size.width, size.height * (numbers['fill'] ?? 0)),
///       Paint()..color = const Color(0xFF7A4B2A),
///     ),
///   ),
/// )
/// ```
class Painted extends StatelessWidget {
  /// The node whose numbers it paints.
  final GerakNode node;

  /// Paints on [canvas] in a box of [size], under [child].
  final void Function(Canvas canvas, Size size, Pose numbers) paint;

  /// What else to paint again for, such as the time of a shader.
  final Listenable? repaint;

  /// The size to take where there is no [child].
  final Size size;

  /// What lies on the painting.
  final Widget? child;

  /// Paints [node]'s numbers with [paint].
  const Painted({
    super.key,
    required this.node,
    required this.paint,
    this.repaint,
    this.size = Size.zero,
    this.child,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _NumbersPainter(node, paint, repaint),
    size: size,
    child: child,
  );
}

final class _NumbersPainter extends CustomPainter {
  final GerakNode node;
  final void Function(Canvas canvas, Size size, Pose numbers) onPaint;
  final Listenable? also;

  _NumbersPainter(this.node, this.onPaint, this.also)
    : super(
        repaint: also == null
            ? node.numbers
            : Listenable.merge([node.numbers, also]),
      );

  @override
  void paint(Canvas canvas, Size size) =>
      onPaint(canvas, size, node.numbers.value);

  @override
  bool shouldRepaint(_NumbersPainter old) =>
      !identical(old.node, node) ||
      old.onPaint != onPaint ||
      !identical(old.also, also);
}

/// Builds from what [pick] takes of a [GerakNode]'s pose, and only when that is another one: a
/// number that is shown as text, or whether something is open.
///
/// What is picked is compared with `==`, so pick a number, a bool or a record of them, not a list.
class Posed<T> extends StatefulWidget {
  /// The node whose pose it reads.
  final GerakNode node;

  /// Takes what is to be shown from the whole pose.
  final T Function(Pose pose) pick;

  /// Builds from what was picked.
  final Widget Function(BuildContext context, T picked, Widget? child) builder;

  /// Handed to [builder] as it is, for a part that never changes.
  final Widget? child;

  /// Builds with [builder] from what [pick] takes of [node]'s pose.
  const Posed({
    super.key,
    required this.node,
    required this.pick,
    required this.builder,
    this.child,
  });

  @override
  State<Posed<T>> createState() => _PosedState<T>();
}

final class _PosedState<T> extends State<Posed<T>> {
  late T _picked = _pick();

  T _pick() => widget.pick(widget.node.pose);

  void _update() {
    final now = _pick();
    if (now != _picked) setState(() => _picked = now);
  }

  @override
  void initState() {
    super.initState();
    widget.node.addListener(_update);
  }

  @override
  void didUpdateWidget(Posed<T> old) {
    super.didUpdateWidget(old);
    if (!identical(old.node, widget.node)) {
      old.node.removeListener(_update);
      widget.node.addListener(_update);
    }
    _picked = _pick();
  }

  @override
  void dispose() {
    widget.node.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _picked, widget.child);
}
