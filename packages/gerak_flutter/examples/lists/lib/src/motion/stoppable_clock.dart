import 'package:gerak_flutter/gerak_flutter.dart';

/// Passes [clock] through until [stop], after which the engine is never woken again, so a stage
/// that is disposed mid-motion writes nothing to its disposed writer. A run started part way
/// through a frame is drawn at once when [clock] says so, as a [FrameClock] does.
final class StoppableClock implements FrameAwareClock {
  final Clock _clock;
  bool _stopped = false;

  StoppableClock(this._clock);

  @override
  double now() => _clock.now();

  @override
  void schedule(void Function() tick) => _clock.schedule(() {
    if (!_stopped) tick();
  });

  @override
  bool get midFrame =>
      !_stopped && _clock is FrameAwareClock && _clock.midFrame;

  void stop() => _stopped = true;
}
