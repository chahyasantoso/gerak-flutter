import 'helix_effect.dart';
import 'helix_event.dart';
import 'helix_state.dart';

typedef HelixStep = ({HelixState state, HelixEffect effect});

/// How far past either end a drag can pull, in items, before it stops.
const overscroll = 0.4;

/// How many items a release coasts per item per second of speed.
const coast = 0.3;

/// The helix's state machine: the next state and what to show, for each event. Pure: no clock,
/// no widgets, no gerak.
HelixStep transition(HelixState state, HelixEvent event) => switch ((
  state,
  event,
)) {
  (Browsing(:final count, :final target), DragBy(:final items)) => _spin(
    state,
    Browsing(
      count,
      target: (target + items).clamp(-overscroll, count - 1 + overscroll),
    ),
    follow: true,
  ),
  (Browsing(:final count, :final target), Release(:final itemsPerSecond)) =>
    _spin(
      state,
      Browsing(count, target: _snap(target + itemsPerSecond * coast, count)),
    ),
  (Browsing(:final count), Focus(:final index))
      when index >= 0 && index < count =>
    (state: Browsing(count, target: index.toDouble()), effect: Picked(index)),
  (Browsing(:final count, :final target), StepBy(:final by)) => _spin(
    state,
    Browsing(count, target: _snap(target.roundToDouble() + by, count)),
  ),
  (Browsing(:final count, :final target), ToggleTour()) => (
    state: Touring(count, resume: _snap(target, count)),
    effect: TourStarted(_snap(target, count).toInt()),
  ),
  (Touring(:final count, :final resume), ToggleTour()) => (
    state: Browsing(count, target: resume),
    effect: TourEnded(resume),
  ),
  _ => (state: state, effect: const Unchanged()),
};

/// The nearest card's spin, within the list.
double _snap(double spin, int count) =>
    spin.roundToDouble().clamp(0, (count - 1).toDouble());

HelixStep _spin(HelixState from, Browsing to, {bool follow = false}) =>
    from is Browsing && from.target == to.target
    ? (state: from, effect: const Unchanged())
    : (state: to, effect: SpinTo(to.target, follow: follow));
