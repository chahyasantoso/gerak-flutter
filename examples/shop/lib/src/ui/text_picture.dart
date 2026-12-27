import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// One line of [text], drawn once into a picture that fits the box it is given, for text in flight.
///
/// It looks as a [Text] in a [FittedBox] does. That one's letters are drawn anew at every size on
/// the way, though, while a picture is only scaled, which takes the raster thread about half the
/// time on a Poco X6.
class TextPicture extends StatefulWidget {
  final String text;
  final TextStyle style;

  /// Where the line sits in a box of another shape.
  final Alignment alignment;

  /// How many times the size of [style] the picture is drawn at, so it stays sharp when the box is
  /// larger than the line.
  final double oversample;

  const TextPicture(
    this.text, {
    super.key,
    required this.style,
    this.alignment = Alignment.center,
    this.oversample = 1,
  });

  @override
  State<TextPicture> createState() => _TextPictureState();
}

class _TextPictureState extends State<TextPicture> {
  ui.Image? _image;

  /// The picture's pixels to each logical pixel of the line.
  double _ratio = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _draw();
  }

  @override
  void didUpdateWidget(TextPicture old) {
    super.didUpdateWidget(old);
    if (widget.text != old.text ||
        widget.style != old.style ||
        widget.oversample != old.oversample) {
      _draw();
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  void _draw() {
    _ratio = MediaQuery.devicePixelRatioOf(context) * widget.oversample;
    // As a Text would: in the style around it, and as large and bold as the phone asks for.
    var style = DefaultTextStyle.of(context).style.merge(widget.style);
    if (MediaQuery.boldTextOf(context)) {
      style = style.copyWith(fontWeight: FontWeight.bold);
    }
    final line = TextPainter(
      text: TextSpan(text: widget.text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final recorder = ui.PictureRecorder();
    line.paint(Canvas(recorder)..scale(_ratio), Offset.zero);
    final picture = recorder.endRecording();
    _image?.dispose();
    _image = picture.toImageSync(
      (line.width * _ratio).ceil(),
      (line.height * _ratio).ceil(),
    );
    picture.dispose();
    line.dispose();
  }

  @override
  Widget build(BuildContext context) => RawImage(
    image: _image,
    scale: _ratio,
    fit: BoxFit.contain,
    alignment: widget.alignment,
    filterQuality: FilterQuality.medium,
  );
}
