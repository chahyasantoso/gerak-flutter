import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/actor.dart';
import 'grain.dart';

/// The part of the artwork every screen shows whole, in design px. More shows around it on a
/// screen of another shape.
const _frame = Size(400, 780);

/// How far above the middle of the screen the artwork's middle is, to leave room for the buttons.
const _lift = 30.0;

/// The artwork's canvas, scaled to its room, with a film of grain over it.
class ArtworkView extends StatelessWidget {
  final CanvasWriter<Actor> canvas;
  final Grain grain;

  const ArtworkView({super.key, required this.canvas, required this.grain});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: ClipRect(
        child: CustomPaint(
          painter: _ArtworkPainter(canvas),
          foregroundPainter: _FilmPainter(grain),
          size: Size.infinite,
        ),
      ),
    ),
  );
}

class _ArtworkPainter extends CustomPainter {
  final CanvasWriter<Actor> _writer;

  _ArtworkPainter(this._writer) : super(repaint: _writer);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      size.width / _frame.width,
      size.height / _frame.height,
    );
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2 - _lift * scale)
      ..scale(scale);
    _writer.paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArtworkPainter old) => !identical(old._writer, _writer);
}

class _FilmPainter extends CustomPainter {
  final Grain _grain;
  late final Paint _film = Paint()
    ..shader = ImageShader(
      _grain.film,
      TileMode.repeated,
      TileMode.repeated,
      Matrix4.diagonal3Values(.6, .6, 1).storage,
    );

  _FilmPainter(this._grain);

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, _film);

  @override
  bool shouldRepaint(_FilmPainter old) => !identical(old._grain, _grain);
}
