import 'package:flutter/widgets.dart';

import '../../domain/scenery.dart';
import '../palette.dart';
import 'glow.dart';

/// The sunset sky, from deep night at the top to a gold horizon, with a dark band below it.
class Sky extends StatelessWidget {
  const Sky({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: Palette.sky,
        stops: Palette.skyStops,
      ),
    ),
  );
}

/// One star: a small warm dot.
class StarDot extends StatelessWidget {
  const StarDot({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: Palette.star, shape: BoxShape.circle),
  );
}

/// The setting sun, 220 px across: a wide halo and a glowing disc.
class Sun extends StatelessWidget {
  static const double size = 220;

  const Sun({super.key});

  @override
  Widget build(BuildContext context) => const Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: -150,
        top: -150,
        right: -150,
        bottom: -150,
        child: Glow(
          oval: true,
          colors: [Color(0x73FFC478), Color(0x33E4563C), Color(0x00E4563C)],
          stops: [0, 0.42, 0.68],
        ),
      ),
      Positioned(
        left: 34,
        top: 34,
        right: 34,
        bottom: 34,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0xA6FF824B), blurRadius: 60)],
          ),
          child: Glow(
            oval: true,
            center: Alignment(0, -0.3),
            colors: [Color(0xFFFFE6A8), Color(0xFFFF844B), Color(0xFFD93B2B)],
            stops: [0, 0.58, 1],
          ),
        ),
      ),
    ],
  );
}

/// A cloud of five soft puffs, 260 x 90.
class CloudShape extends StatelessWidget {
  static const size = Size(260, 90);
  final Cloud cloud;

  const CloudShape({super.key, required this.cloud});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: size, painter: _CloudPainter(cloud));
}

class _CloudPainter extends CustomPainter {
  final Cloud cloud;

  _CloudPainter(this.cloud);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (final puff in cloud.puffs) {
      path.addOval(
        Rect.fromCenter(
          center: Offset(puff.cx, puff.cy),
          width: puff.rx * 2,
          height: puff.ry * 2,
        ),
      );
    }
    // One path, so overlapping puffs do not darken where they meet.
    canvas.drawPath(
      path..fillType = PathFillType.nonZero,
      Paint()..color = Color(cloud.colour),
    );
  }

  @override
  bool shouldRepaint(_CloudPainter old) => old.cloud != cloud;
}
