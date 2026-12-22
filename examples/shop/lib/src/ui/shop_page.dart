import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/shop_stage.dart';
import 'look.dart';
import 'stage_view.dart';
import 'top_bar.dart';
import 'topic_index.dart';
import 'toy_carousel.dart';

/// The shop screen, made for a portrait phone and laid out as a magazine cover: the stage fills
/// the screen, with the masthead at its top under the status bar and the 3D shelf in its middle,
/// and the topic index and the toy pages stand over its foot, with nothing behind them but the
/// sky, where a thumb reaches. When a product page opens, the top bar and the toy pages make way.
class ShopPage extends StatelessWidget {
  const ShopPage({super.key});

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final panel =
        18 +
        TopicIndex.height +
        10 +
        carouselHeight +
        math.max(insets.bottom, 8);
    final look = ShopLook.of(context);
    final stage = context.read<ShopStage>();
    final product = stage.product;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        // Light icons over the night sky, dark ones over the day's.
        statusBarIconBrightness: look.statusIcons,
        // iOS names the bar's own brightness: a dark bar has light icons.
        statusBarBrightness: look.statusIcons == Brightness.light
            ? Brightness.dark
            : Brightness.light,
        systemNavigationBarColor: const Color(0x00000000),
        systemNavigationBarIconBrightness: look.navigationIcons,
      ),
      child: ColoredBox(
        color: look.page,
        child: Stack(
          children: [
            // The shelf stands in the middle of the whole screen, its foot behind the toy pages.
            Positioned.fill(
              child: PauseWhenHidden(
                times: [stage.ambient, stage.skyTime],
                child: StageView(
                  bottomInset: panel,
                  // The masthead's capitals level with the top bar's buttons.
                  mastheadTop: insets.top + TopBar.buttonsTop,
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: insets.top,
              child: Moved(
                node: product.topBar,
                // It fades as a product page opens: by its own colours, not a layer.
                fadeScope: true,
                child: const RepaintBoundary(child: TopBar()),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: panel,
              child: Moved(
                node: product.panel,
                selfFade: true,
                // Keep the widget tree shape invariant across alpha == 0 and alpha > 0 so
                // ToyCarousel's PageController never unmounts when the panel fades out.
                // Opacity is strictly 0 (skip paint) or 1 (passthrough, no saveLayer), while
                // FadeScope fades the flat print directly by colour alpha.
                builder: (context, _, child) {
                  final alpha = product.panel.opacity;
                  return IgnorePointer(
                    ignoring: alpha <= 0,
                    child: Opacity(
                      opacity: alpha <= 0 ? 0.0 : 1.0,
                      child: FadeScope(opacity: alpha, child: child!),
                    ),
                  );
                },
                // No panel behind them: the toy pages stand on the sky, as print on a cover.
                child: RepaintBoundary(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: 18,
                      bottom: math.max(insets.bottom, 8),
                    ),
                    child: const Column(
                      children: [
                        TopicIndex(),
                        SizedBox(height: 10),
                        ToyCarousel(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
