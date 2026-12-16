import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'filter_chips.dart';
import 'palette.dart';
import 'stage_view.dart';
import 'top_bar.dart';
import 'toy_carousel.dart';

/// How far the panel's rounded top reaches over the stage.
const _overlap = 24.0;

/// The shop screen, made for a portrait phone: the 3D shelf fills the screen from the top, under
/// the status bar and the top bar, and the panel with the chips and the carousel sits at the
/// bottom, where a thumb reaches.
class ShopPage extends StatelessWidget {
  const ShopPage({super.key});

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final panel =
        18 + FilterChips.height + 10 + carouselHeight + math.max(insets.bottom, 8);
    final top = insets.top + TopBar.height;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0x00000000),
        // Light icons over the night sky.
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0x00000000),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: ColoredBox(
        color: Palette.page,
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
              child: const TopBar(),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: panel,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Palette.page,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(_overlap),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x18000000),
                      blurRadius: 16,
                      offset: Offset(0, -2),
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
          ],
        ),
      ),
    );
  }
}
