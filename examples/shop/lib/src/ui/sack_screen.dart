import 'dart:math' as math;

import 'package:gerak/moves.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/cart.dart';
import '../domain/catalogue.dart';
import '../motion/sack_motion.dart';
import '../motion/sack_stage.dart';
import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'look.dart';
import 'parts/rolling_price.dart';
import 'parts/sack_button.dart';
import 'parts/sheet_scroll.dart';
import 'type.dart';

/// Where toy [id]'s picture in colourway [colourway] is, as tool/blender/thumbs.py renders it.
String thumbAsset(String id, int colourway) =>
    'assets/thumbs/$id-$colourway.png';

/// The sack: a sheet as tall as what is in it, a line for each toy in each colour and size, with
/// its picture, a stepper for how many and its price, and the subtotal. It rises over the page
/// below, which dims, and the sack grows out of the button that was tapped into the header. Pulled
/// or flicked down, by its header or from the top of its list, it closes.
///
/// The lines spring in one after another as it opens (`GerakPresence`). A line is taken out with
/// its cross, which throws it off the page, or swiped aside; the lines below slide up into its
/// place, the sheet shrinks with them, and "Undo" puts it back. An empty sack hangs limp, with a
/// button to go and find a toy.
class SackScreen extends StatefulWidget {
  final HandSwipe<void> route;
  final SackSheetStage stage;

  const SackScreen({super.key, required this.route, required this.stage});

  @override
  State<SackScreen> createState() => _SackScreenState();
}

/// The height of the sheet's header: its handle, its sack and its title.
const _headerHeight = 18 + sackHeaderSize + 14;

/// What the list shows when the sack is empty, in place of its lines.
const _nothing = 'nothing';

class _SackScreenState extends State<SackScreen> {
  late final ShopStage _stage;
  late final SheetScrollController _scroll;

  /// On the subtotal: the checkout's total flies from it.
  final GlobalKey _subtotal = GlobalKey();

  /// How tall the list and what stands under it are, in px.
  double? _listHeight, _footHeight;

  /// The speed the line being taken out was swiped aside at; null when its cross was tapped.
  double? _aside;

  /// Whether the sheet is opening, so its lines come in after it.
  bool _opening = true;

  SackSheetStage get _sack => widget.stage;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _sack.onPulledShut = context.read<ShopController>().closeSack;
    _scroll = SheetScrollController(
      pull: _sack.pull,
      pulled: () => _sack.pulled,
      letGo: _sack.letGo,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _opening = false);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Opens the checkout, its total flying from the right end of the subtotal's line.
  void _checkout(ShopController shop) {
    final box = _subtotal.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      _stage.checkoutFrom = box.localToGlobal(
        box.size.centerRight(Offset.zero),
      );
    }
    shop.openCheckout();
  }

  /// The sheet is as tall as its header, its list and what stands under it.
  void _fit() {
    final list = _listHeight, foot = _footHeight;
    if (!mounted || list == null || foot == null) return;
    _sack.fit(_headerHeight + list + foot);
  }

  /// Line [key] was swiped aside at [speed] px a second: it goes on out that way.
  void _swipedOut(ShopController shop, String key, double speed) {
    _aside = speed;
    shop.removeLine(key);
  }

  void _enter(GerakElement<Object?> element, PresenceCue cue) {
    if (cue.calm) {
      if (!_opening) element.run(lineShow, lineFadeMs);
    } else {
      element.run(lineEnter, _opening ? lineFirstMs + cue.stagger : 0.0);
    }
  }

  void _exit(GerakElement<Object?> element, PresenceCue cue) {
    final wasEmpty = element.gerakNode.name == 'line $_nothing';
    final aside = _aside;
    _aside = null;
    if (cue.calm || wasEmpty) {
      element.removeWith(lineFade, lineFadeMs);
    } else if (aside != null) {
      element.removeWith(throwOut, lineAside(aside));
    } else {
      element.removeWith(throwOut, lineThrow);
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final shop = context.read<ShopController>();
    final cart = context.select<ShopController, Cart>((c) => c.state.cart);
    final takenOut = context.select<ShopController, CartLine?>(
      (c) => c.state.takenOut?.line,
    );
    final media = MediaQuery.of(context);
    final layout = sackLayout(media.size, media.padding);
    return GerakStageScope(
      stage: _sack.gerakStage,
      child: Stack(
        children: [
          // The page below dims; a tap on it closes the sack.
          Positioned.fill(
            child: Moved(
              node: _sack.scrim,
              selfFade: true,
              builder: (context, _, _) {
                final alpha = _sack.scrim.opacity;
                final base = look.night
                    ? const Color(0x99050818)
                    : const Color(0x662B2A33);
                return GestureDetector(
                  key: const ValueKey<String>('sack scrim'),
                  behavior: HitTestBehavior.opaque,
                  onTap: shop.closeSack,
                  child: alpha <= 0
                      ? const SizedBox.expand()
                      : ColoredBox(
                          color: base.withValues(alpha: base.a * alpha),
                        ),
                );
              },
            ),
          ),
          ValueListenableBuilder<double>(
            valueListenable: _sack.height,
            builder: (context, height, child) => Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: height,
              child: child!,
            ),
            child: Moved(
              node: _sack.sheet,
              child: _sheet(look, shop, cart, takenOut, layout, media),
            ),
          ),
          EdgeSwipe(
            route: widget.route,
            stripKey: const ValueKey<String>('sack edge'),
          ),
        ],
      ),
    );
  }

  Widget _sheet(
    ShopLook look,
    ShopController shop,
    Cart cart,
    CartLine? takenOut,
    SackLayout layout,
    MediaQueryData media,
  ) {
    final bottom = math.max(media.padding.bottom, 12.0);
    return GestureDetector(
      key: const ValueKey<String>('sack sheet'),
      behavior: HitTestBehavior.opaque,
      // The close button is for a reader; without this the words would run into one.
      excludeFromSemantics: true,
      onVerticalDragUpdate: (d) => _sack.pull(d.delta.dy),
      onVerticalDragEnd: (d) => _sack.letGo(d.velocity.pixelsPerSecond.dy),
      onVerticalDragCancel: () => _sack.letGo(0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: look.page,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: look.shadow,
                      blurRadius: 20,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(look, shop, cart.count),
                    Expanded(child: _list(look, shop, cart, layout)),
                    MeasuredHeight(
                      onHeight: (px) {
                        _footHeight = px;
                        _fit();
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (takenOut != null)
                            _UndoBar(
                              name: takenOut.toy.name,
                              look: look,
                              onUndo: shop.restoreLine,
                            ),
                          if (cart.isEmpty)
                            SizedBox(height: bottom)
                          else
                            _Footer(
                              look: look,
                              subtotal: cart.subtotal,
                              bottom: bottom,
                              subtotalKey: _subtotal,
                              onCheckout: () => _checkout(shop),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // The big sack in the header, which grows out of the button that was tapped.
          Positioned(
            left: layout.header - sackHeaderSize / 2,
            top: sackHeaderMiddle - sackHeaderSize / 2,
            child: IgnorePointer(
              child: Moved(
                node: _sack.header,
                child: Sack(full: cart.count > 0, size: sackHeaderSize),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(ShopLook look, ShopController shop, int count) => SizedBox(
    height: _headerHeight,
    child: Stack(
      children: [
        // The handle: the sheet is pulled down by it.
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: look.dim.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
              child: const SizedBox(width: 36, height: 4),
            ),
          ),
        ),
        Positioned(
          left: 20 + sackHeaderSize + 14,
          right: 12 + 48,
          top: 30,
          child: Moved(
            node: _sack.title,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your sack', style: titleStyle(look.ink)),
                const SizedBox(height: 4),
                // The count swaps letter by letter as toys go in and out; the header's own motion
                // brings the first one in.
                SwapText(
                  count == 0
                      ? 'Nothing in it yet'
                      : '$count ${count == 1 ? 'toy' : 'toys'} for Christmas',
                  key: const ValueKey<String>('sack toys'),
                  enter: false,
                  textAlign: TextAlign.start,
                  name: 'sack count',
                  style: lineStyle(look.subtitle),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          right: 10,
          top: 18,
          child: Moved(
            node: _sack.back,
            child: _CrossButton(
              key: const ValueKey<String>('sack back'),
              label: 'Close the sack',
              ink: look.ink,
              onTap: shop.closeSack,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _list(
    ShopLook look,
    ShopController shop,
    Cart cart,
    SackLayout layout,
  ) {
    // While all of it fits, a line thrown out flies over the header and the footer.
    final list = _listHeight, foot = _footHeight;
    final fits =
        list != null &&
        foot != null &&
        _headerHeight + list + foot <= layout.height - layout.sheetTop;
    return SingleChildScrollView(
      key: const ValueKey<String>('sack list'),
      controller: _scroll,
      clipBehavior: fits ? Clip.none : Clip.hardEdge,
      physics: const ClampingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: MeasuredHeight(
        onHeight: (px) {
          final before = _listHeight;
          _listHeight = px + 8;
          _fit();
          if (mounted && before != _listHeight) setState(() {});
        },
        child: GerakPresence<Object>(
          name: 'line',
          items: cart.isEmpty ? const [_nothing] : cart.lines,
          itemKey: (item) => item is CartLine ? item.key : _nothing,
          animateInitial: true,
          staggerMs: lineStaggerMs,
          enterRest: (_) => const {},
          enter: _enter,
          exit: _exit,
          relayoutSpring: sackSizeSpring,
          layout: (children) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
          builder: (context, item, _) =>
              _item(look, shop, item, leaving: false),
          leavingBuilder: (context, item, _) =>
              _item(look, shop, item, leaving: true),
        ),
      ),
    );
  }

  Widget _item(
    ShopLook look,
    ShopController shop,
    Object item, {
    required bool leaving,
  }) {
    if (item is! CartLine) return _Empty(look: look, onFind: shop.closeSack);
    return Padding(
      key: ValueKey<String>('line ${item.key}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: _SwipeLine(
        lineKey: item.key,
        engine: _sack.engine,
        look: look,
        onOut: leaving ? null : (speed) => _swipedOut(shop, item.key, speed),
        child: _LineTile(
          line: item,
          look: look,
          onQuantity: leaving ? null : (q) => shop.chooseQuantity(item.key, q),
          onRemove: leaving ? null : () => shop.removeLine(item.key),
        ),
      ),
    );
  }
}

/// A line that can be swiped aside to the left: pulled far enough or flicked, it calls [onOut] with
/// the finger's speed; let go short, it springs back. What it does shows under it.
class _SwipeLine extends StatefulWidget {
  final String lineKey;
  final Engine<Object?> engine;
  final ShopLook look;

  /// Null once the line is on its way out.
  final ValueChanged<double>? onOut;
  final Widget child;

  const _SwipeLine({
    required this.lineKey,
    required this.engine,
    required this.look,
    required this.onOut,
    required this.child,
  });

  @override
  State<_SwipeLine> createState() => _SwipeLineState();
}

class _SwipeLineState extends State<_SwipeLine> with GerakOwner<_SwipeLine> {
  /// How far the line is pulled aside, in px: 0 or less.
  late final Value _aside = widget.engine.value(0, max: 0);
  late final GerakElement<Object?> _row = own(
    widget.engine,
    const {},
    name: 'swipe ${widget.lineKey}',
  )..run(onValue, (double x) => pose(x: x), time: _aside);
  late final GerakElement<Object?> _under =
      own(widget.engine, const {'opacity': 0}, name: 'under ${widget.lineKey}')
        ..run(
          onValue,
          (double x) => pose(opacity: (-x / 48).clamp(0, 1).toDouble()),
          time: _aside,
        );

  void _letGo(double speed) {
    final out = widget.onOut;
    if (out == null) return;
    if (speed < lineAsideFling &&
        swipedAside(
          _aside.current,
          speed,
          distance: lineAsideAt,
          fling: lineAsideFling,
          right: false,
        )) {
      _under.easeTo({'opacity': 0}, ms: 120);
      out(speed);
    } else {
      _aside.flingTo(points: const [0], speed: speed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    return SwipeAside(
      onMove: widget.onOut == null
          ? null
          : (dx) => _aside.set(_aside.current + dx),
      onLetGo: _letGo,
      under: Moved(
        node: _under.gerakNode,
        child: ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: look.accent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 20),
                child: Text(
                  'Take out',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: look.onAccent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      child: Moved(node: _row.gerakNode, child: widget.child),
    );
  }
}

/// What was taken out last, and a button to put it back.
class _UndoBar extends StatelessWidget {
  final String name;
  final ShopLook look;
  final VoidCallback onUndo;

  const _UndoBar({
    required this.name,
    required this.look,
    required this.onUndo,
  });

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: look.chip,
    child: Padding(
      padding: const EdgeInsets.only(left: 20, right: 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                '$name taken out',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, color: look.ink),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Put the $name back',
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey<String>('undo'),
              behavior: HitTestBehavior.opaque,
              onTap: onUndo,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 15,
                ),
                child: Text(
                  'Undo',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: look.subtitle,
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

/// One line of the sack: the toy's picture, its name, colour and size, a stepper and its price.
/// With no callbacks it only shows, as a line being thrown out does.
class _LineTile extends StatelessWidget {
  final CartLine line;
  final ShopLook look;
  final ValueChanged<int>? onQuantity;
  final VoidCallback? onRemove;

  const _LineTile({
    required this.line,
    required this.look,
    this.onQuantity,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final toy = line.toy;
    final colourway = toy.colourways[line.colourway];
    final size = toy.sizes[line.size];
    final onQuantity = this.onQuantity;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: look.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: look.line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 4, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: look.chip,
                child: Image.asset(
                  thumbAsset(toy.id, line.colourway),
                  width: 72,
                  height: 72,
                  cacheWidth: (72 * MediaQuery.devicePixelRatioOf(context))
                      .round(),
                  cacheHeight: (72 * MediaQuery.devicePixelRatioOf(context))
                      .round(),
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => SizedBox.square(
                    dimension: 72,
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xFF000000 | colourway.rgb),
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: 28),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              toy.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: nameStyle(look.ink, size: 17),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${colourway.name} · ${size.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: look.dim),
                            ),
                          ],
                        ),
                      ),
                      _CrossButton(
                        key: ValueKey<String>('remove ${line.key}'),
                        label: 'Take the ${toy.name} out',
                        ink: look.dim,
                        onTap: onRemove,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      _Stepper(
                        lineKey: line.key,
                        quantity: line.quantity,
                        look: look,
                        onChanged: onQuantity,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: RollingPrice(
                              formatPrice(line.total),
                              style: moneyStyle(look.ink),
                              name: 'line ${line.key}',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How many of a line: one fewer, the count, one more. One fewer than one takes the line out.
class _Stepper extends StatelessWidget {
  final String lineKey;
  final int quantity;
  final ShopLook look;
  final ValueChanged<int>? onChanged;

  const _Stepper({
    required this.lineKey,
    required this.quantity,
    required this.look,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Semantics(
      label: 'How many',
      value: '$quantity',
      // The buttons reach past the pill they stand in, to be big enough for a finger.
      child: Stack(
        children: [
          Positioned.fill(
            top: 6,
            bottom: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: look.chip,
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StepButton(
                key: ValueKey<String>('fewer $lineKey'),
                label: quantity == 1 ? 'Take it out' : 'One fewer',
                minus: true,
                look: look,
                onTap: onChanged == null ? null : () => onChanged(quantity - 1),
              ),
              SizedBox(
                width: 24,
                child: Center(
                  child: ExcludeSemantics(
                    child: RollingPrice(
                      '$quantity',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: look.ink,
                      ),
                      name: 'quantity $lineKey',
                    ),
                  ),
                ),
              ),
              _StepButton(
                key: ValueKey<String>('more $lineKey'),
                label: 'One more',
                minus: false,
                look: look,
                onTap: onChanged == null || quantity >= maxQuantity
                    ? null
                    : () => onChanged(quantity + 1),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final String label;
  final bool minus;
  final ShopLook look;
  final VoidCallback? onTap;

  const _StepButton({
    super.key,
    required this.label,
    required this.minus,
    required this.look,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 48,
        child: CustomPaint(
          painter: _SignPainter(
            minus: minus,
            ink: onTap == null ? look.dim.withValues(alpha: 0.5) : look.ink,
          ),
        ),
      ),
    ),
  );
}

/// A plus or a minus.
class _SignPainter extends CustomPainter {
  final bool minus;
  final Color ink;

  const _SignPainter({required this.minus, required this.ink});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final stroke = Paint()
      ..color = ink
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c - const Offset(6, 0), c + const Offset(6, 0), stroke);
    if (!minus) {
      canvas.drawLine(c - const Offset(0, 6), c + const Offset(0, 6), stroke);
    }
  }

  @override
  bool shouldRepaint(_SignPainter old) => old.minus != minus || old.ink != ink;
}

/// A small cross: takes a line out, or closes the sheet.
class _CrossButton extends StatelessWidget {
  final String label;
  final Color ink;
  final VoidCallback? onTap;

  const _CrossButton({
    super.key,
    required this.label,
    required this.ink,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 48,
        child: CustomPaint(painter: _CrossPainter(ink)),
      ),
    ),
  );
}

class _CrossPainter extends CustomPainter {
  final Color ink;

  const _CrossPainter(this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final stroke = Paint()
      ..color = ink
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(c - const Offset(5, 5), c + const Offset(5, 5), stroke)
      ..drawLine(c + const Offset(-5, 5), c + const Offset(5, -5), stroke);
  }

  @override
  bool shouldRepaint(_CrossPainter old) => old.ink != ink;
}

/// The empty sack: a word, and a button back to the toys.
class _Empty extends StatelessWidget {
  final ShopLook look;
  final VoidCallback onFind;

  const _Empty({required this.look, required this.onFind});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Your sack is empty', style: titleStyle(look.ink, size: 22)),
          const SizedBox(height: 6),
          Text(
            'Every toy in the shop fits in it.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: look.dim),
          ),
          const SizedBox(height: 20),
          Semantics(
            button: true,
            label: 'Find a toy',
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey<String>('find a toy'),
              behavior: HitTestBehavior.opaque,
              onTap: onFind,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: look.accent,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 14,
                  ),
                  child: Text(
                    'Find a toy',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: look.onAccent,
                    ),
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

/// The sack's subtotal, rolling as it changes, and checkout.
/// The subtotal stands at the right, so a digit more grows it to the left and its other digits
/// stay put.
class _Footer extends StatelessWidget {
  final ShopLook look;
  final int subtotal;
  final double bottom;

  /// On the subtotal, for where the checkout's total flies from.
  final GlobalKey subtotalKey;

  /// Opens the checkout.
  final VoidCallback onCheckout;

  const _Footer({
    required this.look,
    required this.subtotal,
    required this.bottom,
    required this.subtotalKey,
    required this.onCheckout,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: look.page,
      border: Border(top: BorderSide(color: look.line)),
    ),
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Label('Subtotal', colour: look.dim),
              const Spacer(),
              KeyedSubtree(
                key: subtotalKey,
                child: RollingPrice(
                  key: const ValueKey<String>('subtotal'),
                  formatPrice(subtotal),
                  style: totalStyle(look.ink),
                  name: 'subtotal',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton(
            key: const ValueKey<String>('checkout'),
            onPressed: onCheckout,
            style: FilledButton.styleFrom(
              backgroundColor: look.accent,
              foregroundColor: look.onAccent,
            ),
            child: const Text('Checkout'),
          ),
        ],
      ),
    ),
  );
}
