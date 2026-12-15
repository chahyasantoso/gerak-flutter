import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/bumper_script.dart';
import '../motion/bumper_parts.dart';
import '../motion/bumper_stage.dart';
import 'parts/backdrop.dart';
import 'parts/title_parts.dart';

/// The 960 x 540 frame, laid out as on the web, with every part in a [Moved] on its node. The
/// scene's node moves the whole stage; the parts move inside it.
class BumperFrame extends StatelessWidget {
  static const size = Size(960, 540);

  const BumperFrame({super.key});

  @override
  Widget build(BuildContext context) {
    final parts = context.read<BumperStage>().parts;
    return SizedBox.fromSize(
      size: size,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Backdrop(),
            Moved(
              node: parts.scene,
              child: _Stage(parts: parts),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  final BumperParts parts;

  const _Stage({required this.parts});

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned(
        left: 480 - 95,
        top: 122,
        width: 190,
        height: 30,
        child: Moved(
          node: parts.badge,
          child: const Badge(label: Script.badge),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 174,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            for (final (i, char) in Script.letters.indexed)
              Moved(
                node: parts.letters[i],
                // Turns about the letter's foot, as the web's 50% 85% origin.
                alignment: const Alignment(0, 0.7),
                child: Letter(char: char),
              ),
          ],
        ),
      ),
      Positioned(
        left: 260,
        top: 306,
        width: 440,
        height: 5,
        child: Moved(
          node: parts.bar,
          alignment: Alignment.centerLeft,
          child: const AccentBar(),
        ),
      ),
      Positioned(
        left: 260,
        top: 298,
        width: 20,
        height: 20,
        child: Moved(node: parts.dot, child: const Dot()),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 356,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 16,
          children: [
            for (final (i, tag) in Script.tags.indexed)
              Moved(
                node: parts.pills[i],
                child: Tag(label: tag),
              ),
          ],
        ),
      ),
    ],
  );
}
