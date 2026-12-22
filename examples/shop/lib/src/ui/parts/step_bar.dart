import 'package:material_ui/material_ui.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/checkout.dart';
import '../../motion/checkout_motion.dart' show stepPillInset;
import '../../motion/checkout_stage.dart';
import '../look.dart';

/// The steps' names.
const stepNames = {
  CheckoutStep.delivery: 'Delivery',
  CheckoutStep.payment: 'Payment',
  CheckoutStep.review: 'Review',
};

/// The checkout's step bar: the three steps in a row, a step done ticked, and a red highlight
/// under the step the pages show. The highlight follows the pages' scroll (`step pill`) and
/// stretches between two steps; each step's name turns light as it comes under it. A tap on a
/// step asks for it.
class StepBar extends StatelessWidget {
  final CheckoutStage stage;
  final CheckoutStep step;
  final ShopLook look;
  final bool calm;
  final ValueChanged<CheckoutStep> onTap;

  const StepBar({
    super.key,
    required this.stage,
    required this.step,
    required this.look,
    required this.calm,
    required this.onTap,
  });

  static const height = 44.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final slot = box.maxWidth / CheckoutStep.values.length;
      stage.stepWidth(slot);
      Widget pill(GerakNode node, double left) => Positioned(
        left: left,
        top: 0,
        width: slot,
        height: height,
        child: Moved(
          node: node,
          // Its pose's width stretches it, and its ends stay round.
          child: Padding(
            padding: const EdgeInsets.all(stepPillInset),
            child: MorphBox(
              node: node,
              color: look.accent,
              fallbackRadius: BorderRadius.circular(height / 2),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      Widget names({required bool light}) => Row(
        children: [
          for (final each in CheckoutStep.values)
            SizedBox(
              width: slot,
              height: height,
              child: _Name(
                step: each,
                done: each.index < step.index,
                ink: light ? look.onAccent : look.ink,
                dim: light ? look.onAccent : look.dim,
              ),
            ),
        ],
      );
      return SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: look.chip,
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),
            ),
            if (calm)
              for (final (i, node) in stage.pills.indexed) pill(node, i * slot)
            else
              pill(stage.pill, 0),
            names(light: false),
            // The names again, light, each shown as the highlight comes under it.
            Row(
              children: [
                for (final (i, node) in stage.stepsOn.indexed)
                  SizedBox(
                    width: slot,
                    height: height,
                    child: Moved(
                      node: node,
                      child: ColoredBox(
                        color: const Color(0x00000000),
                        child: _Name(
                          step: CheckoutStep.values[i],
                          done: i < step.index,
                          ink: look.onAccent,
                          dim: look.onAccent,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            // Taps, over it all.
            Row(
              children: [
                for (final each in CheckoutStep.values)
                  SizedBox(
                    width: slot,
                    height: height,
                    child: Semantics(
                      button: true,
                      selected: each == step,
                      label: 'Step ${each.index + 1}, ${stepNames[each]}',
                      excludeSemantics: true,
                      child: GestureDetector(
                        key: ValueKey<String>('step ${each.name}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onTap(each),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// A step's number, or a tick once it is done, and its name.
class _Name extends StatelessWidget {
  final CheckoutStep step;
  final bool done;
  final Color ink;
  final Color dim;

  const _Name({
    required this.step,
    required this.done,
    required this.ink,
    required this.dim,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: dim, width: 1.5),
        ),
        child: Text(
          done ? '✓' : '${step.index + 1}',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: ink,
            height: 1,
          ),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          stepNames[step]!,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.fade,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
        ),
      ),
    ],
  );
}
