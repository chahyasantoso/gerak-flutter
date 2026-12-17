import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../motion/sack_motion.dart';
import '../motion/sack_stage.dart';
import '../motion/shop_stage.dart';
import 'page_swipe.dart';
import 'sack_screen.dart';

/// The sack's page in the screen's list of pages.
class SackRoutePage extends Page<void> {
  /// Reduced motion: the page opens and closes in a short fade.
  final bool calm;

  const SackRoutePage({required this.calm})
    : super(key: const ValueKey<String>('sack'), name: 'sack');

  @override
  Route<void> createRoute(BuildContext context) =>
      SackRoute(page: this, stage: context.read<ShopStage>().sack);
}

/// The sack's page's route. As the product page's, it draws no transition of its own: its
/// animation is the gerak value `route` the sack's page moves by. It is see-through, over the
/// shop or the product page, which dims behind it. A finger drags it back by hand ([HandSwipe]).
class SackRoute extends PageRoute<void> with HandSwipe<void> {
  final SackStage stage;

  SackRoute({required SackRoutePage page, required this.stage})
    : super(settings: page);

  SackRoutePage get _page => settings as SackRoutePage;

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: _page.calm ? sackCalmMs : sackOpenMs);

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: _page.calm ? sackCalmMs : sackCloseMs);

  @override
  void install() {
    super.install();
    animation!
      ..addListener(_moved)
      ..addStatusListener(_status);
  }

  // While offstage, Hero measures the new page with the animation at 1 for a frame: not where the
  // page is, so the stage keeps the last real value.
  void _moved() {
    if (!offstage) stage.routeTo(animation!.value);
  }

  void _status(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) stage.gone();
  }

  @override
  void dispose() {
    animation
      ?..removeListener(_moved)
      ..removeStatusListener(_status);
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => BackGesture(
    route: this,
    child: SackScreen(route: this),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
