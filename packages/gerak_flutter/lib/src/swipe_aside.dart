import 'package:flutter/widgets.dart';

/// A row that can be swiped sideways: [onMove] gets each step of the finger, in px (right is
/// positive), and [onLetGo] the finger's speed sideways when it lets go, in px a second. What
/// the swipe does is the owner's: it moves the row (on a node of its own) and decides, on let
/// go, whether the row goes aside or springs back.
///
/// [under] lies under the row, filling its box, and shows as the row moves off it (the queue's
/// "Later"). Without [onMove] the row can't be swiped; its own taps and long presses work either
/// way.
class SwipeAside extends StatelessWidget {
  final Widget child;
  final Widget? under;
  final VoidCallback? onStart;
  final ValueChanged<double>? onMove;
  final ValueChanged<double>? onLetGo;

  const SwipeAside({
    super.key,
    required this.child,
    this.under,
    this.onStart,
    this.onMove,
    this.onLetGo,
  });

  @override
  Widget build(BuildContext context) {
    final move = onMove;
    final letGo = onLetGo;
    final start = onStart;
    final row = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: move == null || start == null
          ? null
          : (_) => start(),
      onHorizontalDragUpdate: move == null ? null : (d) => move(d.delta.dx),
      onHorizontalDragEnd: move == null || letGo == null
          ? null
          : (d) => letGo(d.velocity.pixelsPerSecond.dx),
      child: child,
    );
    final under = this.under;
    if (under == null) return row;
    return Stack(
      children: [
        Positioned.fill(child: under),
        row,
      ],
    );
  }
}

/// Whether a row swiped to [offset] px and let go at [speed] px a second goes aside, rather than
/// springing back: when it went past [distance], or was flung faster than [fling], that way.
/// [left] and [right] say which ways it can go; a row that can only go left (a list's remove)
/// passes `right: false`.
///
/// ```dart
/// onLetGo: (speed) {
///   if (swipedAside(_swipe, speed, distance: 96, fling: 900, right: false)) {
///     remove(id);
///   } else {
///     row.run(springTo, const SpringToParams(to: {'x': 0}));
///   }
/// },
/// ```
bool swipedAside(
  double offset,
  double speed, {
  required double distance,
  double fling = double.infinity,
  bool left = true,
  bool right = true,
}) {
  bool goes(double sign) =>
      offset * sign > distance || speed * sign > fling;
  return (left && goes(-1)) || (right && goes(1));
}
