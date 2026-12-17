import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show Timeline;

import '../look.dart';

/// The 360 tour's bar, in the shop's look: a round play and pause button, a track to drag or tap
/// to a point of the turn, and how far round the toy has turned, in degrees. Dragging or tapping
/// the track pauses the tour there. It listens to [timeline] while it is shown.
class TourBar extends StatefulWidget {
  final Timeline timeline;
  final ShopLook look;

  const TourBar({super.key, required this.timeline, required this.look});

  @override
  State<TourBar> createState() => _TourBarState();
}

/// The thumb's radius; the track is inset by it at both ends.
const _thumb = 9.0;

class _TourBarState extends State<TourBar> {
  void Function()? _off;
  late double _time;

  Timeline get _timeline => widget.timeline;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(TourBar old) {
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
    setState(() {});
  }

  void _seek(double time) {
    _timeline
      ..pause()
      ..seek(time.clamp(0, _timeline.ms));
  }

  void _seekTo(double dx, double width) {
    final span = width - _thumb * 2;
    _seek(span <= 0 ? 0 : ((dx - _thumb) / span).clamp(0, 1) * _timeline.ms);
  }

  /// How far round [time] is, in whole degrees.
  int _degreesAt(double time) {
    final ms = _timeline.ms;
    return ms <= 0 ? 0 : (time.clamp(0, ms) / ms * 360).round();
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final playing = _timeline.playing;
    final ms = _timeline.ms;
    final share = ms <= 0 ? 0.0 : (_time / ms).clamp(0.0, 1.0);
    final degrees = _degreesAt(_time);
    final step = ms / 24;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: look.chip,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: playing ? 'Pause the tour' : 'Play the tour',
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey<String>('tour play'),
                behavior: HitTestBehavior.opaque,
                onTap: _toggle,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: look.accent,
                    shape: BoxShape.circle,
                  ),
                  child: CustomPaint(
                    painter: _PlayPainter(playing: playing, ink: look.onAccent),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                slider: true,
                label: 'Turn',
                value: '$degrees degrees',
                increasedValue: '${_degreesAt(_time + step)} degrees',
                decreasedValue: '${_degreesAt(_time - step)} degrees',
                onIncrease: () => _seek(_time + step),
                onDecrease: () => _seek(_time - step),
                excludeSemantics: true,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    return GestureDetector(
                      key: const ValueKey<String>('tour track'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _seekTo(d.localPosition.dx, width),
                      onHorizontalDragStart: (d) =>
                          _seekTo(d.localPosition.dx, width),
                      onHorizontalDragUpdate: (d) =>
                          _seekTo(d.localPosition.dx, width),
                      child: SizedBox(
                        height: 44,
                        child: CustomPaint(
                          painter: _TrackPainter(
                            share: share,
                            track: look.line,
                            played: look.accent,
                            thumb: look.card,
                            shadow: look.shadow,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 12),
            ExcludeSemantics(
              child: SizedBox(
                width: 40,
                child: Text(
                  '$degrees°',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: look.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A play triangle, or two pause bars while [playing].
class _PlayPainter extends CustomPainter {
  final bool playing;
  final Color ink;

  const _PlayPainter({required this.playing, required this.ink});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = ink;
    final c = size.center(Offset.zero);
    if (playing) {
      for (final dx in const [-4.5, 4.5]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c + Offset(dx, 0), width: 4.5, height: 15),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
    } else {
      // Right of the centre, so the triangle looks centred.
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - 5, c.dy - 8)
          ..lineTo(c.dx + 8, c.dy)
          ..lineTo(c.dx - 5, c.dy + 8)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PlayPainter old) =>
      old.playing != playing || old.ink != ink;
}

/// The track: a soft line, the part turned so far, and a round thumb at [share] (0..1).
class _TrackPainter extends CustomPainter {
  final double share;
  final Color track, played, thumb, shadow;

  const _TrackPainter({
    required this.share,
    required this.track,
    required this.played,
    required this.thumb,
    required this.shadow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    const left = _thumb;
    final right = size.width - _thumb;
    final x = left + (right - left) * share;
    final line = Paint()
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(left, y), Offset(right, y), line..color = track)
      ..drawLine(Offset(left, y), Offset(x, y), line..color = played)
      ..drawCircle(
        Offset(x, y + 1),
        _thumb,
        Paint()
          ..color = shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      )
      ..drawCircle(Offset(x, y), _thumb, Paint()..color = thumb)
      ..drawCircle(Offset(x, y), _thumb - 4, Paint()..color = played);
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.share != share ||
      old.track != track ||
      old.played != played ||
      old.thumb != thumb ||
      old.shadow != shadow;
}
