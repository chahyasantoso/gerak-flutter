import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'as_picture.dart';

/// A cut-out picture with a rim round it and a soft shadow under both, like a sticker.
///
/// Rim and shadow are copies of the picture, some twenty of them. Here they are drawn once and kept
/// as one picture with [AsPicture], so a frame costs no more than a plain picture does, however the
/// sticker is moved. They are drawn again when anything given here changes. So this isn't for a
/// picture that changes in every frame, such as a live 3D figure.
///
/// The widget is as large as the picture. The rim and the shadow are painted outside of it.
///
/// The [image] stays the caller's, who disposes it.
class Rimmed extends StatelessWidget {
  /// The picture, see-through where there is nothing of it.
  final ui.Image image;

  /// How wide the rim is. 0 for none.
  final double rim;

  /// The colour of the rim.
  final Color color;

  /// The shadow of the picture with its rim, or null for none.
  final Shadow? shadow;

  /// How many pixels [image] has for each logical one. The screen's own ratio when null.
  final double? pixelRatio;

  /// Shows [image] with a [rim] of [color] and a [shadow].
  const Rimmed({
    super.key,
    required this.image,
    this.rim = 4,
    this.color = const Color(0xFFFFFFFF),
    this.shadow = const Shadow(
      color: Color(0x40000000),
      offset: Offset(0, 4),
      blurRadius: 8,
    ),
    this.pixelRatio,
  }) : assert(rim >= 0);

  /// How far rim and shadow reach past the picture on each side.
  EdgeInsets get _reach {
    final shadow = this.shadow;
    if (shadow == null) return EdgeInsets.all(rim + 1);
    // Three times the spread of a blur, there is nothing left of it.
    final soft = rim + 1 + 3 * shadow.blurSigma;
    final Offset(:dx, :dy) = shadow.offset;
    return EdgeInsets.fromLTRB(
      math.max(rim + 1, soft - dx),
      math.max(rim + 1, soft - dy),
      math.max(rim + 1, soft + dx),
      math.max(rim + 1, soft + dy),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.devicePixelRatioOf(context);
    final ratio = pixelRatio ?? screen;
    return AsPicture(
      oversample: math.max(1, ratio / screen),
      bleedInsets: _reach,
      child: CustomPaint(
        size: Size(image.width / ratio, image.height / ratio),
        painter: _RimmedPainter(
          image,
          rim: rim,
          color: color,
          shadow: shadow,
          ratio: ratio,
        ),
      ),
    );
  }
}

class _RimmedPainter extends CustomPainter {
  final ui.Image image;
  final double rim;
  final Color color;
  final Shadow? shadow;
  final double ratio;

  const _RimmedPainter(
    this.image, {
    required this.rim,
    required this.color,
    required this.shadow,
    required this.ratio,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // In the pixels of the picture, so that nothing is scaled on the way.
    canvas.scale(1 / ratio);
    final wide = _grown(image, rim * ratio);
    final at = Offset(
      (image.width - wide.width) / 2,
      (image.height - wide.height) / 2,
    );
    if (shadow case final shadow?) {
      final soft = shadow.blurSigma * ratio;
      canvas.drawImage(
        wide,
        at + shadow.offset * ratio,
        _tinted(shadow.color)..imageFilter = _blur(soft),
      );
    }
    if (rim > 0) canvas.drawImage(wide, at, _tinted(color));
    canvas.drawImage(image, Offset.zero, Paint());
    wide.dispose();
  }

  static Paint _tinted(Color color) =>
      Paint()..colorFilter = ColorFilter.mode(color, BlendMode.srcIn);

  /// With nothing round what is blurred. A picture that reaches its own edge would go on there.
  static ui.ImageFilter _blur(double soft) =>
      ui.ImageFilter.blur(sigmaX: soft, sigmaY: soft, tileMode: TileMode.decal);

  /// [image] made wider by [by] pixels on every side, round its corners.
  static ui.Image _grown(ui.Image image, double by) {
    if (by == 0) return image.clone();
    // Two circles of half that width, one round the other, reach every place in a whole one. So
    // nothing thin leaves a gap in its rim, and twice twelve copies do for 144.
    final once = _circled(image, by / 2);
    final twice = _circled(once, by / 2, turned: .5);
    once.dispose();
    final smooth = _smoothed(twice, by / 6);
    twice.dispose();
    return smooth;
  }

  /// [image] twelve times in a circle round itself, [turned] by a part of a step.
  static ui.Image _circled(ui.Image image, double radius, {double turned = 0}) {
    final room = radius.ceil() + 1;
    return _drawn(image.width + 2 * room, image.height + 2 * room, (canvas) {
      canvas.translate(room + 0.0, room + 0.0);
      for (var i = 0; i < 12; i += 1) {
        final Offset(:dx, :dy) = Offset.fromDirection(
          (i + turned) * math.pi / 6,
          radius,
        );
        // On whole pixels, so that its edges stay as sharp as they are.
        final at = Offset(dx.roundToDouble(), dy.roundToDouble());
        canvas.drawImage(image, at, Paint());
      }
    });
  }

  /// [image] without the small steps between one copy and the next: blurred as wide as a step is,
  /// and then its edge made steep again, one pixel from clear to full. Only its shape counts.
  static ui.Image _smoothed(ui.Image image, double soft) {
    final steep = math.max(1, soft * math.sqrt(2 * math.pi));
    final filter = ui.ImageFilter.compose(
      outer: ColorFilter.matrix([
        ...[1, 0, 0, 0, 0],
        ...[0, 1, 0, 0, 0],
        ...[0, 0, 1, 0, 0],
        ...[0, 0, 0, steep + 0.0, 127.5 * (1 - steep)],
      ]),
      inner: _blur(soft),
    );
    return _drawn(
      image.width,
      image.height,
      (canvas) =>
          canvas.drawImage(image, Offset.zero, Paint()..imageFilter = filter),
    );
  }

  static ui.Image _drawn(int width, int height, void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    final drawn = recorder.endRecording();
    final image = drawn.toImageSync(width, height);
    drawn.dispose();
    return image;
  }

  @override
  bool shouldRepaint(_RimmedPainter old) =>
      !identical(image, old.image) ||
      rim != old.rim ||
      color != old.color ||
      shadow != old.shadow ||
      ratio != old.ratio;
}
