import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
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
      SackRoute(page: this, shop: context.read<ShopStage>());
}

/// The sack's page's route: owns a route-scoped [SackSheetStage] claimed from [shop] and disposes
/// it automatically once the route unmounts.
class SackRoute extends GerakPageRoute<void> with HandSwipe<void> {
  final ShopStage shop;
  late final SackSheetStage stage;

  SackRoute({required SackRoutePage page, required this.shop})
    : super(settings: page) {
    stage = shop.claimSack();
  }

  SackRoutePage get _page => settings as SackRoutePage;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: _page.calm ? sackCalmMs : sackOpenMs);

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: _page.calm ? sackCalmMs : sackCloseMs);

  @override
  void onRoute(double t) => stage.routeTo(t);

  @override
  void onGone() => shop.markSackGone(stage);

  @override
  void onDispose() => shop.disposeSack(stage);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => BackGesture(
    route: this,
    child: SackScreen(route: this, stage: stage),
  );
}
