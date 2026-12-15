import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../motion/story_stage.dart';
import '../palette.dart';

/// The stickman's box: 68 by 145 px, with the hip, where everything turns, at (34, 82).
abstract final class RigBox {
  static const size = Size(68, 145);
  static const hip = Offset(34, 82);

  /// The hip as an alignment in the box, for the transform's origin.
  static final alignment = Alignment(
    hip.dx / size.width * 2 - 1,
    hip.dy / size.height * 2 - 1,
  );
}

/// The stickman, built from nested limbs that each turn about their own joint, as gerak's parts
/// pose them. Its top left is where the hip's box sits with no pose.
class Stickman extends StatelessWidget {
  final StoryStage stage;

  const Stickman({super.key, required this.stage});

  @override
  Widget build(BuildContext context) {
    const hip = RigBox.hip;
    return Moved(
      node: stage.rig.node,
      alignment: RigBox.alignment,
      child: SizedBox.fromSize(
        size: RigBox.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            _Limb(
              part: stage.backThigh,
              left: hip.dx,
              top: hip.dy,
              length: 30,
              back: true,
              children: [
                _Limb(
                  part: stage.backShin,
                  left: 3,
                  top: 26,
                  length: 30,
                  back: true,
                ),
              ],
            ),
            _Limb(
              part: stage.torso,
              left: hip.dx,
              top: hip.dy - 40,
              length: 44,
              pivot: 41,
              children: [
                _Limb(
                  part: stage.backUpperArm,
                  left: 3,
                  top: 6,
                  length: 24,
                  back: true,
                  children: [
                    _Limb(
                      part: stage.backForearm,
                      left: 3,
                      top: 20,
                      length: 22,
                      back: true,
                    ),
                  ],
                ),
                Positioned(
                  left: -9,
                  top: -26,
                  width: 24,
                  height: 24,
                  child: Moved(
                    node: stage.head.node,
                    alignment: Alignment.bottomCenter,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Palette.chalk,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: Color(0x59F8FAFC), blurRadius: 16),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: -19,
                  top: 2,
                  width: 24,
                  height: 5,
                  child: Moved(
                    node: stage.scarf.node,
                    alignment: const Alignment(21 / 24 * 2 - 1, 0),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Palette.amber,
                        borderRadius: BorderRadius.all(Radius.circular(999)),
                      ),
                    ),
                  ),
                ),
                _Limb(
                  part: stage.frontUpperArm,
                  left: 3,
                  top: 6,
                  length: 24,
                  children: [
                    _Limb(
                      part: stage.frontForearm,
                      left: 3,
                      top: 20,
                      length: 22,
                    ),
                  ],
                ),
              ],
            ),
            _Limb(
              part: stage.frontThigh,
              left: hip.dx,
              top: hip.dy,
              length: 30,
              children: [
                _Limb(part: stage.frontShin, left: 3, top: 26, length: 30),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A limb 6 px wide whose top centre sits at ([left], [top]) in its parent, turning about a point
/// [pivot] px down its middle, with the limbs it carries inside it.
class _Limb extends StatelessWidget {
  final Part part;
  final double left;
  final double top;
  final double length;
  final double pivot;
  final bool back;
  final List<Widget> children;

  const _Limb({
    required this.part,
    required this.left,
    required this.top,
    required this.length,
    this.pivot = 3,
    this.back = false,
    this.children = const [],
  });

  @override
  Widget build(BuildContext context) => Positioned(
    left: left - 3,
    top: top,
    width: 6,
    height: length,
    child: Moved(
      node: part.node,
      alignment: Alignment(0, pivot / length * 2 - 1),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: back ? 0.7 : 1,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.chalk,
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  boxShadow: [
                    BoxShadow(color: Color(0x40F8FAFC), blurRadius: 12),
                  ],
                ),
              ),
            ),
          ),
          ...children,
        ],
      ),
    ),
  );
}
