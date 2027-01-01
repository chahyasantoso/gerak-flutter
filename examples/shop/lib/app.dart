import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_scene/scene.dart' show Scene, TextureSource;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/domain/catalogue.dart' show toyById;
import 'src/domain/checkout.dart' show CheckoutForm;
import 'src/domain/shop_state.dart';
import 'src/models/shop_models.dart';
import 'src/motion/checkout_stage.dart' show checkoutLayout;
import 'src/motion/product_stage.dart' show productLayout;
import 'src/motion/sack_stage.dart' show sackLayout;
import 'src/motion/shop_stage.dart';
import 'src/state/shop_controller.dart';
import 'src/ui/order_painter.dart';
import 'src/ui/checkout_route.dart';
import 'src/ui/loading_page.dart';
import 'src/ui/look.dart';
import 'src/ui/melt_painter.dart';
import 'src/ui/perf_hud.dart';
import 'src/ui/product_route.dart';
import 'src/ui/present_layer.dart';
import 'src/ui/sack_route.dart';
import 'src/ui/shop_page.dart';
import 'src/ui/shop_theme.dart';
import 'src/ui/sky_painter.dart';
import 'src/ui/sprite_painter.dart';

/// Wires the shop: the stage with its one engine and its 3D shelf, the controller over it, and
/// the page. The stage starts building the 3D shelf as soon as it is made; the loading page shows
/// over the shop meanwhile, when [loading] says so.
class ShopApp extends StatelessWidget {
  /// The engine's clock; a new [FrameClock] when null. The stage stops it when it is disposed.
  final FrameClock? clock;

  /// Forces reduced motion on or off; the platform's setting when null.
  final bool? reduced;

  /// Forces the night look (dark mode) on or off; when null the shop opens in the phone's own
  /// setting and follows it while it is open.
  final bool? night;

  /// Readies the 3D engine; flutter_scene's own when null. A test without Flutter GPU passes one
  /// that throws, and the shop runs without its 3D view.
  final Future<void> Function()? initialize;

  /// Makes the 3D scene; a plain one when null. Tests pass one with pacing off.
  final Scene Function()? newScene;

  /// Loads the 3D models, calling `loadedOne` as each is in; from the app's assets when null.
  /// Tests load them up front.
  final Future<ShopModels> Function(void Function() loadedOne)? models;

  /// Makes the 3D scene's texture of the sheet its small pictures are on; when null, copies it to
  /// the GPU. That waits on real work, so tests make it up front.
  final Future<TextureSource> Function(ui.Image sheet)? sprites;

  /// Shows the loading page over the shop while the 3D models load; the shop opens as it lifts
  /// away. When null, only when the app readies its own 3D engine and loads its own models (both
  /// [initialize] and [models] null), as the app itself does.
  final bool? loading;

  /// The checkout's form as filled in before; empty when null. A walk that cannot type passes
  /// one, to get past the steps that need it.
  final CheckoutForm? form;

  /// Shows the live [GerakPerfOverlay] pill; enabled via `--dart-define=GERAK_PERF=true` by
  /// default.
  final bool showPerfOverlay;

  /// Shows the live [GerakInspector] toolbar and node inspector; enabled via
  /// `--dart-define=GERAK_INSPECTOR=true` by default.
  final bool showInspector;

  /// Optional [FrameLog] whose observer follows page transitions; enabled in `main.dart` via
  /// `--dart-define=FRAMES=true`.
  final FrameLog? frames;

  const ShopApp({
    super.key,
    this.clock,
    this.reduced,
    this.night,
    this.initialize,
    this.newScene,
    this.models,
    this.sprites,
    this.loading,
    this.form,
    this.showPerfOverlay = const bool.fromEnvironment('GERAK_PERF'),
    this.showInspector = const bool.fromEnvironment('GERAK_INSPECTOR'),
    this.frames,
  });

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Toy Box',
    color: ShopLook.snowyDay.accent,
    debugShowCheckedModeBanner: false,
    // The screen sets the theme of the look the shop shows (`_Screen`), which can differ from
    // the phone's own setting.
    theme: shopTheme(ShopLook.snowyDay),
    scrollBehavior: const ShopScrollBehavior(),
    builder: (context, _) {
      final calm = reduced ?? reducedMotion(context);
      // The shop opens in the phone's look, with no melt.
      final dark =
          night ?? MediaQuery.platformBrightnessOf(context) == Brightness.dark;
      final waits = loading ?? (initialize == null && models == null);
      return MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ShopStage(
              clock: clock,
              drawSprites: drawSpriteSheet,
              drawSky: drawSky,
              drawOrder: drawOrder,
              drawMelt: drawMelt,
              reduced: calm,
              night: dark,
              initialize: initialize,
              newScene: newScene,
              models: models,
              sprites: sprites,
            )..load(),
          ),
          ChangeNotifierProvider(
            create: (context) {
              final shop = ShopController(
                motion: context.read<ShopStage>(),
                initial: ShopState(
                  reduced: calm,
                  night: dark,
                  form: form ?? const CheckoutForm(),
                ),
              );
              // With the loading page, the shop opens as it goes.
              if (!waits) shop.start();
              return shop;
            },
          ),
        ],
        child: _Screen(
          followPhone: night == null,
          loading: waits,
          showPerfOverlay: showPerfOverlay,
          showInspector: showInspector,
          frames: frames,
        ),
      );
    },
  );
}

/// The shop's pages with the melting sheet over them, in one boundary the stage takes its pictures
/// of, so a change of look made while one melts starts from what the screen shows. With
/// [followPhone] it tells the controller when the phone's own light or dark setting changes.
///
/// The pages are the shop, with its 3D stage, over it the open toy's product page, which is
/// see-through: the one stage shows behind both, and over either the sack's page. The name and
/// price that fly from the card to the page's header fly over them all, and so does a present
/// flying into the sack. The back button or gesture closes the page on top. With [loading] the
/// loading page covers them all until it has gone.
class _Screen extends StatefulWidget {
  final bool followPhone;
  final bool loading;
  final bool showPerfOverlay;
  final bool showInspector;
  final FrameLog? frames;

  const _Screen({
    required this.followPhone,
    required this.loading,
    required this.showPerfOverlay,
    required this.showInspector,
    required this.frames,
  });

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> with WidgetsBindingObserver {
  final GlobalKey _boundary = GlobalKey();
  final HeroController _heroes = HeroController();
  late final ShopStage _stage;
  late bool _loading = widget.loading;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>()
      ..snapshot = _picture
      ..setLoadingCovered(_loading);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stage.snapshot = null;
    _heroes.dispose();
    super.dispose();
  }

  /// Whether the screen's pages can go back by themselves, as their navigator last said.
  bool _pagesCanPop = false;

  /// Whether a page is open or still closing.
  bool get _pagesBusy => _stage.product.busy || _stage.sheetOver;

  /// Tells the phone whether back is the app's (the navigator's notice, passed on by
  /// [MaterialApp] to `SystemNavigator.setFrameworkHandlesBack`): while a page is open, and also
  /// while one is still closing, so a back that comes then closes nothing rather than the app.
  /// Without it Android handles back itself and leaves the app.
  bool _pagesChanged(NavigationNotification notification) {
    _pagesCanPop = notification.canHandlePop;
    NavigationNotification(canHandlePop: _pagesCanPop || _pagesBusy)
        .dispatch(context);
    return true;
  }

  /// Back closes the page on top: the checkout goes a step back, or from its first step to the
  /// sack's page; else the sack's closes, or else an open product page; with none open the system
  /// has it. Android's back gesture over an open page is the page's own (`BackGesture`);
  /// this is a back button, or a back on a phone without predictive back.
  @override
  Future<bool> didPopRoute() async {
    final shop = context.read<ShopController>();
    final checkout = shop.state.checkout;
    if (checkout != null) {
      if (checkout.order != null) {
        shop.finishOrder();
      } else {
        shop.checkoutBack();
      }
      return true;
    }
    if (shop.state.sack) {
      shop.closeSack();
      return true;
    }
    // A page still closing takes the back too, so a quick second back does not leave the app.
    if (shop.state.open == null) return _pagesBusy;
    shop.closeProduct();
    return true;
  }

  @override
  void didChangePlatformBrightness() {
    if (!widget.followPhone) return;
    final dark =
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
    context.read<ShopController>().phoneLook(night: dark);
  }

  /// A picture of the screen as it shows now, at the screen's own pixels; null when there is no
  /// screen yet, or, in a debug build, when a change on it is not painted yet.
  ScreenShot? _picture() {
    final render = _boundary.currentContext?.findRenderObject();
    if (render is! RenderRepaintBoundary || !render.hasSize) return null;
    if (kDebugMode && render.debugNeedsPaint) return null;
    return (
      picture: render.toImageSync(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
      size: render.size,
    );
  }

  @override
  Widget build(BuildContext context) {
    final open = context.select<ShopController, String?>(
      (shop) => shop.state.open,
    );
    final sack = context.select<ShopController, bool>(
      (shop) => shop.state.sack,
    );
    final calm = context.select<ShopController, bool>(
      (shop) => shop.state.reduced,
    );
    final checkout = context.select<ShopController, bool>(
      (shop) => shop.state.checkout != null,
    );
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    _stage.product.layout = productLayout(size, padding);
    _stage.sackLayout = sackLayout(size, padding);
    _stage.checkoutLayout = checkoutLayout(size, padding);
    final look = ShopLook.of(context);
    // The look's Material theme, at once: the melt shows the change. Text outside a Material
    // widget gets the shop's own style, not Material's warning style.
    return GerakStageScope(
      stage: _stage.gerakStage,
      child: GerakMotionScope(
        engine: _stage.engine,
        policy: calm ? MotionPolicy.reduced : MotionPolicy.full,
        child: GerakHapticCueSink(
          engine: _stage.engine,
          child: GerakPerfOverlay(
            enabled: widget.showPerfOverlay,
            alignment: Alignment.topLeft,
            child: GerakInspector(
              enabled: widget.showInspector,
              child: RepaintBoundary(
                key: _boundary,
                child: Theme(
                  data: shopTheme(look),
                  child: DefaultTextStyle(
                    style: TextStyle(fontFamily: 'Roboto', color: look.ink),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        RouteFlight(
                          engine: _stage.engine,
                          child: HeroControllerScope(
                            controller: _heroes,
                            child: NotificationListener<NavigationNotification>(
                              onNotification: _pagesChanged,
                              child: Navigator(
                                observers: [
                                  if (widget.frames case final frames?)
                                    frames.observer,
                                ],
                                pages: [
                                  const _ShopRoutePage(),
                                  if (open != null)
                                    ProductRoutePage(
                                      toy: toyById(open),
                                      calm: calm,
                                    ),
                                  if (sack) SackRoutePage(calm: calm),
                                  if (checkout) CheckoutRoutePage(calm: calm),
                                ],
                                // A page popped by a swipe is closed here too.
                                onDidRemovePage: (page) {
                                  final shop = context.read<ShopController>();
                                  if (page is CheckoutRoutePage) {
                                    shop.closeCheckout();
                                  }
                                  if (page is SackRoutePage) shop.closeSack();
                                  if (page is ProductRoutePage) {
                                    shop.closeProduct();
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                        const PresentLayer(),
                        RepaintBoundary(
                          child: GerakCanvas(writer: _stage.melt),
                        ),
                        if (_loading)
                          LoadingPage(
                            onGone: () {
                              _stage.setLoadingCovered(false);
                              setState(() => _loading = false);
                            },
                          ),
                        if (const bool.fromEnvironment('PERF_HUD'))
                          const PerfHud(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The shop's own page, at the bottom of the screen's pages; it shows at once.
class _ShopRoutePage extends Page<void> {
  const _ShopRoutePage() : super(key: const ValueKey<String>('shop'));

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    pageBuilder: (_, _, _) => const ShopPage(),
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
  );
}
