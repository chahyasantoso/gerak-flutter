import 'dart:math' as math;

import 'package:gerak/moves.dart' show throwOut;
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
import 'parts/back_button.dart';
import 'parts/rolling_price.dart';
import 'parts/sack_button.dart';
import 'type.dart';

/// Where toy [id]'s picture in colourway [colourway] is, as tool/blender/thumbs.py renders it.
String thumbAsset(String id, int colourway) =>
    'assets/thumbs/$id-$colourway.png';

/// The sack's page: what is in the sack, a line for each toy in each colour and size, with its
/// picture, a stepper for how many and its price, and the subtotal. Its sheet rises over the page
/// below, which dims, and the sack grows out of the button that was tapped into the header.
///
/// The lines spring in one after another as it opens. A line taken out is thrown off the page and
/// the lines below slide up into its place (`relayout`); prices and counts roll. An empty sack
/// hangs limp, with a button to go and find a toy.
class SackScreen extends StatefulWidget {
  final HandSwipe<void> route;
  final SackSheetStage stage;

  const SackScreen({super.key, required this.route, required this.stage});

  @override
  State<SackScreen> createState() => _SackScreenState();
}

/// A line taken out, drawn where it stood while it is thrown off the page.
typedef _Ghost = ({CartLine line, Rect at, GerakNode node});

class _SackScreenState extends State<SackScreen> {
  late final ShopStage _stage;
  final Map<String, GerakNode> _nodes = {};
  final Map<String, GerakElement<Object?>> _elements = {};

  /// On the subtotal: the checkout's total flies from it.
  final GlobalKey _subtotal = GlobalKey();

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

  final Map<String, GlobalKey> _keys = {};
  final Map<String, CartLine> _lines = {};
  final List<_Ghost> _ghosts = [];
  final GlobalKey _box = GlobalKey();

  SackSheetStage get _sack => widget.stage;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _sack.onUnbag = _throw;
    final lines = context.read<ShopController>().state.cart.lines;
    for (final (i, line) in lines.indexed) {
      final element = _elementOf(line.key);
      if (!_stage.reduced) {
        element.run(lineEnter, lineFirstMs + i * lineStaggerMs);
      }
    }
  }

  @override
  void dispose() {
    if (_sack.onUnbag == _throw) _sack.onUnbag = null;
    // Each node goes as its element does.
    if (!_sack.engine.disposed) {
      for (final element in [..._elements.values]) {
        element.remove();
      }
    }
    super.dispose();
  }

  GerakElement<Object?> _elementOf(String key) => _elements.putIfAbsent(
    key,
    () => _sack.engine.element(_nodeOf(key), const {}),
  );

  GerakNode _nodeOf(String key) => _nodes.putIfAbsent(
    key,
    () => GerakNode(name: 'line $key', onRemoved: _gone),
  );

  void _gone(GerakNode node) {
    _nodes.removeWhere((_, n) => identical(n, node));
    if (mounted) {
      setState(() => _ghosts.removeWhere((g) => identical(g.node, node)));
    }
    node.dispose();
  }

  /// Line [key] was taken out: a twin of it, drawn where it stood, is thrown off the page, and the
  /// lines below slide up into its place as the list lays out without it.
  void _throw(String key, int index) {
    final element = _elements.remove(key);
    final node = _nodes[key];
    final line = _lines[key];
    final box = _keys.remove(key)?.currentContext?.findRenderObject();
    final page = _box.currentContext?.findRenderObject();
    if (element == null || node == null) return;
    final rest = [..._elements.values];
    if (line != null &&
        box is RenderBox &&
        page is RenderBox &&
        box.hasSize &&
        page.hasSize) {
      final at = page.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
      // The twin starts as the line shows now, mid-slide or not.
      final ghost = GerakNode(name: 'thrown $key', onRemoved: _gone);
      final thrown = _sack.engine.element(ghost, Pose.of(node.pose));
      if (_stage.reduced) {
        thrown.removeWith(lineFade, lineFadeMs);
      } else {
        thrown.removeWith(throwOut, lineThrow);
      }
      setState(() => _ghosts.add((line: line, at: at, node: ghost)));
    }
    element.remove();
    // The list lays out without the line when the controller tells it, before the next frame:
    // the lines below slide up into its place, or with reduced motion fade in there.
    if (_stage.reduced) {
      for (final below in [..._elements.keys].skip(index)) {
        _elements[below]!.run(lineShow, lineFadeMs);
      }
    } else {
      relayout(
        rest,
        () {},
        spring: GerakMotion.standardDefaults.spatial.normal,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final shop = context.read<ShopController>();
    final cart = context.select<ShopController, Cart>((c) => c.state.cart);
    final media = MediaQuery.of(context);
    final layout = sackLayout(media.size, media.padding);
    _lines
      ..clear()
      ..addEntries(cart.lines.map((line) => MapEntry(line.key, line)));
    final count = cart.count;
    return GerakStageScope(
      stage: _sack.gerakStage,
      child: Stack(
        key: _box,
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
          Positioned(
            left: 0,
            right: 0,
            top: layout.sheetTop,
            bottom: 0,
            child: Moved(
              node: _sack.sheet,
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
                      _header(look, count),
                      Expanded(
                        child: cart.isEmpty
                            ? _Empty(look: look, onFind: shop.closeSack)
                            : _list(look, shop, cart),
                      ),
                      _Footer(
                        look: look,
                        subtotal: cart.subtotal,
                        bottom: math.max(media.padding.bottom, 12),
                        subtotalKey: _subtotal,
                        onCheckout: cart.isEmpty ? null : () => _checkout(shop),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // The big sack in the header, which grows out of the button that was tapped.
          Positioned(
            left: layout.header.dx - sackHeaderSize / 2,
            top: layout.header.dy - sackHeaderSize / 2,
            child: IgnorePointer(
              child: Moved(
                node: _sack.header,
                child: Sack(full: count > 0, size: sackHeaderSize),
              ),
            ),
          ),
          Positioned(
            left: 16,
            top: media.padding.top + 8,
            child: Moved(
              node: _sack.back,
              child: PageBackButton(
                label: 'Close the sack',
                buttonKey: const ValueKey<String>('sack back'),
                onTap: shop.closeSack,
              ),
            ),
          ),
          EdgeSwipe(
            route: widget.route,
            stripKey: const ValueKey<String>('sack edge'),
          ),
          for (final ghost in _ghosts)
            Positioned.fromRect(
              rect: ghost.at,
              child: IgnorePointer(
                child: Moved(
                  node: ghost.node,
                  child: _LineTile(line: ghost.line, look: look),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(ShopLook look, int count) => SizedBox(
    height: 18 + sackHeaderSize + 14,
    child: Padding(
      padding: const EdgeInsets.only(left: 20 + sackHeaderSize + 14, top: 30),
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
  );

  Widget _list(ShopLook look, ShopController shop, Cart cart) =>
      SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          children: [
            for (final line in cart.lines)
              Padding(
                key: ValueKey<String>('line ${line.key}'),
                padding: const EdgeInsets.only(bottom: 12),
                child: Moved(
                  key: _keys.putIfAbsent(line.key, GlobalKey.new),
                  node: _nodeOf(line.key),
                  child: _LineTile(
                    line: line,
                    look: look,
                    onQuantity: (q) => shop.chooseQuantity(line.key, q),
                    onRemove: () => shop.removeLine(line.key),
                  ),
                ),
              ),
          ],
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
        padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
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
                  Text(
                    toy.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: nameStyle(look.ink, size: 17),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${colourway.name} · ${size.name}',
                    style: TextStyle(fontSize: 13, color: look.dim),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _Stepper(
                        lineKey: line.key,
                        quantity: line.quantity,
                        look: look,
                        onChanged: onQuantity,
                      ),
                      const Spacer(),
                      RollingPrice(
                        formatPrice(line.total),
                        style: moneyStyle(look.ink),
                        name: 'line ${line.key}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _RemoveButton(
              lineKey: line.key,
              name: toy.name,
              look: look,
              onTap: onRemove,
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
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: look.chip,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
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
        width: 36,
        height: 36,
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

/// Takes a line out: a small cross.
class _RemoveButton extends StatelessWidget {
  final String lineKey;
  final String name;
  final ShopLook look;
  final VoidCallback? onTap;

  const _RemoveButton({
    required this.lineKey,
    required this.name,
    required this.look,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Take the $name out',
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey<String>('remove $lineKey'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 36,
        child: CustomPaint(painter: _CrossPainter(look.dim)),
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
      padding: const EdgeInsets.symmetric(horizontal: 32),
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

/// The sack's subtotal, rolling as it changes, and checkout, which comes in the next milestone.
/// The subtotal stands at the right, so a digit more grows it to the left and its other digits
/// stay put.
class _Footer extends StatelessWidget {
  final ShopLook look;
  final int subtotal;
  final double bottom;

  /// On the subtotal, for where the checkout's total flies from.
  final GlobalKey subtotalKey;

  /// Opens the checkout; null while the sack is empty.
  final VoidCallback? onCheckout;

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
              disabledBackgroundColor: look.accent.withValues(alpha: 0.4),
              disabledForegroundColor: look.onAccent,
            ),
            child: const Text('Checkout'),
          ),
        ],
      ),
    ),
  );
}
