import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../state/workout_controller.dart';
import 'palette.dart';

const _font = 'Unbounded';
const _recolourMs = 420.0;

/// The name of the exercise, or of the rest, and a line under it on what comes.
class SceneTitle extends StatelessWidget {
  final Phase phase;
  final GroundLook look;

  const SceneTitle({super.key, required this.phase, required this.look});

  @override
  Widget build(BuildContext context) {
    final (title, note) = switch (phase) {
      Working(:final exercise) => (
        exercise.label,
        '${Plan.repsPerSet} reps, then rest',
      ),
      Resting(:final upNext) => ('Rest', 'Next: ${upNext.label}'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwapText(
          title,
          textAlign: TextAlign.start,
          style: TextStyle(
            fontFamily: _font,
            fontWeight: FontWeight.w800,
            fontSize: 40,
            height: 1.1,
            color: look.ink,
          ),
        ),
        const SizedBox(height: 4),
        _Recoloured(
          color: look.ink,
          builder: (color) => Text(
            note,
            style: TextStyle(
              fontFamily: _font,
              fontWeight: FontWeight.w500,
              fontSize: 14,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// The big button, and the small one that says who counts.
class Controls extends StatelessWidget {
  final Phase phase;
  final Pace pace;
  final GroundLook look;
  final VoidCallback onPress;
  final VoidCallback onTogglePace;

  const Controls({
    super.key,
    required this.phase,
    required this.pace,
    required this.look,
    required this.onPress,
    required this.onTogglePace,
  });

  @override
  Widget build(BuildContext context) {
    final label = switch (phase) {
      Working() => 'Rep',
      Resting() => 'Skip rest',
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: _Press(
                key: const ValueKey('press'),
                name: 'press',
                label: label,
                onTap: onPress,
                child: _Pill(
                  look: look,
                  builder: (color) => Text(
                    label,
                    style: TextStyle(
                      fontFamily: _font,
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                      color: color,
                    ),
                  ),
                ),
              ),
            ),
            _Press(
              key: const ValueKey('pace'),
              name: 'pace',
              label: switch (pace) {
                Pace.playing => 'Stop counting by itself',
                Pace.byHand => 'Count by itself',
              },
              onTap: onTogglePace,
              child: SizedBox(
                width: 68,
                child: _Pill(
                  look: look,
                  builder: (color) => CustomPaint(
                    size: const Size.square(20),
                    painter: _PacePainter(pace, color),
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

class _Pill extends StatelessWidget {
  final GroundLook look;
  final Widget Function(Color onInk) builder;

  const _Pill({required this.look, required this.builder});

  @override
  Widget build(BuildContext context) => _Recoloured(
    color: look.ink,
    builder: (ink) => DecoratedBox(
      decoration: ShapeDecoration(color: ink, shape: const StadiumBorder()),
      child: SizedBox(
        height: 68,
        child: Center(
          child: _Recoloured(color: look.onInk, builder: builder),
        ),
      ),
    ),
  );
}

/// Eases to a new colour when the ground changes.
class _Recoloured extends StatelessWidget {
  final Color color;
  final Widget Function(Color color) builder;

  const _Recoloured({required this.color, required this.builder});

  @override
  Widget build(BuildContext context) => EasedValue.color(
    value: color,
    ms: _recolourMs,
    builder: (context, shown, _) => builder(shown),
  );
}

/// A button that gives under the finger. It acts as the finger lands, so a rep is felt at once.
class _Press extends StatefulWidget {
  final String name;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  const _Press({
    super.key,
    required this.name,
    required this.label,
    required this.onTap,
    required this.child,
  });

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> with GerakOwner {
  late final _give = own(GerakStageScope.of(context).engine, const {
    'scale': 1,
  }, name: widget.name);

  void _down() {
    _give.springTo({'scale': .93}, stiffness: 700, damping: 34);
    widget.onTap();
  }

  void _up() => _give.springTo({'scale': 1}, stiffness: 420, damping: 16);

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    excludeSemantics: true,
    onTap: widget.onTap,
    child: Listener(
      onPointerDown: (_) => _down(),
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _up(),
      child: Moved(node: _give.gerakNode, child: widget.child),
    ),
  );
}

/// Two bars while the demo counts by itself, a triangle while it waits.
class _PacePainter extends CustomPainter {
  final Pace pace;
  final Color color;

  const _PacePainter(this.pace, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    switch (pace) {
      case Pace.playing:
        final bar = Size(size.width * .3, size.height);
        for (final x in [size.width * .1, size.width * .6]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Offset(x, 0) & bar,
              const Radius.circular(3),
            ),
            fill,
          );
        }
      case Pace.byHand:
        canvas.drawPath(
          Path()
            ..moveTo(size.width * .18, 0)
            ..lineTo(size.width, size.height / 2)
            ..lineTo(size.width * .18, size.height)
            ..close(),
          fill,
        );
    }
  }

  @override
  bool shouldRepaint(_PacePainter old) =>
      old.pace != pace || old.color != color;
}
