import 'dart:math' as math;

/// Default pull towards the goal per second squared, per unit away.
const double springStiffness = 170;

/// Default drag on the speed per second.
const double springDamping = 26;
const double _rest = 1e-4;

/// A unit-mass spring: pull towards its goal per second squared, and drag on its speed per second.
final class SpringOptions {
  /// Pull towards the goal per second squared, per unit away; above 0.
  final double stiffness;

  /// Drag on the speed per second; 0 or above.
  final double damping;
  const SpringOptions({
    this.stiffness = springStiffness,
    this.damping = springDamping,
  });
}

/// Where a spring is from its goal, and how fast it moves, in units and units a second.
final class SpringState {
  /// How far the spring is from its goal, in units.
  final double offset;

  /// How fast it moves, in units per second.
  final double speed;
  const SpringState(this.offset, this.speed);
}

void _check(SpringOptions options) {
  if (!(options.stiffness > 0) || !(options.damping >= 0)) {
    throw RangeError(
      'spring: stiffness must be above 0 and damping at least 0.',
    );
  }
}

/// Where a spring is, [seconds] after it left [offset] from its goal at [speed], and how fast it goes.
SpringState spring(
  double offset,
  double speed,
  double seconds,
  SpringOptions options,
) {
  _check(options);
  if (seconds == 0) return SpringState(offset, speed);
  final natural = math.sqrt(options.stiffness);
  final ratio = options.damping / (2 * natural);
  if (ratio < 1) {
    final ringing = natural * math.sqrt(1 - ratio * ratio);
    final decay = math.exp(-ratio * natural * seconds);
    final cos = math.cos(ringing * seconds);
    final sin = math.sin(ringing * seconds);
    final b = (speed + ratio * natural * offset) / ringing;
    return SpringState(
      decay * (offset * cos + b * sin),
      decay *
          ((b * ringing - ratio * natural * offset) * cos -
              (offset * ringing + ratio * natural * b) * sin),
    );
  }
  if (ratio == 1) {
    final decay = math.exp(-natural * seconds);
    final b = speed + natural * offset;
    return SpringState(
      (offset + b * seconds) * decay,
      (b - natural * (offset + b * seconds)) * decay,
    );
  }
  final root = natural * math.sqrt(ratio * ratio - 1);
  final fast = -ratio * natural - root;
  final slow = -natural / (ratio + math.sqrt(ratio * ratio - 1));
  final a = (speed - slow * offset) / (fast - slow);
  final b = offset - a;
  return SpringState(
    a * math.exp(fast * seconds) + b * math.exp(slow * seconds),
    a * fast * math.exp(fast * seconds) + b * slow * math.exp(slow * seconds),
  );
}

/// Seconds until what a spring was doing shrinks below [rest] of its size, at half its decay rate to cover ringing.
double springMemory(SpringOptions options, double rest) {
  _check(options);
  final natural = math.sqrt(options.stiffness);
  final ratio = options.damping / (2 * natural);
  final rate = ratio < 1
      ? ratio * natural
      : natural / (ratio + math.sqrt(ratio * ratio - 1));
  return rate > 0 ? math.log(1 / rest) / (rate / 2) : double.infinity;
}

/// Milliseconds until a spring from [offset] at [speed] lands on its goal.
double springLanding(double offset, double speed, SpringOptions options) {
  _check(options);
  return offset == 0 && speed == 0 ? 0 : springMemory(options, _rest) * 1000;
}
