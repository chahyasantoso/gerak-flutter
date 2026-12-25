import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show Pose;

import '../motion/actor.dart';
import 'grain.dart';
import 'line_shape.dart';
import 'palette.dart';

/// Draws each actor at its pose. The canvas writer has already moved, turned and scaled the canvas
/// to the pose's `x`, `y`, `rotate` and `scale`.
final class ActorPainter {
  final Grain _grain;
  final Map<(int, Ground), TextPainter> _numbers = {};
  final Paint _fill = Paint()..isAntiAlias = true;
  final Paint _dots = Paint()..filterQuality = FilterQuality.low;

  ActorPainter(this._grain);

  void dispose() {
    for (final number in _numbers.values) {
      number.dispose();
    }
    _numbers.clear();
  }

  void draw(Canvas canvas, Actor actor, Pose pose) {
    switch (actor) {
      case BallActor():
        _ball(canvas, pose);
      case EchoActor(:final order):
        _flatBall(
          canvas,
          pose,
          Carried.ball.withValues(alpha: .42 - order * .1),
        );
      case LineActor():
        _line(canvas, pose);
      case BandActor(:final index):
        _band(canvas, pose, bandTone(index));
      case WashActor(:final ground):
        _wash(canvas, pose, lookOf(ground));
      case SlabActor(:final index):
        _slab(canvas, pose, slabTone(index));
      case FloorActor():
        _floor(canvas, pose);
      case RippleActor(:final index):
        _fill.color = rippleFill(index);
        canvas.drawCircle(Offset.zero, _size(pose, 'r'), _fill);
      case NumberActor():
        _number(canvas, actor, pose);
    }
  }

  void _wash(Canvas canvas, Pose pose, GroundLook look) {
    final radius = _size(pose, 'r');
    if (radius == 0) return;
    _fill.color = look.rim;
    canvas.drawCircle(Offset.zero, radius + _size(pose, 'rim'), _fill);
    _fill.color = look.base;
    canvas.drawCircle(Offset.zero, radius, _fill);
  }

  /// Squashes the canvas along `lean`, keeping the area.
  void _squash(Canvas canvas, Pose pose) {
    final squash = (pose['squash'] ?? 0).clamp(-.4, .4);
    if (squash == 0) return;
    // At rest the ball flattens from above; leaning, it stretches along the lean.
    final lean = (pose['lean'] ?? 0) * math.pi / 180;
    final across = 1 - squash;
    canvas.rotate(lean);
    if (lean == 0) {
      canvas.scale(1 / across, across);
    } else {
      canvas.scale(across, 1 / across);
    }
    canvas.rotate(-lean);
  }

  void _flatBall(Canvas canvas, Pose pose, Color color) {
    _squash(canvas, pose);
    _fill.color = color;
    canvas.drawCircle(Offset.zero, _size(pose, 'r'), _fill);
  }

  void _ball(Canvas canvas, Pose pose) {
    final radius = _size(pose, 'r');
    _flatBall(canvas, pose, Carried.ball);
    final box = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.clipPath(Path()..addOval(box));
    _shade(canvas, _grain.glow, box, Carried.ballLight);
    _shade(canvas, _grain.round, box, Carried.ballShade);
  }

  void _floor(Canvas canvas, Pose pose) {
    final sag = pose['sag'] ?? 0;
    final shape = Path()..moveTo(-_floorHalf, _floorDeep);
    for (var x = -_floorHalf; x <= _floorHalf; x += 24) {
      shape.lineTo(x, dipAt(x, sag));
    }
    shape
      ..lineTo(_floorHalf, _floorDeep)
      ..close();
    _fill.color = floorTone.fill;
    canvas.drawPath(shape, _fill);
    for (var x = -_floorHalf; x < _floorHalf; x += _floorDeep) {
      final tile = Rect.fromLTWH(x, 0, _floorDeep, _floorDeep);
      _shade(canvas, _grain.below, tile, floorTone.shade);
    }
  }

  void _slab(Canvas canvas, Pose pose, Tone tone) {
    final box = Rect.fromCenter(
      center: Offset.zero,
      width: _size(pose, 'w'),
      height: _size(pose, 'h'),
    );
    final shape = RRect.fromRectAndRadius(box, Radius.circular(box.height / 2));
    _fill.color = tone.fill;
    canvas.drawRRect(shape, _fill);
    canvas.clipRRect(shape);
    _shade(canvas, _grain.below, box, tone.shade);
  }

  void _shade(Canvas canvas, ui.Image dots, Rect box, Color color) {
    _dots.colorFilter = ColorFilter.mode(color, BlendMode.srcIn);
    final size = dots.width.toDouble();
    canvas.drawImageRect(dots, Rect.fromLTWH(0, 0, size, size), box, _dots);
  }

  void _line(Canvas canvas, Pose pose) {
    final shape = LineShape.of(pose);
    final width = _size(pose, 'width');
    final drain = (pose['drain'] ?? 0).clamp(0.0, 1.0);
    if (drain > 0) {
      canvas.drawPath(
        shape.after(0),
        _stroke(Carried.line.withValues(alpha: .2), width),
      );
    }
    if (drain >= 1) return;
    canvas.drawPath(shape.after(drain), _stroke(Carried.line, width));
    if (drain == 0) return;
    // A bead marks how far the time has run.
    _fill.color = Carried.line;
    final grown = (drain * 40).clamp(0.0, 1.0);
    canvas.drawCircle(shape.at(drain), width * (.5 + .75 * grown), _fill);
  }

  void _band(Canvas canvas, Pose pose, Tone tone) {
    final path = LineShape.of(pose).after(0);
    final width = _size(pose, 'width');
    canvas.drawPath(path, _stroke(tone.shade, width));
    // The lit part sits a little above, so the band has a dark lower edge.
    canvas.rotate(-(pose['rotate'] ?? 0) * math.pi / 180);
    canvas.translate(0, -width * .11);
    canvas.rotate((pose['rotate'] ?? 0) * math.pi / 180);
    canvas.drawPath(path, _stroke(tone.fill, width * .78));
  }

  Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width
    ..color = color;

  void _number(Canvas canvas, NumberActor actor, Pose pose) {
    final opacity = (pose['opacity'] ?? 1).clamp(0.0, 1.0);
    final text = _numbers.putIfAbsent((actor.value, actor.ground), () {
      return TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: '${actor.value}',
          style: TextStyle(
            fontFamily: 'Unbounded',
            fontWeight: FontWeight.w800,
            fontSize: _numberSize(actor.ground),
            height: 1,
            color: lookOf(actor.ground).number,
          ),
        ),
      )..layout();
    });
    final corner = Offset(-text.width / 2, -text.height / 2);
    if (opacity == 1) {
      text.paint(canvas, corner);
      return;
    }
    canvas.saveLayer(
      corner & text.size,
      Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
    );
    text.paint(canvas, corner);
    canvas.restore();
  }
}

/// How far the squat's ground reaches to each side and down.
const _floorHalf = 1200.0;
const _floorDeep = 400.0;

double _numberSize(Ground ground) => switch (ground) {
  Ground.squat || Ground.row => 380,
  Ground.rest => 66,
};

/// The pose's [key] as a size: a spring past 0 draws nothing rather than a shape inside out.
double _size(Pose pose, String key) => math.max(0, pose[key] ?? 0);
