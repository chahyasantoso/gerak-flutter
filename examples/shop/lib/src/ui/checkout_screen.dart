import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/cart.dart';
import '../domain/catalogue.dart';
import '../domain/checkout.dart';
import '../domain/qris.dart';
import '../motion/checkout_motion.dart';
import '../motion/checkout_stage.dart';
import '../state/shop_controller.dart';
import 'checkout_steps.dart';
import 'look.dart';
import 'order_panel.dart';
import 'parts/back_button.dart';
import 'parts/qris_ticket.dart';
import 'parts/rolling_price.dart';
import 'parts/step_bar.dart';
import 'parts/step_physics.dart';
import 'type.dart';

/// How far a drag pulls against a step that is not right yet before its fields say so, in px.
const _pullPx = 24.0;

/// The checkout: three steps, Delivery, Payment and Review, as pages that swipe sideways under a
/// step bar that follows them. Its sheet slides in over the sack's page, which dims, and the total
/// lifts out of the sack's subtotal into the header. A step with problems will not let the pages
/// past it: a swipe stops there and its fields shake. Back goes a step back, and from the first
/// step to the sack. Paid with QRIS, the order's code comes up on a ticket over the steps before
/// the order goes through, and back takes it away.
class CheckoutScreen extends StatefulWidget {
  final HandSwipe<void> route;
  final CheckoutStage stage;

  const CheckoutScreen({super.key, required this.route, required this.stage});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  CheckoutStage get _stage => widget.stage;

  late final Map<Field, TextEditingController> _text;
  final FocusNode _cvv = FocusNode();

  /// The checkout as it was last open, and its sack, which a closing page still draws: after an
  /// order the sack is emptied as the page closes.
  Checkout? _last;
  Cart _lastCart = const Cart();

  /// The step the pages were last sent to.
  CheckoutStep? _shown;

  /// Whether the pages are on their way to it: the button under them waits, so a second quick tap
  /// is not taken for the next step's.
  bool _turning = false;

  void Function()? _cancelTurning;

  /// How far this drag has pulled the pages against a step that is not right yet, in px. Null once
  /// it was told so.
  double? _pulled = 0;

  @override
  void initState() {
    super.initState();
    final checkout = context.read<ShopController>().state.checkout;
    final form = checkout?.form ?? const CheckoutForm();
    _text = {
      for (final field in Field.values)
        field: TextEditingController(text: form[field]),
    };
    _shown = checkout?.step;
    if (form.giftWrap) _stage.noteShown();
    // The card turns over to show where its CVV is.
    _cvv.addListener(() => _stage.flip(toBack: _cvv.hasFocus));
  }

  @override
  void dispose() {
    _cancelTurning?.call();
    _cancelTurning = null;
    for (final text in _text.values) {
      text.dispose();
    }
    _cvv.dispose();
    super.dispose();
  }

  /// Sends the pages to [step] if they were not sent there already.
  void _follow(CheckoutStep step) {
    if (_shown == step) return;
    _shown = step;
    _turning = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _go(step));
  }

  /// The pages slide to [step], or with reduced motion fade out and in on it.
  void _go(CheckoutStep step) {
    if (!mounted) return;
    if (!_stage.pages.hasClients) return _turned();
    FocusManager.instance.primaryFocus?.unfocus();
    if ((_stage.pages.page ?? 0).round() == step.index &&
        (_stage.pages.page ?? 0) == step.index.toDouble()) {
      return _turned();
    }
    if (_stage.reduced) {
      _stage.turn();
      _cancelTurning?.call();
      _cancelTurning = _stage.engine.after((stepCalmMs ~/ 2).toDouble(), () {
        _cancelTurning = null;
        if (mounted && _stage.pages.hasClients) {
          _stage.pages.jumpToPage(step.index);
        }
        _cancelTurning = _stage.engine.after((stepCalmMs ~/ 2).toDouble(), () {
          _cancelTurning = null;
          _turned();
        });
      });
    } else {
      // Ends too when a finger takes the pages on the way.
      _stage.pages
          .animateToPage(
            step.index,
            duration: const Duration(milliseconds: stepMs),
            curve: Curves.easeInOutCubic,
          )
          .whenComplete(_turned);
    }
  }

  /// The pages are at their step: the button under them takes taps again.
  void _turned() {
    if (mounted && _turning) setState(() => _turning = false);
  }

  /// "Next", or on the last step "Place order", tapped on [step]. A second tap that comes before
  /// the step it asked for shows is not for that step.
  void _onward(ShopController shop, CheckoutStep step) {
    if (shop.state.checkout?.step != step) return;
    step == CheckoutStep.review ? shop.placeOrder() : shop.next();
  }

  /// The furthest page a swipe reaches: that of the first step with something wrong in it.
  int _furthest() {
    final checkout = context.read<ShopController>().state.checkout ?? _last;
    if (checkout == null) return 0;
    return furthestStep(checkout.form, today: checkout.today).index;
  }

  /// A drag against a step that is not right yet asks for the next one, once: its fields shake and
  /// say what is wrong, as "Next" does.
  bool _scrolled(ScrollNotification scroll) {
    if (scroll.depth != 0) return false;
    switch (scroll) {
      case ScrollStartNotification():
        _pulled = 0;
      case OverscrollNotification(
        :final overscroll,
        dragDetails: DragUpdateDetails(),
      ):
        final pulled = _pulled;
        final page = _stage.pages.page?.round();
        if (pulled == null ||
            overscroll <= 0 ||
            page == null ||
            page != _furthest() ||
            page == CheckoutStep.review.index) {
          return false;
        }
        _pulled = pulled + overscroll;
        if (_pulled! < _pullPx) return false;
        _pulled = null;
        context.read<ShopController>().chooseStep(
          CheckoutStep.values[page + 1],
        );
      case ScrollEndNotification():
        return _settled(scroll);
    }
    return false;
  }

  /// The pages came to rest after a swipe: the step they show is asked for. One past a step with
  /// problems is not given, and the pages go back.
  bool _settled(ScrollEndNotification end) {
    if (end.depth != 0) return false;
    final shop = context.read<ShopController>();
    final page = _stage.pages.page?.round();
    final checkout = shop.state.checkout;
    if (page == null || checkout == null) return false;
    if (page != checkout.step.index) {
      shop.chooseStep(CheckoutStep.values[page]);
    }
    final now = shop.state.checkout?.step;
    if (now != null && now.index != page) {
      _shown = now;
      // Not from within the scroll's end, which would end the way back too.
      WidgetsBinding.instance.addPostFrameCallback((_) => _go(now));
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.read<ShopController>();
    final live = context.select<ShopController, Checkout?>(
      (s) => s.state.checkout,
    );
    final liveCart = context.select<ShopController, Cart>((s) => s.state.cart);
    if (live != null) _lastCart = liveCart;
    final checkout = live ?? _last;
    final cart = live != null ? liveCart : _lastCart;
    if (checkout == null) return const SizedBox.shrink();
    _last = checkout;
    final placed = checkout.order != null;
    _follow(checkout.step);
    final look = ShopLook.of(context);
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final layout = checkoutLayout(size, padding);
    final keyboard = viewInsets.bottom > 0;
    final total = totalOf(cart, checkout.form);
    final first = checkout.step == CheckoutStep.delivery;
    final scrimBase = look.night
        ? const Color(0x99050818)
        : const Color(0x662B2A33);
    return GerakStageScope(
      stage: _stage.gerakStage,
      child: GerakHapticCueSink(
        child: Stack(
          children: [
            // The sack's page below dims.
            Positioned.fill(
              child: Scrim(
                node: _stage.scrim,
                color: scrimBase,
                absorbPointers: true,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: layout.sheetTop,
              bottom: 0,
              child: Moved(
                node: _stage.sheet,
                child: RepaintBoundary(
                  child: Material(
                    color: look.page,
                    elevation: 8,
                    shadowColor: look.shadow,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(bottom: viewInsets.bottom),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _header(look, cart, checkout),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  14,
                                  20,
                                  0,
                                ),
                                child: Moved(
                                  node: _stage.bar,
                                  selfFade: true,
                                  repaintBoundary: true,
                                  child: AsPicture(
                                    node: _stage.bar,
                                    child: StepBar(
                                      stage: _stage,
                                      step: checkout.step,
                                      look: look,
                                      calm: _stage.reduced,
                                      onTap: shop.chooseStep,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Moved(
                                  node: _stage.pagesNode,
                                  repaintBoundary: true,
                                  child: ScrollValueRefresh(
                                    scroll: [_stage.steps],
                                    child:
                                        NotificationListener<
                                          ScrollNotification
                                        >(
                                          onNotification: _scrolled,
                                          child: PageView(
                                            key: const ValueKey<String>(
                                              'checkout pages',
                                            ),
                                            controller: _stage.pages,
                                            physics: StepPhysics(
                                              furthest: _furthest,
                                            ),
                                            children: [
                                              DeliveryStep(
                                                stage: _stage,
                                                checkout: checkout,
                                                text: _text,
                                                shop: shop,
                                                look: look,
                                              ),
                                              PaymentStep(
                                                stage: _stage,
                                                checkout: checkout,
                                                text: _text,
                                                cvv: _cvv,
                                                shop: shop,
                                                look: look,
                                              ),
                                              ReviewStep(
                                                checkout: checkout,
                                                cart: cart,
                                                shop: shop,
                                                look: look,
                                              ),
                                            ],
                                          ),
                                        ),
                                  ),
                                ),
                              ),
                              // Out of the way while the keyboard is up: its own buttons move on.
                              if (!keyboard)
                                RepaintBoundary(
                                  child: _footer(
                                    look,
                                    shop,
                                    checkout,
                                    total,
                                    padding.bottom,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        // While the order's QRIS code shows, its ticket stands over the steps.
                        ValueListenableBuilder<bool>(
                          valueListenable: _stage.ticketUp,
                          builder: (context, up, _) => up
                              ? Positioned(
                                  left: 0,
                                  right: 0,
                                  top: checkoutHeaderHeight,
                                  bottom: 0,
                                  child: _qris(
                                    look,
                                    shop,
                                    checkout,
                                    cart,
                                    padding.bottom,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        // Once the order goes through, its page covers the steps.
                        if (placed)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: checkoutHeaderHeight,
                            bottom: 0,
                            child: OrderPanel(
                              stage: _stage.order,
                              things: _stage.orderThings,
                              sparks: _stage.orderSparks,
                              checkout: checkout,
                              count: cart.count,
                              bottom: padding.bottom,
                              look: look,
                              onHome: shop.finishOrder,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // The total, which lifts out of the sack's subtotal into the header.
            Positioned(
              right: 20,
              top: layout.total.dy - 15,
              height: 30,
              child: IgnorePointer(
                child: Moved(
                  node: _stage.total,
                  selfFade: true,
                  child: AsPicture(
                    node: _stage.total,
                    oversample: 1.2,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: RollingPrice(
                        key: const ValueKey<String>('checkout total'),
                        formatPrice(total),
                        style: totalStyle(look.ink),
                        name: 'checkout total',
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              top: padding.top + 6,
              child: Moved(
                node: _stage.back,
                selfFade: true,
                child: AsPicture(
                  node: _stage.back,
                  bleed: 12,
                  child: PageBackButton(
                    label: placed
                        ? 'Back to the shop'
                        : (first ? 'Back to the sack' : 'Back a step'),
                    buttonKey: const ValueKey<String>('checkout back'),
                    onTap: placed ? shop.finishOrder : shop.checkoutBack,
                  ),
                ),
              ),
            ),
            if (first && !placed)
              EdgeSwipe(
                route: widget.route,
                stripKey: const ValueKey<String>('checkout edge'),
              ),
          ],
        ),
      ),
    );
  }

  /// The veil over the steps and, rising over it, the ticket with the order's QRIS code.
  Widget _qris(
    ShopLook look,
    ShopController shop,
    Checkout checkout,
    Cart cart,
    double bottomPadding,
  ) {
    final veilBase = look.night
        ? const Color(0xD9050818)
        : const Color(0xB32B2A33);
    return Stack(
      children: [
        Positioned.fill(
          child: Scrim(
            node: _stage.qrisVeil,
            color: veilBase,
            absorbPointers: true,
          ),
        ),
        Positioned.fill(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              math.max(bottomPadding, 16),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Moved(
                  node: _stage.ticket,
                  child: QrisTicket(
                    stage: _stage,
                    payload: qrisPayload(
                      total: totalOf(cart, checkout.form),
                      bill: orderNumberOf(cart, checkout.form),
                    ),
                    total: totalOf(cart, checkout.form),
                    paid: !checkout.scanning,
                    look: look,
                    onCancel: shop.cancelQris,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(ShopLook look, Cart cart, Checkout checkout) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
    child: Moved(
      node: _stage.title,
      selfFade: true,
      repaintBoundary: true,
      child: AsPicture(
        node: _stage.title,
        child: SizedBox(
          height: 52,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Checkout', style: titleStyle(look.ink)),
                    Text(
                      '${cart.count} ${cart.count == 1 ? 'toy' : 'toys'} for Christmas',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: lineStyle(look.subtitle),
                    ),
                  ],
                ),
              ),
              // Room for the total, which is drawn on its own over the sheet.
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SizedBox(
                    height: 16,
                    child: Label('Total', colour: look.dim, size: 11),
                  ),
                  const SizedBox(height: 30, width: 0),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _footer(
    ShopLook look,
    ShopController shop,
    Checkout checkout,
    int total,
    double bottom,
  ) {
    final review = checkout.step == CheckoutStep.review;
    final label = switch (checkout.step) {
      CheckoutStep.delivery => 'Next: payment',
      CheckoutStep.payment => 'Next: review',
      CheckoutStep.review => switch (checkout.form.payBy) {
        PayBy.card => 'Place order · ${formatPrice(total)}',
        PayBy.qris => 'Pay with QRIS · ${formatPrice(total)}',
      },
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: look.line)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, math.max(bottom, 12)),
        child: FilledButton(
          key: ValueKey<String>(review ? 'place order' : 'next'),
          style: FilledButton.styleFrom(
            backgroundColor: look.accent,
            foregroundColor: look.onAccent,
            disabledBackgroundColor: look.accent,
            disabledForegroundColor: look.onAccent,
          ),
          onPressed: checkout.placing || _turning
              ? null
              : () => _onward(shop, checkout.step),
          child: checkout.placing
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: look.onAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Flexible(
                      child: Text(
                        'Wrapping your toys…',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                )
              // The label swaps letter by letter as the steps go by, and as the way to pay
              // changes on the last one.
              : SwapText(
                  label,
                  key: const ValueKey<String>('checkout label'),
                  enter: false,
                  name: 'checkout label',
                ),
        ),
      ),
    );
  }
}
