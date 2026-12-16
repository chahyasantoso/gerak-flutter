import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'widget.dart';

/// A [Stack] of [Moved] children painted far to near: in every frame it orders them by the `depth`
/// in their nodes' poses, lowest first, so a card behind draws under a card in front. Children
/// with the same depth keep their order. Give each child a key, so its state moves with it.
class DepthStack extends StatelessWidget {
  /// The moved children, painted by the `depth` in each one's pose, furthest first.
  final List<Moved> children;

  /// How children are aligned, as in [Stack].
  final AlignmentGeometry alignment;

  /// Whether children that leave the stack are clipped, as in [Stack].
  final Clip clipBehavior;

  const DepthStack({
    super.key,
    required this.children,
    this.alignment = Alignment.center,
    this.clipBehavior = Clip.none,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([for (final child in children) child.node]),
    builder: (context, _) => Stack(
      alignment: alignment,
      clipBehavior: clipBehavior,
      children: byDepth(children),
    ),
  );

  /// [children] ordered far to near by their nodes' `depth`; a missing depth reads 0.
  @visibleForTesting
  static List<Moved> byDepth(List<Moved> children) {
    final order = [...children.indexed];
    mergeSort(
      order,
      compare: (a, b) {
        final byDepth = _depth(a.$2).compareTo(_depth(b.$2));
        return byDepth != 0 ? byDepth : a.$1.compareTo(b.$1);
      },
    );
    return [for (final (_, child) in order) child];
  }

  static double _depth(Moved child) {
    final depth = child.node.pose['depth'];
    return depth != null && depth.isFinite ? depth : 0;
  }
}

/// Views [child] through one shared perspective, [distance] pixels from the screen and centred on
/// [alignment], so every [Moved] inside with `depth` or 3D turns shares one vanishing point.
/// Leave `perspective` out of those poses, since each would add its own.
class Perspective extends StatelessWidget {
  /// How far the eye is from the screen, in logical px: smaller looks deeper. Above 0.
  final double distance;

  /// The vanishing point within the child: the centre by default.
  final AlignmentGeometry alignment;

  /// The scene the perspective applies to, usually a [DepthStack].
  final Widget child;

  const Perspective({
    super.key,
    this.distance = 800,
    this.alignment = Alignment.center,
    required this.child,
  }) : assert(distance > 0);

  @override
  Widget build(BuildContext context) => Transform(
    alignment: alignment,
    transform: Matrix4.identity()..setEntry(3, 2, -1 / distance),
    child: child,
  );
}
