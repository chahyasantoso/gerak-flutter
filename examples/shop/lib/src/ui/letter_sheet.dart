import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// The family that holds every weight of [serif] in one file.
const _family = 'Fraunces Title';

/// The weights a letter goes between: light far from the middle, and bold as the toy's name rests.
const lightWeight = 100.0;
const boldWeight = 600.0;

/// How many weights of each letter are drawn, light and bold included.
const weightSteps = 12;

/// Where each letter of a text starts and where the last one ends, in px, set all light and all
/// bold.
typedef LetterEdges = ({List<double> light, List<double> bold});

/// Every letter of a few texts, drawn once in white at [weightSteps] weights from light to bold.
///
/// Text that changes its weight is laid out and its letters are drawn anew at each one, for every
/// frame. Taking the letters from this picture instead costs one call to the canvas a frame.
final class LetterSheet {
  final ui.Image image;

  /// How many pixels of [image] make one logical pixel.
  final double scale;

  /// Each letter's column: where its cell and the letter's own start are, for each weight.
  final Map<String, List<({Rect cell, Offset start})>> _cells;
  final Map<String, LetterEdges> _edges;

  LetterSheet._(this.image, this.scale, this._cells, this._edges);

  /// Draws the letters of [texts] in [style], whose family, weight and colour are the sheet's own,
  /// sized by [scaler], for a screen of [pixelRatio].
  factory LetterSheet.of(
    Iterable<String> texts, {
    required TextStyle style,
    required TextScaler scaler,
    required double pixelRatio,
  }) {
    TextPainter lay(String text, double weight, {double? spacing}) =>
        TextPainter(
          text: TextSpan(
            text: text,
            style: style.copyWith(
              fontFamily: _family,
              // The weight comes from the axis alone: asked for a bold too, the engine would thicken
              // the letters once more by itself.
              fontWeight: FontWeight.normal,
              fontVariations: [ui.FontVariation.weight(weight)],
              letterSpacing: spacing,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();

    // Spaces between the letters leave each room for what reaches out of its own box.
    final letters = {for (final text in texts) ...text.characters}.toList();
    const gap = '   ';
    final row = letters.join(gap);
    final rows = [
      for (var step = 0; step < weightSteps; step++)
        lay(
          row,
          ui.lerpDouble(lightWeight, boldWeight, step / (weightSteps - 1))!,
          spacing: 0,
        ),
    ];
    final width = rows.map((line) => line.width).reduce(math.max);
    final scale = math.min(pixelRatio, _mostPixels / (width + 2 * _bleed));
    final rowPixels = ((rows.first.height + 2 * _bleed) * scale).ceil();

    final cells = {
      for (final letter in letters) letter: <({Rect cell, Offset start})>[],
    };
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    for (final (step, line) in rows.indexed) {
      final top = step * rowPixels;
      line.paint(canvas, Offset(_bleed, top / scale + _bleed));
      var at = 0;
      for (final letter in letters) {
        final (:left, :right) = _spanOf(line, at, letter.length);
        // On whole pixels, so a letter drawn at the sheet's own size stays sharp.
        final cell = Rect.fromLTRB(
          (left * scale).floorToDouble(),
          top.toDouble(),
          ((right + 2 * _bleed) * scale).ceilToDouble(),
          (top + rowPixels).toDouble(),
        );
        cells[letter]!.add((
          cell: cell,
          start: Offset((left + _bleed) - cell.left / scale, _bleed),
        ));
        at += letter.length + gap.length;
      }
      line.dispose();
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      ((width + 2 * _bleed) * scale).ceil(),
      rowPixels * weightSteps,
    );
    picture.dispose();

    List<double> edges(String text, double weight) {
      final line = lay(text, weight, spacing: style.letterSpacing);
      final result = <double>[];
      var at = 0;
      for (final letter in text.characters) {
        result.add(_spanOf(line, at, letter.length).left);
        at += letter.length;
      }
      result.add(line.width);
      line.dispose();
      return result;
    }

    return LetterSheet._(image, scale, cells, {
      for (final text in texts)
        text: (light: edges(text, lightWeight), bold: edges(text, boldWeight)),
    });
  }

  /// How far a letter may reach out of its own box, in px.
  static const _bleed = 3.0;

  /// The widest picture every phone's GPU takes.
  static const _mostPixels = 4096.0;

  static ({double left, double right}) _spanOf(
    TextPainter line,
    int at,
    int length,
  ) {
    final box = line
        .getBoxesForSelection(
          TextSelection(baseOffset: at, extentOffset: at + length),
        )
        .first;
    return (left: box.left, right: box.right);
  }

  /// Draws [text], one of the sheet's own, from [origin] in [colour], each letter as bold as
  /// [boldness] says: 0 light, 1 bold. A letter's weight moves the letters after it along. Those
  /// that would end past [maxWidth] are left out.
  void paint(
    Canvas canvas,
    Offset origin,
    String text, {
    required Color colour,
    required double Function(int index, int count) boldness,
    double maxWidth = double.infinity,
  }) {
    final (:light, :bold) = _edges[text]!;
    final count = light.length - 1;
    final transforms = <RSTransform>[];
    final rects = <Rect>[];
    var x = bold.first;
    for (final (i, letter) in text.characters.indexed) {
      final weight = boldness(i, count).clamp(0.0, 1.0);
      final width = ui.lerpDouble(
        light[i + 1] - light[i],
        bold[i + 1] - bold[i],
        weight,
      )!;
      // A little over, as a text's own width is rounded.
      if (x + width > maxWidth + 1) break;
      final (:cell, :start) =
          _cells[letter]![(weight * (weightSteps - 1)).round()];
      transforms.add(
        RSTransform(
          1 / scale,
          0,
          origin.dx + x - start.dx,
          origin.dy - start.dy,
        ),
      );
      rects.add(cell);
      x += width;
    }
    canvas.drawAtlas(
      image,
      transforms,
      rects,
      List.filled(rects.length, colour),
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  void dispose() => image.dispose();
}
