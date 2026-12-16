import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/shop_stage.dart';
import 'filter_chips.dart';
import 'look.dart';
import 'stage_view.dart';
import 'top_bar.dart';
import 'toy_carousel.dart';

/// How far the panel's rounded top reaches over the stage.
const _overlap = 24.0;

/// The shop screen, made for a portrait phone: the 3D shelf fills the screen from the top, under
/// the status bar and the top bar, and the panel with the chips and the carousel sits at the
/// bottom, where a thumb reaches. When a product page opens, the top bar and the panel make way.
class ShopPage extends StatelessWidget {
  const ShopPage({super.key});

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final panel =
        18 +
        FilterChips.height +
        10 +
        carouselHeight +
        math.max(insets.bottom, 8);
    final top = insets.top + TopBar.height;
    final look = ShopLook.of(context);
    final product = context.read<ShopStage>().product;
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
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: panel - _overlap,
              child: StageView(topInset: top, bottomInset: _overlap),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: insets.top,
              child: Moved(node: product.topBar, child: const TopBar()),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: panel,
              child: Moved(
                node: product.panel,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: look.page,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(_overlap),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: look.shadow,
                        blurRadius: 16,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: 18,
                      bottom: math.max(insets.bottom, 8),
                    ),
                    child: const Column(
                      children: [
                        FilterChips(),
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
