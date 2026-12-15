import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/scene_script.dart';
import '../../motion/scene_cycle.dart';
import '../../motion/scene_parts.dart';
import '../palette.dart';
import 'stroke.dart';

/// The top of the ground in both scenes, in frame px.
const double groundTop = 396;

/// The first scene, the night grid: a blue glow, a faint grid, the ground, its words, the portal
/// and the trail the leap leaves.
class NightGrid extends StatelessWidget {
  final SceneParts parts;

  const NightGrid({super.key, required this.parts});

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: Palette.grid),
      const _Glow(at: Alignment(0.4, -0.16), color: Color(0x2938BDF8)),
      const _Glow(at: Alignment(-0.6, 0.6), color: Color(0x246366F1)),
      const CustomPaint(painter: _GridPainter()),
      const _Ground(),
      _Words(label: parts.label1, caption: parts.caption1, first: true),
      Positioned(
        left: 525,
        top: 215,
        width: 70,
        height: 70,
        child: Moved(
          node: parts.portal,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.fromBorderSide(
                BorderSide(color: Palette.cyan, width: 3),
              ),
              boxShadow: [BoxShadow(color: Color(0x9938BDF8), blurRadius: 28)],
            ),
          ),
        ),
      ),
      Positioned.fill(
        child: Stroke(
          node: parts.leapTrail,
          path: leapTrailPath,
          color: const Color(0x8C38BDF8),
          width: 4,
        ),
      ),
    ],
  );
}

/// The second scene, the golden horizon: a warm sky, the ground, the sun, its words, and the
/// ribbon with its comet.
class GoldenHorizon extends StatelessWidget {
  final SceneParts parts;

  const GoldenHorizon({super.key, required this.parts});

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B1124), Color(0xFF2A1426), Color(0xFF1C101B)],
            stops: [0, 0.6, 1],
          ),
        ),
      ),
      const _Glow(at: Alignment(0.44, -0.24), color: Color(0x57FB923C)),
      const _Glow(at: Alignment(-0.44, 0.44), color: Color(0x33F43F5E)),
      const _Ground(),
      Positioned(
        left: 640,
        top: 120,
        width: 140,
        height: 140,
        child: Moved(
          node: parts.sun,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Palette.gold, Palette.amber],
              ),
              boxShadow: [BoxShadow(color: Color(0x73FB923C), blurRadius: 60)],
            ),
          ),
        ),
      ),
      _Words(label: parts.label2, caption: parts.caption2, first: false),
      Positioned.fill(
        child: Stroke(
          node: parts.ribbon,
          path: ribbonPath,
          color: const Color(0xB8FDE047),
          width: 3.5,
        ),
      ),
      Positioned(
        left: -10,
        top: -5,
        width: 20,
        height: 10,
        child: Moved(
          node: parts.comet,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(999)),
              gradient: LinearGradient(
                colors: [Color(0x00FDE047), Palette.gold, Color(0xFFFFFFFF)],
                stops: [0, 0.6, 1],
              ),
              boxShadow: [BoxShadow(color: Color(0xE6FDE047), blurRadius: 18)],
            ),
          ),
        ),
      ),
    ],
  );
}

/// A scene's small label and its big caption, top left.
class _Words extends StatelessWidget {
  final GerakNode label;
  final GerakNode caption;
  final bool first;

  const _Words({
    required this.label,
    required this.caption,
    required this.first,
  });

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned(
        left: 40,
        top: 34,
        child: Moved(
          node: label,
          child: Text(
            first ? Script.label1 : Script.label2,
            style: const TextStyle(
              color: Palette.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.4,
            ),
          ),
        ),
      ),
      Positioned(
        left: 40,
        top: 58,
        child: Moved(
          node: caption,
          child: Text(
            first ? Script.caption1 : Script.caption2,
            style: const TextStyle(
              color: Palette.ink,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.56,
            ),
          ),
        ),
      ),
    ],
  );
}

/// A soft round glow of [color], fading out over about half the frame.
class _Glow extends StatelessWidget {
  final Alignment at;
  final Color color;

  const _Glow({required this.at, required this.color});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: at,
        radius: 0.55,
        colors: [color, color.withValues(alpha: 0)],
      ),
    ),
  );
}

/// The ground: a faint band with a brighter top edge.
class _Ground extends StatelessWidget {
  const _Ground();

  @override
  Widget build(BuildContext context) => const Positioned(
    left: 0,
    right: 0,
    top: groundTop,
    bottom: 0,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Color(0x0AFFFFFF),
        border: Border(top: BorderSide(color: Color(0x29FFFFFF), width: 2)),
      ),
    ),
  );
}

/// Faint lines every 48 px.
class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x09FFFFFF);
    for (var x = 0.0; x < size.width; x += 48) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += 48) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}
