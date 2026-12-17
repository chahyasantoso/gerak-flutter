import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Pose;
import 'package:gerak/moves.dart' show seeded;

import '../motion/melt.dart';
import '../motion/shop_stage.dart';

/// How high the melting edge ripples, as a share of the screen's height.
const _ripple = 0.016;

/// How far past each side of the screen the edge runs, in px, so its outline never shows there.
const _over = 14.0;

final _imagePaint = Paint()..filterQuality = FilterQuality.medium;
final _slushOuter = Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 22
  ..color = const Color(0x16FFFFFF);
final _slushMid = Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 14
  ..color = const Color(0x22FFFFFF);
final _slushInner = Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 7
  ..color = const Color(0x2EFFFFFF);
final _meniscus = Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.4
  ..color = const Color(0xB0FFFFFF);
const _beadColor = Color(0x26FFFFFF);
const _beadRimColor = Color(0x70FFFFFF);
const _beadShadeColor = Color(0x22000000);
const _glintColor = Color(0xDDFFFFFF);
final _beadScratch = Paint();
final _beadRimScratch = Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1;
final _beadShadeScratch = Paint();
final _glintScratch = Paint();
final _glint = Paint()..color = _glintColor;

/// Drops of water left on the glass above the edge, where it has passed, as shares of the
/// screen's width and height, and each one's radius in px.
final List<({double x, double y, double r})> _beads = () {
  final random = seeded(77);
  return [
    for (var i = 0; i < 7; i++)
      (
        x: 0.08 + random() * 0.84,
        y: 0.1 + random() * 0.8,
        r: 2.5 + random() * 2,
      ),
  ];
}();

/// Draws a melting sheet at its pose: the picture of the old look below the melting edge, with
/// the drips running down it cleared, a wet rim of slush along the edge, and a few drops of water
/// left on the glass where the edge has passed.
void drawMelt(Canvas canvas, MeltSheet sheet, Pose pose) {
  final size = sheet.size;
  final picture = sheet.picture;
  final source = Rect.fromLTWH(
    0,
    0,
    picture.width.toDouble(),
    picture.height.toDouble(),
  );
  final screen = Offset.zero & size;
  final front = pose['front'] ?? 0;
  // Before the edge comes in, as all through a fade, the old look covers the whole screen.
  if (front <= -_ripple * 2) {
    canvas.drawImageRect(picture, source, screen, _imagePaint);
    return;
  }
  final width = size.width, height = size.height;
  final wave = (pose['wave'] ?? 0) * math.pi / 180;
  double edgeAt(double x) {
    final across = x / width * 2 * math.pi;
    return front * height +
        _ripple *
            height *
            (0.65 * math.sin(across * 1.3 + wave) +
                0.35 * math.sin(across * 3.1 - 1.7 * wave));
  }

  // The old look, below the edge.
  final below = Path()..moveTo(-_over, edgeAt(-_over));
  for (var x = -_over + 6; x < width + _over; x += 6) {
    below.lineTo(x, edgeAt(x));
  }
  below
    ..lineTo(width + _over, edgeAt(width + _over))
    ..lineTo(width + _over, height + _over)
    ..lineTo(-_over, height + _over)
    ..close();
  // Each drip clears a narrow run down it, with a round drop at its tip.
  final drips = Path();
  final tips = <(Offset, double)>[];
  for (final (i, drip) in meltDrips.indexed) {
    final x = drip.x * width;
    final top = edgeAt(x);
    final tip = (pose['d$i'] ?? front) * height;
    if (tip - top < 2) continue;
    final w = drip.width;
    drips
      ..addRRect(
        RRect.fromLTRBR(
          x - w / 2,
          top - 4,
          x + w / 2,
          tip,
          Radius.circular(w / 2),
        ),
      )
      ..addOval(
        Rect.fromCircle(center: Offset(x, tip - w * 0.4), radius: w * 0.68),
      );
    tips.add((Offset(x, tip - w * 0.4), w * 0.68));
  }
  final dry = tips.isEmpty
      ? below
      : Path.combine(PathOperation.difference, below, drips);

  canvas
    ..save()
    ..clipPath(dry)
    ..drawImageRect(picture, source, screen, _imagePaint)
    // Slush along the wet rim, inside the old look.
    ..drawPath(dry, _slushOuter)
    ..drawPath(dry, _slushMid)
    ..drawPath(dry, _slushInner)
    ..restore()
    // The water's bright edge, along the rim and round each drip.
    ..drawPath(dry, _meniscus);
  for (final (centre, radius) in tips) {
    canvas.drawCircle(
      centre + Offset(-radius * 0.3, -radius * 0.35),
      radius * 0.28,
      _glint,
    );
  }
  // Drops left on the glass where the edge has passed, drying up as it goes on.
  for (final bead in _beads) {
    final age = (front - bead.y) / 0.3;
    if (age <= 0 || age >= 1) continue;
    final centre = Offset(bead.x * width, bead.y * height);
    final fade = (1 - age) * math.min(1.0, age * 6);
    _beadShadeScratch.color = _beadShadeColor.withValues(
      alpha: _beadShadeColor.a * fade,
    );
    _beadScratch.color = _beadColor.withValues(alpha: _beadColor.a * fade);
    _beadRimScratch.color = _beadRimColor.withValues(
      alpha: _beadRimColor.a * fade,
    );
    _glintScratch.color = _glintColor.withValues(alpha: _glintColor.a * fade);
    canvas
      ..drawCircle(
        centre + Offset(0, bead.r * 0.5),
        bead.r,
        _beadShadeScratch,
      )
      ..drawCircle(centre, bead.r, _beadScratch)
      ..drawCircle(centre, bead.r, _beadRimScratch)
      ..drawCircle(
        centre + Offset(-bead.r * 0.35, -bead.r * 0.35),
        bead.r * 0.3,
        _glintScratch,
      );
  }
}
