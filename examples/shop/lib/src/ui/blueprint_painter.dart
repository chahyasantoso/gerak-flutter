import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../motion/product_stage.dart';

/// The Inside section's blueprint: the open toy seen from the front as a drawing of its parts, each
/// a ring on its pivot joined to the part it hangs from, and named. It draws the very poses the 3D
/// toy shows, so as the parts pull apart in 3D they pull apart here too.
class BlueprintPainter extends CustomPainter {
  final BlueprintWriter blueprint;
  final bool night;

  /// The page's text style, for the parts' names.
  final TextStyle text;

  BlueprintPainter(this.blueprint, {required this.night, required this.text})
    : super(repaint: blueprint);

  static final Map<(String, int, String?), TextPainter> _labelCache = {};

  static TextPainter _labelFor(String name, Color ink, TextStyle base) {
    final key = (name, ink.toARGB32(), base.fontFamily);
    final cached = _labelCache[key];
    if (cached != null) return cached;
    if (_labelCache.length >= 64) {
      for (final p in _labelCache.values) {
        p.dispose();
      }
      _labelCache.clear();
    }
    return _labelCache[key] = TextPainter(
      text: TextSpan(
        text: name.toUpperCase(),
        style: base.copyWith(
          color: ink,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  static const _day = (
    paper: Color(0xFF1F4E8C),
    grid: Color(0x33FFFFFF),
    ink: Color(0xFFF2F6FF),
  );
  static const _night = (
    paper: Color(0xFF0E2547),
    grid: Color(0x26FFFFFF),
    ink: Color(0xFFDCE8FF),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final colours = night ? _night : _day;
    final frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(14),
    );
    canvas.drawRRect(frame, Paint()..color = colours.paper);
    canvas.save();
    canvas.clipRRect(frame);
    final grid = Paint()
      ..color = colours.grid
      ..strokeWidth = 1;
    for (var x = 16.0; x < size.width; x += 16) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 16.0; y < size.height; y += 16) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final toy = blueprint.toy;
    if (toy != null) _drawToy(canvas, size, toy.root, toy.parts, colours.ink);
    canvas.restore();
  }

  void _drawToy(
    Canvas canvas,
    Size size,
    Node root,
    Map<String, Node> parts,
    Color ink,
  ) {
    final inverse = vm.Matrix4.inverted(root.globalTransform);
    final names = {for (final e in parts.entries) e.value: e.key};
    vm.Vector3 local(Node node) =>
        (inverse * node.globalTransform).getTranslation();
    // The parts' pivots and the toy's foot, fitted to the paper with room for the names.
    final spots = [vm.Vector3.zero(), for (final n in parts.values) local(n)];
    var left = 0.0, right = 0.0, low = 0.0, high = 0.0;
    for (final p in spots) {
      left = math.min(left, p.x);
      right = math.max(right, p.x);
      low = math.min(low, p.y);
      high = math.max(high, p.y);
    }
    final room = Rect.fromLTRB(70, 24, size.width - 70, size.height - 26);
    final scale = math.min(
      room.width / math.max(right - left, 0.6),
      room.height / math.max(high - low, 0.6),
    );
    final middle = Offset((left + right) / 2, (low + high) / 2);
    Offset place(vm.Vector3 p) =>
        room.center +
        Offset((p.x - middle.dx) * scale, -(p.y - middle.dy) * scale);

    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final faint = Paint()
      ..color = ink.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    final foot = place(vm.Vector3.zero());
    canvas.drawLine(
      Offset(18, foot.dy),
      Offset(size.width - 18, foot.dy),
      faint,
    );
    final points = {
      for (final e in parts.entries) e.key: place(local(e.value)),
    };
    for (final MapEntry(key: name, value: node) in parts.entries) {
      var up = node.parent;
      while (up != null && !names.containsKey(up) && !identical(up, root)) {
        up = up.parent;
      }
      final from = up == null || identical(up, root)
          ? foot
          : points[names[up]]!;
      _dashed(canvas, from, points[name]!, faint);
    }
    // Each name goes beside its pivot where it clears the names already drawn: to the right, to
    // the left, then a line lower or higher.
    final taken = <Rect>[];
    final dot = Paint()..color = ink;
    for (final MapEntry(key: name, value: point) in points.entries) {
      canvas
        ..drawCircle(point, 6, line)
        ..drawCircle(point, 1.6, dot);
      final label = _labelFor(name, ink, text);
      final fitsRight = point.dx < size.width - label.width - 24;
      final fitsLeft = point.dx > label.width + 24;
      final spots = [
        for (final dy in [0.0, label.height + 2, -label.height - 2])
          for (final right in [fitsRight, !fitsRight])
            if (right ? fitsRight || !fitsLeft : fitsLeft)
              Offset(
                right ? point.dx + 10 : point.dx - 10 - label.width,
                point.dy - label.height / 2 + dy,
              ),
      ];
      final at = spots.firstWhere(
        (spot) => !taken.any((rect) => rect.overlaps(spot & label.size)),
        orElse: () => spots.first,
      );
      taken.add(at & label.size);
      label.paint(canvas, at);
    }
  }

  void _dashed(Canvas canvas, Offset from, Offset to, Paint paint) {
    final length = (to - from).distance;
    if (length < 1) return;
    final step = (to - from) / length;
    for (var d = 0.0; d < length; d += 7) {
      canvas.drawLine(
        from + step * d,
        from + step * math.min(d + 4, length),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(BlueprintPainter old) =>
      !identical(old.blueprint, blueprint) ||
      old.night != night ||
      old.text != text;
}
