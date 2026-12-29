import 'package:flutter/widgets.dart';
import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/checkout.dart';
import 'checkout_motion.dart';
import 'order_stage.dart';
import 'sack_motion.dart' show lineFadeMs, lineShow;
import 'sprites.dart';

/// Where the checkout puts things on a screen: its sheet's top, and the right end of its total's
/// line, which the total flies to; the screen's size, and the room for the system's bar at its
/// bottom. All in global px.
typedef CheckoutLayout = ({
  double sheetTop,
  Offset total,
  double width,
  double height,
  double bottom,
});

/// How long the QRIS ticket takes to drop away, in ms; with reduced motion, to fade.
const qrisGoneMs = 700;
const qrisCalmGoneMs = 300;

/// The height of the sheet's header: its title and its total.
const checkoutHeaderHeight = 70.0;

/// The checkout's layout on a portrait screen of [size] with [padding] for the system's bars.
CheckoutLayout checkoutLayout(Size size, EdgeInsets padding) {
  final sheetTop = padding.top + 64;
  return (
    sheetTop: sheetTop,
    total: Offset(size.width - 20, sheetTop + 49),
    width: size.width,
    height: size.height,
    bottom: padding.bottom,
  );
}

/// Route-scoped stage for the checkout (`checkoutWith`) and its order confirmation (`orderWith`),
/// owning a local [Engine] that is disposed automatically when the checkout route unmounts.
final class CheckoutStage {
  final bool reduced;
  final WidgetWriter _widgets = WidgetWriter();
  late final CanvasWriter<OrderThing> orderThings;

  /// The order page's sparks, for a canvas over [orderThings].
  late final SpriteWriter<Spark> orderSparks;
  late final GerakStage gerakStage;

  /// The route-scoped gerak engine owned by [gerakStage].
  Engine<Object?> get engine => gerakStage.engine;
  OrderStage? _order;

  /// The order confirmation stage, built only once an order is placed (or requested).
  OrderStage get order =>
      _order ??= OrderStage(engine: engine, reduced: reduced);

  /// The steps' pages. Their scroll drives the step bar (`scrollValue`).
  final PageController pages = PageController(keepPage: false);
  late final ScrollValue _steps;

  /// The pages' scroll progress in [0, 1], for [ScrollValueRefresh] round the [PageView].
  ScrollValue get steps => _steps;

  final GerakNode scrim = GerakNode(name: 'checkout scrim');
  final GerakNode sheet = GerakNode(name: 'checkout sheet');
  final GerakNode back = GerakNode(name: 'checkout back');
  final GerakNode title = GerakNode(name: 'checkout title');
  final GerakNode total = GerakNode(name: 'checkout total');
  final GerakNode bar = GerakNode(name: 'checkout steps');
  final GerakNode pagesNode = GerakNode(name: 'checkout pages');
  final GerakNode pill = GerakNode(name: 'step pill');
  final List<GerakNode> pills = [
    for (var i = 0; i < stepCount; i++) GerakNode(name: 'step pill $i'),
  ];
  final List<GerakNode> stepsOn = [
    for (var i = 0; i < stepCount; i++) GerakNode(name: 'step on $i'),
  ];

  /// The card as a whole, which holds still: its faces turn inside it.
  final GerakNode card = GerakNode(name: 'card');
  final GerakNode front = GerakNode(name: 'card front');
  final GerakNode rear = GerakNode(name: 'card back');
  final GerakNode pick = GerakNode(name: 'delivery pick');
  final GerakNode note = GerakNode(name: 'gift note');

  /// The delivery's choices, which the highlight is placed by, and the box round them, which
  /// glides when the gift note comes or goes.
  final List<GerakNode> choices = [
    for (final delivery in Delivery.values)
      GerakNode(name: 'delivery ${delivery.index}'),
  ];
  final GerakNode delivery = GerakNode(name: 'delivery');

  /// The ways to pay, which their highlight is placed by, side by side in the row round them, and
  /// the highlight and what the step asks for the way chosen.
  final List<GerakNode> payChoices = [
    for (final payBy in PayBy.values) GerakNode(name: 'pay ${payBy.index}'),
  ];
  final GerakNode pay = GerakNode(name: 'pay');
  final GerakNode payPick = GerakNode(name: 'pay pick');
  final GerakNode payBody = GerakNode(name: 'pay body');

  /// The QRIS ticket, the veil under it, the shutter over its code, and its tick and waiting words.
  final GerakNode qrisVeil = GerakNode(name: 'qris veil');
  final GerakNode ticket = GerakNode(name: 'qris ticket');
  final GerakNode shutter = GerakNode(name: 'qris shutter');
  final GerakNode paidMark = GerakNode(name: 'qris paid');
  final GerakNode waiting = GerakNode(name: 'qris waiting');

  /// Whether the QRIS ticket is up, or still dropping away: the screen builds it while it is.
  final ValueNotifier<bool> ticketUp = ValueNotifier(false);
  void Function()? _cancelTicketDown;

  /// Each field's node, by [Field.index].
  final List<GerakNode> fields = [
    for (var i = 0; i < fieldCount; i++) GerakNode(name: 'field $i'),
  ];

  late final MotionInputs _motion;
  late final GerakElement<Object?> _delivery;
  late final List<GerakElement<Object?>> _choices;

  /// The page's layout on the screen as it is now.
  CheckoutLayout? layout;

  /// Called with the route's number as it moves.
  void Function(double t)? onRoute;

  /// Called once the route is gone.
  VoidCallback? onGone;

  bool _open = false;
  double _route = 0;
  bool _disposed = false;

  CheckoutStage({
    required FrameClock clock,
    required this.reduced,
    required SpriteSheet sprites,
    required void Function(
      Canvas canvas,
      OrderThing thing,
      Pose pose,
      bool night,
    )
    drawOrder,
    required bool Function() isNight,
    this.onRoute,
    this.onGone,
  }) {
    orderThings = CanvasWriter<OrderThing>(
      selfFade: true,
      draw: (canvas, thing, pose) => drawOrder(canvas, thing, pose, isNight()),
    );
    orderSparks = SpriteWriter<Spark>(
      image: sprites.image,
      imageScale: SpriteSheet.scale,
      filterQuality: FilterQuality.medium,
      sprite: (spark, _) => sprites.rectOf(spark.sprite, night: isNight()),
    );
    gerakStage = GerakStage(
      clock: clock,
      writer: routeWriters<GerakNode, Object>(
        _widgets,
        routeWriters<OrderThing, Spark>(orderThings, orderSparks),
      ),
      policy: reduced ? MotionPolicy.reduced : MotionPolicy.full,
    );
    final nodes = {for (final node in _all) node.name: node};
    _steps = scrollValue(engine, pages);
    _motion = checkoutWith<Object?>(
      motionScene<Object?>(
        engine,
        (name, _) =>
            nodes[name] ??
            (throw ArgumentError('checkout stage: no node named "$name"')),
      ),
      calm: reduced,
      steps: _steps.value,
    );
    _delivery = engine.element(delivery, const {})
      ..lane('show', mode: LaneMode.add);
    engine.element(card, const {});
    // The choices only hold still, for the highlight to be placed by.
    _choices = [
      for (final choice in choices)
        engine.element(choice, const {})..lane('show', mode: LaneMode.add),
    ];
    // The ways to pay only hold still too, for theirs.
    for (final node in [pay, ...payChoices]) {
      engine.element(node, const {});
    }
  }

  List<GerakNode> get _all => [
    scrim,
    sheet,
    back,
    title,
    total,
    bar,
    pagesNode,
    pill,
    ...pills,
    ...stepsOn,
    card,
    front,
    rear,
    pick,
    note,
    ...choices,
    delivery,
    ...fields,
    ...payChoices,
    pay,
    payPick,
    payBody,
    qrisVeil,
    ticket,
    shutter,
    paidMark,
    waiting,
  ];

  /// Whether the page is open or still closing.
  bool get busy => _open;

  /// The route's number: 0 shut, 1 open.
  double get route => _route;

  /// Whether this stage and its local engine have been disposed.
  bool get disposed => _disposed;

  /// The page opens: its sheet off the screen's right edge, its total on the sack's subtotal.
  void open({CheckoutLayout? layout, Offset? from}) {
    if (layout != null) this.layout = layout;
    _open = true;
    final current = this.layout;
    if (current == null) return;
    final at = from ?? current.total;
    final away = at - current.total;
    _motion['open']!(current.width, away.dx, away.dy);
  }

  /// The order went through as [number]: start the order panel and drop any QRIS ticket.
  void placed(String number) {
    final current = layout;
    if (current != null) order.placed(number, current);
    qris(on: false);
  }

  /// The route is gone.
  void gone() {
    _open = false;
    _route = 0;
    if (!_disposed) {
      _order?.gone();
      _steps.reset();
      _motion['flip']!(0.0);
    }
    _cancelTicketDown?.call();
    _cancelTicketDown = null;
    ticketUp.value = false;
    onGone?.call();
  }

  /// The route's number, as the page route's animation plays or a finger swipes it.
  void routeTo(double t) {
    if (_disposed) return;
    // Leaving from fully open: the total goes with the sheet, not back over the fields. Both
    // agree at 1, so the switch doesn't jump.
    if (_route >= 0.999 && t < _route) _motion['leave']!(0.0);
    _route = t;
    // Set during a frame, as by the route's ticker, it is drawn in that frame.
    _motion['route']!(t);
    onRoute?.call(t);
  }

  /// The width of a step in the step bar.
  void stepWidth(double width) => _motion['size']!(width);

  /// With reduced motion, the pages fade out and in for another step.
  void turn() => _motion['turn']!(0.0);

  /// Emits a subtle selection cue when the checkout moves to another step.
  void stepChanged() => engine.cue('tick');

  /// [shaken] shake one after another, after [delay] ms.
  void shake(List<Field> shaken, {double delay = 0}) {
    if (shaken.isEmpty) return;
    engine.cue('impact');
    // With reduced motion a field with a problem only turns red and says what is wrong.
    if (reduced) return;
    for (final (i, field) in shaken.indexed) {
      _motion['shake']!(field.index.toDouble(), delay + i * shakeStaggerMs);
    }
  }

  /// The card turns to its back, for the CVV, or to its front.
  void flip({required bool toBack}) => _motion['flip']!(toBack ? 1.0 : 0.0);

  /// The delivery's highlight springs to [index]'s choice, or is put there at once with [jump].
  void pickDelivery(int index, {bool jump = false}) {
    if (!jump) engine.cue('tick');
    final first = place(choices.first, origin: delivery);
    final chosen = place(choices[index], origin: delivery);
    final offset = first == null || chosen == null
        ? index * 78.0
        : chosen.dy - first.dy;
    _motion['pick']!(offset, jump || reduced ? 1.0 : 0.0);
  }

  /// The gift note comes in or goes, and the delivery's choices below it glide to their new
  /// place: [change] is what lays them out there.
  void giftNote({required bool on, required VoidCallback change}) {
    if (reduced) {
      // No glide: what moves hides for two frames and fades in where it now is.
      change();
      _motion['note']!(on ? 3.0 : 0.0);
      for (final element in [_delivery, ..._choices]) {
        element.run(lineShow, lineFadeMs, lane: 'show');
      }
      _motion['show']!(0.0);
      return;
    }
    relayout([_delivery], change);
    _motion['note']!(on ? 1.0 : 0.0);
  }

  /// The way to pay's highlight springs to [index]'s choice, or is put there at once with [jump].
  void pickPay(int index, {bool jump = false}) {
    if (!jump) engine.cue('tick');
    final first = place(payChoices.first, origin: pay);
    final chosen = place(payChoices[index], origin: pay);
    final offset = first == null || chosen == null ? 0.0 : chosen.dx - first.dx;
    _motion['payPick']!(offset, jump || reduced ? 1.0 : 0.0);
  }

  /// What the payment step asks for comes in, for the way to pay just chosen.
  void payShown() => _motion['payShow']!(0.0);

  /// The QRIS ticket rises with its code, or drops away; the screen stops building it once it
  /// has gone.
  void qris({required bool on}) {
    _cancelTicketDown?.call();
    _cancelTicketDown = null;
    final screen = layout?.height ?? 800.0;
    if (on) {
      ticketUp.value = true;
      _motion['qris']!(1.0, screen);
      return;
    }
    if (!ticketUp.value) return;
    _motion['qris']!(0.0, screen);
    _cancelTicketDown = engine.after(
      (reduced ? qrisCalmGoneMs : qrisGoneMs).toDouble(),
      () {
        _cancelTicketDown = null;
        if (!_disposed) ticketUp.value = false;
      },
    );
  }

  /// The QRIS code was paid: its tick pops in.
  void qrisPaid() => _motion['paid']!(0.0);

  /// The gift note is there at once, as the checkout opens with gift wrap on.
  void noteShown() => _motion['note']!(2.0);

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _open = false;
    _route = 0;
    _cancelTicketDown?.call();
    _cancelTicketDown = null;
    ticketUp.dispose();
    _steps.stop();
    pages.dispose();
    _order?.dispose();
    gerakStage.dispose();
    orderThings.dispose();
    orderSparks.dispose();
    for (final node in _all) {
      node.dispose();
    }
  }
}
