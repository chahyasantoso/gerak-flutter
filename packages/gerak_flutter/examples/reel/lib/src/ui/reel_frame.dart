import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/reel_script.dart';
import '../motion/reel_stage.dart';
import 'palette.dart';

/// The 640 x 360 frame, laid out as on the web, with every part in a [Moved] on its node.
class ReelFrame extends StatelessWidget {
  static const size = Size(640, 360);

  const ReelFrame({super.key});

  @override
  Widget build(BuildContext context) {
    final parts = context.read<ReelStage>().parts;
    return SizedBox.fromSize(
      size: size,
      child: ClipRect(
        child: ColoredBox(
          color: Palette.frame,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 110,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 4,
                  children: [
                    for (final (i, char) in Script.letters.indexed)
                      Moved(
                        node: parts.letters[i],
                        // Turns and lands on its foot, as the web's transform-origin 50% 100%.
                        alignment: Alignment.bottomCenter,
                        child: Text(char, style: _letter),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 170,
                top: 220,
                width: 300,
                height: 6,
                child: Moved(
                  node: parts.bar,
                  // Grows from its left end.
                  alignment: Alignment.centerLeft,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Palette.amber,
                      borderRadius: BorderRadius.all(Radius.circular(3)),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 470,
                top: 236,
                width: 22,
                height: 22,
                child: Moved(
                  node: parts.dot,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Palette.amber,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _letter = TextStyle(
    color: Palette.ink,
    fontSize: 88,
    height: 1,
    fontWeight: FontWeight.w700,
  );
}
