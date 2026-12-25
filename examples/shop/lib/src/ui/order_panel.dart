import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/checkout.dart';
import '../motion/order_motion.dart';
import '../motion/order_stage.dart';
import '../motion/sprites.dart' show Spark;
import 'look.dart';
import 'type.dart';

/// The order page: it covers the checkout's sheet below its header once the order goes through.
/// "Merry Christmas!" drops in letter by letter and swings, the order number rolls into its slots,
/// sparks fly up from where Place order was, and Santa's sleigh swoops down for the sack of toys
/// (`orderWith`). "Back to the shop" empties the sack and closes every page.
class OrderPanel extends StatelessWidget {
  final OrderStage stage;

  /// The canvas writer the sparks, the sack and the sleigh are drawn with.
  final CanvasWriter<OrderThing> things;

  /// The sparks that fly up over them.
  final CanvasWriter<Spark> sparks;

  final Checkout checkout;

  /// How many toys were ordered.
  final int count;

  /// The room for the system's bar below the page.
  final double bottom;

  final ShopLook look;
  final VoidCallback onHome;

  const OrderPanel({
    super.key,
    required this.stage,
    required this.things,
    required this.sparks,
    required this.checkout,
    required this.count,
    required this.bottom,
    required this.look,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final number = stage.number;
    final delivery = checkout.form.delivery;
    final toys = count == 1 ? 'Your toy is' : 'Your $count toys are';
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = orderLayout(
          constraints.maxWidth,
          constraints.maxHeight,
          bottom,
        );
        return Moved(
          node: stage.panel,
          child: Material(
            color: look.page,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: layout.title,
                  left: 16,
                  right: 16,
                  height: orderTitleHeight,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SplitText(
                        stage.title,
                        maxLines: 1,
                        // Each letter swings on its top, like an ornament.
                        pieceAlignment: Alignment.topCenter,
                        // Set as the masthead is: Fraunces, bold and tight.
                        style: TextStyle(
                          fontFamily: serif,
                          fontSize: 38,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1.3,
                          color: look.accent,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: layout.label,
                  left: 16,
                  right: 16,
                  child: Moved(
                    node: stage.label,
                    child: Label(
                      'Your order number',
                      colour: look.dim,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                if (number != null)
                  Positioned(
                    top: layout.number,
                    left: 16,
                    right: 16,
                    height: orderNumberHeight,
                    // The characters roll down into their slots from above the row.
                    child: ClipRect(
                      child: Center(
                        child: SplitText(
                          number,
                          key: const ValueKey<String>('order number'),
                          maxLines: 1,
                          style: moneyStyle(
                            look.ink,
                            size: 25,
                          ).copyWith(height: 1.25, letterSpacing: 1.5),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: layout.note,
                  left: 24,
                  right: 24,
                  child: Moved(
                    node: stage.note,
                    child: Text(
                      '$toys on the way by ${delivery.title.toLowerCase()}.\n'
                      '${delivery.when}.',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: lineStyle(look.subtitle, size: 15),
                    ),
                  ),
                ),
                // The sack and the sleigh, which flies in from above the sheet, and the sparks over them.
                Positioned.fill(
                  child: IgnorePointer(child: GerakCanvas(writer: things)),
                ),
                Positioned.fill(child: GerakCanvas(writer: sparks)),
                Positioned(
                  left: 20,
                  right: 20,
                  top: layout.button,
                  height: orderButtonHeight,
                  child: Moved(
                    node: stage.home,
                    child: FilledButton(
                      key: const ValueKey<String>('back to the shop'),
                      style: FilledButton.styleFrom(
                        backgroundColor: look.accent,
                        foregroundColor: look.onAccent,
                      ),
                      onPressed: onHome,
                      child: const Text('Back to the shop'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
