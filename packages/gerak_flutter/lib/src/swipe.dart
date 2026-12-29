import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A page route that a finger drags back by hand: a swipe from the screen's left edge
/// ([EdgeSwipe]), or Android's back gesture ([BackGesture]). Let go past halfway, or with a flick,
/// and the page closes; let go short and it springs open again.
mixin HandSwipe<T> on TransitionRoute<T> {
  /// A drag back by hand starts. False when the page is not the one on top, as while it closes or
  /// while another page is over it.
  bool swipeStart() {
    if (!isCurrent) return false;
    navigator?.didStartUserGesture();
    return true;
  }

  /// The finger moved [share] of the screen's width to the right.
  void swipeBy(double share) {
    final controller = this.controller;
    if (controller == null) return;
    _swipeTo(controller.value - share);
  }

  /// The phone's back gesture is [progress] of the way along, from 0 to 1.
  void swipeTo(double progress) => _swipeTo(1 - progress);

  void _swipeTo(double value) {
    final controller = this.controller;
    if (controller == null || navigator?.userGestureInProgress != true) return;
    // Never quite 0 by hand, so the route is not taken for closed while the finger is down.
    controller.value = value.clamp(0.001, 1.0);
  }

  /// The finger let go at [speed] screen widths a second, to the right: past halfway, or with a
  /// flick, the page closes, or else it springs open again.
  void swipeEnd(double speed) {
    final controller = this.controller;
    if (controller == null) return;
    swipeSettle(close: speed > 1 || (speed > -1 && controller.value < 0.5));
  }

  /// The drag by hand ends: the page closes from where it is, or springs open again.
  void swipeSettle({required bool close}) {
    final controller = this.controller;
    final navigator = this.navigator;
    if (controller == null || navigator == null) return;
    if (!navigator.userGestureInProgress) return;
    if (close) {
      // Pops it, which reverses its animation from here and tells the screen it is gone.
      if (isCurrent) navigator.pop();
    } else {
      controller.forward();
    }
    if (controller.isAnimating) {
      late final AnimationStatusListener done;
      done = (_) {
        navigator.didStopUserGesture();
        controller.removeStatusListener(done);
      };
      controller.addStatusListener(done);
    } else {
      navigator.didStopUserGesture();
    }
  }
}

/// A strip down the screen's left edge whose swipe drags [route] back. It is only there where the
/// phone keeps no screen edge for a gesture of its own: on Android's gesture navigation the
/// phone's back gesture drags the page instead ([BackGesture]), and one swipe would otherwise do
/// both.
class EdgeSwipe extends StatelessWidget {
  /// The route the swipe drags back.
  final HandSwipe<Object?> route;

  /// The strip's key, for tests.
  final Key? stripKey;

  /// A strip that drags [route] back; put it in the page's `Stack`.
  const EdgeSwipe({super.key, required this.route, this.stripKey});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.systemGestureInsetsOf(context).left != 0) {
      return const SizedBox.shrink();
    }
    final width = MediaQuery.sizeOf(context).width;
    return Positioned(
      left: 0,
      top: 0,
      bottom: 0,
      width: 20,
      child: GestureDetector(
        key: stripKey,
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => route.swipeStart(),
        onHorizontalDragUpdate: (d) =>
            route.swipeBy((d.primaryDelta ?? 0) / width),
        onHorizontalDragEnd: (d) =>
            route.swipeEnd((d.primaryVelocity ?? 0) / width),
        // The phone may take the finger for its own back gesture: the page settles by where it
        // is, and the phone's back, if it comes, closes it.
        onHorizontalDragCancel: () => route.swipeEnd(0),
      ),
    );
  }
}

/// Android's back gesture over a page: predictive back, on Android 14 and later with
/// `android:enableOnBackInvokedCallback` in the manifest. The page follows the finger, as the edge
/// swipe makes it do, closes when the phone commits the gesture, and springs open again when the
/// finger lets go short. Only the page on top takes it. A back button has no finger to follow: it
/// is left to the screen's [WidgetsBindingObserver.didPopRoute], which closes the page at once.
class BackGesture extends StatefulWidget {
  /// The route the gesture drags back.
  final HandSwipe<Object?> route;

  /// The page.
  final Widget child;

  /// Whether the page takes a gesture now; always when null. A gesture it leaves is a plain
  /// back when the phone commits it, which the screen's `didPopRoute` gets.
  final bool Function()? takes;

  /// Lets Android's back gesture drag [route] back over [child].
  const BackGesture({
    super.key,
    required this.route,
    required this.child,
    this.takes,
  });

  @override
  State<BackGesture> createState() => _BackGestureState();
}

class _BackGestureState extends State<BackGesture> with WidgetsBindingObserver {
  /// Whether this page took the gesture that is going on.
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.touchOffset == null) return false;
    if (!(widget.takes?.call() ?? true)) return false;
    return _dragging = widget.route.swipeStart();
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_dragging) widget.route.swipeTo(backEvent.progress);
  }

  @override
  void handleCommitBackGesture() => _end(close: true);

  @override
  void handleCancelBackGesture() => _end(close: false);

  void _end({required bool close}) {
    if (!_dragging) return;
    _dragging = false;
    widget.route.swipeSettle(close: close);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
