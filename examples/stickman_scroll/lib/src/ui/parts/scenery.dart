import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/story_poses.dart';
import '../../motion/story_stage.dart';
import '../palette.dart';
import 'stickman.dart';

/// Everything behind the chapters: the night and its grid, the portal, the golden horizon and its
/// sun, the ground, the ribbon and its comet, the companion and the stickman. Takes no taps.
class Scenery extends StatelessWidget {
  final StoryStage stage;
  final StoryFrame frame;

  const Scenery({super.key, required this.stage, required this.frame});

  @override
  Widget build(BuildContext context) {
    final w = frame.width;
    final h = frame.height;
    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          const Positioned.fill(child: _Night()),
          Positioned(
            left: -80,
            top: -80,
            right: -80,
            bottom: -80,
            child: Moved(
              node: stage.grid.node,
              child: const CustomPaint(painter: _GridPainter()),
            ),
          ),
          Positioned(
            right: w * 0.22,
            top: h * 0.44,
            width: 80,
            height: 80,
            child: Moved(
              node: stage.portal.node,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Color(0xFFFB923C),
                      Color(0xFFE11D48),
                      Color(0xFF1A0F1F),
                    ],
                    stops: [0, 0.58, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Moved(
              node: stage.horizon.node,
              child: Stack(
                children: [
                  const Positioned.fill(child: _Horizon()),
                  Positioned(
                    right: w * 0.14,
                    top: h * 0.16,
                    width: 180,
                    height: 180,
                    child: Moved(
                      node: stage.sun.node,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Palette.gold, Palette.amber],
                          ),
                          boxShadow: [
                            BoxShadow(color: Color(0x73FB923C), blurRadius: 90),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: frame.ground,
            height: 1,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0x00FFFFFF),
                    Color(0x38FFFFFF),
                    Color(0x38FFFFFF),
                    Color(0x00FFFFFF),
                  ],
                  stops: [0, 0.2, 0.8, 1],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Moved(
              node: stage.ribbon.node,
              builder: (context, pose, child) => CustomPaint(
                painter: _RibbonPainter((pose['draw'] ?? 0).toDouble()),
              ),
            ),
          ),
          Positioned(
            left: -12,
            top: -5,
            width: 24,
            height: 10,
            child: Moved(
              node: stage.comet.node,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  gradient: LinearGradient(
                    colors: [
                      Color(0x00FDE047),
                      Palette.gold,
                      Color(0xFFFFFFFF),
                    ],
                    stops: [0, 0.55, 1],
                  ),
                  boxShadow: [
                    BoxShadow(color: Color(0xE6FDE047), blurRadius: 22),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: -7,
            top: frame.hip - 7,
            width: 14,
            height: 14,
            child: Moved(
              node: stage.companion.node,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: Alignment(-0.3, -0.3),
                    colors: [
                      Color(0xFFFFFFFF),
                      Palette.cyan,
                      Color(0xFF0284C7),
                    ],
                    stops: [0, 0.65, 1],
                  ),
                  boxShadow: [
                    BoxShadow(color: Color(0xD938BDF8), blurRadius: 20),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: -RigBox.hip.dx,
            top: frame.hip - RigBox.hip.dy,
            child: Stickman(stage: stage),
          ),
        ],
      ),
    );
  }
}

class _Night extends StatelessWidget {
  const _Night();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: Palette.night),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.48, -0.2),
          radius: 0.9,
          colors: [Color(0x2938BDF8), Color(0x0038BDF8)],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.6, 0.56),
            radius: 0.9,
            colors: [Color(0x246366F1), Color(0x006366F1)],
          ),
        ),
      ),
    ),
  );
}

class _Horizon extends StatelessWidget {
  const _Horizon();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF160D20), Color(0xFF241122), Color(0xFF150B16)],
        stops: [0, 0.58, 1],
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.5, -0.36),
          radius: 0.85,
          colors: [Color(0x52FB923C), Color(0x00FB923C)],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.56, 0.52),
            radius: 0.9,
            colors: [Color(0x2EF43F5E), Color(0x00F43F5E)],
          ),
        ),
      ),
    ),
  );
}

/// Faint lines every 56 px.
class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x08FFFFFF)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += 56) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += 56) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}

/// The ribbon's first [draw] share, its 1000 by 600 box stretched over the view.
class _RibbonPainter extends CustomPainter {
  final double draw;

  const _RibbonPainter(this.draw);

  /// The ribbon in its own 1000 by 600 units, as gerak reads it, built once.
  static final ui.PathMetric _metric = () {
    final line = Path();
    for (final (index, c) in ribbon.segments.indexed) {
      if (index == 0) line.moveTo(c.x0, c.y0);
      line.cubicTo(c.x1, c.y1, c.x2, c.y2, c.x3, c.y3);
    }
    return line.computeMetrics().first;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (draw <= 0) return;
    // The share is of the length in the path's own units, as the comet's is, so the drawn tip and
    // the comet stay together however the box is stretched.
    final drawn = _metric
        .extractPath(0, _metric.length * draw.clamp(0, 1))
        .transform(
          (Matrix4.identity()
                ..scaleByDouble(size.width / 1000, size.height / 600, 1, 1))
              .storage,
        );
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xB8FDE047),
    );
  }

  @override
  bool shouldRepaint(_RibbonPainter oldDelegate) => oldDelegate.draw != draw;
}
