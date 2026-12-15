import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/bumper_script.dart';
import '../motion/bumper_stage.dart';
import '../state/bumper_controller.dart';
import 'bumper_frame.dart';
import 'palette.dart';

/// The page: the frame scaled to fit, the scrubber under it, and a line with the beat showing, the
/// loop count and a restart button. A tap on the frame plays or pauses.
class BumperPage extends StatelessWidget {
  const BumperPage({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.read<BumperStage>();
    final controller = context.read<BumperController>();
    final state = context.watch<BumperController>().state;
    return ColoredBox(
      color: Palette.night,
      child: LayoutBuilder(
        builder: (context, box) {
          // The frame keeps its shape and fits the window, leaving room for the scrubber and the
          // status line under it. On a window too small even for those, or the empty one a desktop
          // window can have on its first frame, the whole page scales down instead of overflowing.
          final room = math.min(
            box.maxWidth - 2 * _margin,
            (box.maxHeight - _controlsHeight - 2 * _margin) *
                BumperFrame.size.aspectRatio,
          );
          final width = room
              .clamp(_minWidth, BumperFrame.size.width)
              .toDouble();
          final height = width / BumperFrame.size.aspectRatio;
          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Semantics(
                      button: true,
                      label:
                          '${Script.letters.join()}, ${Script.badge}: '
                          '${Script.tags.join(', ')}',
                      hint: state.playing ? 'Tap to pause' : 'Tap to play',
                      excludeSemantics: true,
                      child: GestureDetector(
                        onTap: controller.togglePlay,
                        child: SizedBox(
                          height: height,
                          child: const FittedBox(child: BumperFrame()),
                        ),
                      ),
                    ),
                    Scrubber(timeline: stage.timeline),
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              'Beat: ${state.beat.name}   Loops: ${state.loops}',
                              style: const TextStyle(
                                color: Palette.muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        _TextButton(
                          label: 'Restart',
                          onTap: controller.restart,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Room around the page, in logical pixels.
const double _margin = 16;

/// The height the scrubber and the status line take under the frame, with the gaps between.
const double _controlsHeight = 110;

/// The narrowest the page lays out at; anything smaller scales it down.
const double _minWidth = 240;

/// A small hand-drawn button, with no Material.
class _TextButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _TextButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(999)),
            border: Border.all(color: const Color(0x6BE8A33D)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              label,
              style: const TextStyle(
                color: Palette.badgeInk,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
