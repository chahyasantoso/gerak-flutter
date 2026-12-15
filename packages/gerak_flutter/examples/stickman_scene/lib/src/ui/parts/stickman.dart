import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../motion/scene_parts.dart';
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

/// The stickman, built from nested limbs that each turn about their own joint, as the scene's
/// nodes pose them. Its top left is where the hip's box sits with no pose, so the rig's x and y
/// move the hip.
class Stickman extends StatelessWidget {
  final StickmanParts parts;

  const Stickman({super.key, required this.parts});

  @override
  Widget build(BuildContext context) {
    const hip = RigBox.hip;
    return Moved(
      node: parts.rig,
      alignment: RigBox.alignment,
      child: SizedBox.fromSize(
        size: RigBox.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            _Limb(
              node: parts.backThigh,
              left: hip.dx,
              top: hip.dy,
              length: 30,
              back: true,
              children: [
                _Limb(
                  node: parts.backShin,
                  left: 3,
                  top: 26,
                  length: 30,
                  back: true,
                ),
              ],
            ),
            _Limb(
              node: parts.torso,
              left: hip.dx,
              top: hip.dy - 40,
              length: 44,
              pivot: 41,
              children: [
                _Limb(
                  node: parts.backUpperArm,
                  left: 3,
                  top: 6,
                  length: 24,
                  back: true,
                  children: [
                    _Limb(
                      node: parts.backForearm,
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
                    node: parts.head,
                    alignment: Alignment.bottomCenter,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Palette.chalk,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: Color(0x59F8FAFC), blurRadius: 14),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: -17,
                  top: 2,
                  width: 22,
                  height: 5,
                  child: Moved(
                    node: parts.scarf,
                    alignment: const Alignment(19 / 22 * 2 - 1, 0),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Palette.amber,
                        borderRadius: BorderRadius.all(Radius.circular(999)),
                      ),
                    ),
                  ),
                ),
                _Limb(
                  node: parts.frontUpperArm,
                  left: 3,
                  top: 6,
                  length: 24,
                  children: [
                    _Limb(
                      node: parts.frontForearm,
                      left: 3,
                      top: 20,
                      length: 22,
                    ),
                  ],
                ),
              ],
            ),
            _Limb(
              node: parts.frontThigh,
              left: hip.dx,
              top: hip.dy,
              length: 30,
              children: [
                _Limb(node: parts.frontShin, left: 3, top: 26, length: 30),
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
  final GerakNode node;
  final double left;
  final double top;
  final double length;
  final double pivot;
  final bool back;
  final List<Widget> children;

  const _Limb({
    required this.node,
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
      node: node,
      alignment: Alignment(0, pivot / length * 2 - 1),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: back ? 0.72 : 1,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.chalk,
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  boxShadow: [
                    BoxShadow(color: Color(0x40F8FAFC), blurRadius: 10),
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
