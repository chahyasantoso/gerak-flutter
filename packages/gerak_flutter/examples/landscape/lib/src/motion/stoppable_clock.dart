import 'package:gerak_flutter/gerak_flutter.dart';

/// Passes [clock] through until [stop], after which the engine is never woken again, so a stage
/// that is disposed mid-motion writes nothing to its disposed writer.
final class StoppableClock implements Clock {
  final Clock _clock;
  bool _stopped = false;

  StoppableClock(this._clock);

  @override
  double now() => _clock.now();

  @override
  void schedule(void Function() tick) => _clock.schedule(() {
    if (!_stopped) tick();
  });

  void stop() => _stopped = true;
}
