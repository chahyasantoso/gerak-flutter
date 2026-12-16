import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Timeline;

/// A playback bar for [timeline]: a play and pause button, a track to drag or tap to a scene time,
/// and the time in ms. Dragging or tapping the track pauses the timeline and seeks it. The bar
/// listens to the timeline while it is shown and stops when it is removed. Place it yourself, for
/// example at the bottom of a [Stack]. It is drawn by hand, with no Material.
class Scrubber extends StatefulWidget {
  /// The timeline this scrubber plays, pauses and seeks.
  final Timeline timeline;

  /// How far one step of a screen reader's increase or decrease moves, in ms. Default: a
  /// hundredth of the timeline.
  final double? step;

  const Scrubber({super.key, required this.timeline, this.step});

  @override
  State<Scrubber> createState() => _ScrubberState();
}

class _ScrubberState extends State<Scrubber> {
  static const _background = Color(0xE6121212);
  static const _ink = Color(0xFFFFFFFF);
  static const _text = TextStyle(
    color: _ink,
    fontSize: 12,
    height: 1,
    fontFamily: 'monospace',
  );

  void Function()? _off;
  late double _time;

  Timeline get _timeline => widget.timeline;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(Scrubber old) {
    super.didUpdateWidget(old);
    if (!identical(old.timeline, widget.timeline)) {
      _off?.call();
      _listen();
    }
  }

  @override
  void dispose() {
    _off?.call();
    super.dispose();
  }

  void _listen() {
    _time = _timeline.time;
    _off = _timeline.onTime((time) {
      if (mounted) setState(() => _time = time);
    });
  }

  void _toggle() {
    if (_timeline.playing) {
      _timeline.pause();
    } else {
      _timeline.play();
    }
  }

  void _seek(double time) {
    _timeline.pause();
    _timeline.seek(time);
  }

  /// Seeks to where [dx] falls on the drawn track, which is inset by the thumb's radius.
  void _seekTo(double dx, double width) {
    final span = width - _thumb * 2;
    _seek(span <= 0 ? 0 : ((dx - _thumb) / span).clamp(0, 1) * _timeline.ms);
  }

  @override
  Widget build(BuildContext context) {
    final playing = _timeline.playing;
    final ms = _timeline.ms;
    final step = widget.step ?? ms / 100;
    final shown = _time.round();
    return DecoratedBox(
      decoration: const BoxDecoration(color: _background),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          spacing: 8,
          children: [
            Semantics(
              button: true,
              label: playing ? 'Pause' : 'Play',
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('gerak scrubber button'),
                behavior: HitTestBehavior.opaque,
                onTap: _toggle,
                child: SizedBox.square(
                  dimension: 24,
                  child: CustomPaint(
                    painter: _ButtonPainter(playing: playing, color: _ink),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                slider: true,
                label: 'Scene time in ms',
                value: '$shown',
                increasedValue: '${(_time + step).clamp(0, ms).round()}',
                decreasedValue: '${(_time - step).clamp(0, ms).round()}',
                onIncrease: () => _seek((_time + step).clamp(0, ms)),
                onDecrease: () => _seek((_time - step).clamp(0, ms)),
                excludeSemantics: true,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    return GestureDetector(
                      key: const ValueKey('gerak scrubber track'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _seekTo(d.localPosition.dx, width),
                      onHorizontalDragStart: (d) =>
                          _seekTo(d.localPosition.dx, width),
                      onHorizontalDragUpdate: (d) =>
                          _seekTo(d.localPosition.dx, width),
                      child: SizedBox(
                        height: 24,
                        child: CustomPaint(
                          painter: _TrackPainter(
                            progress: ms <= 0 ? 0 : (_time / ms).clamp(0, 1),
                            color: _ink,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            ExcludeSemantics(child: Text('$shown ms', style: _text)),
          ],
        ),
      ),
    );
  }
}

/// A play triangle, or two pause bars while [playing].
class _ButtonPainter extends CustomPainter {
  final bool playing;
  final Color color;

  const _ButtonPainter({required this.playing, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = size.width;
    final h = size.height;
    if (playing) {
      final bar = w * 0.22;
      final radius = Radius.circular(bar / 3);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.22, h * 0.2, bar, h * 0.6),
            radius,
          ),
          paint,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.56, h * 0.2, bar, h * 0.6),
            radius,
          ),
          paint,
        );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.28, h * 0.18)
          ..lineTo(w * 0.82, h * 0.5)
          ..lineTo(w * 0.28, h * 0.82)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ButtonPainter old) =>
      old.playing != playing || old.color != color;
}

/// The track: a faint line, the part played so far, and a round thumb at [progress] (0..1).
const _thumb = 6.0;

class _TrackPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _TrackPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    const left = _thumb;
    final right = size.width - _thumb;
    final x = left + (right - left) * progress;
    final line = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(
        Offset(left, y),
        Offset(right, y),
        line..color = color.withValues(alpha: 0.3),
      )
      ..drawLine(Offset(left, y), Offset(x, y), line..color = color)
      ..drawCircle(Offset(x, y), _thumb, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.progress != progress || old.color != color;
}
