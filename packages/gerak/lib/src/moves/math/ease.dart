import 'dart:math' as math;

import 'spring.dart';

/// A curve from progress 0 to 1 onto eased progress, 0 at 0 and 1 at 1; back and elastic overshoot.
typedef Ease = double Function(double u);

/// Which end of a curve is slow: `in` starts slow, `out` ends slow, `inOut` does both.
enum EaseDirection { inward, outward, inOut }

const double _back = 1.70158;

Ease _out(Ease curve) =>
    (u) => 1 - curve(1 - u);
Ease _inOut(Ease curve) =>
    (u) => u < 0.5 ? curve(2 * u) / 2 : 1 - curve(2 - 2 * u) / 2;

double _linear(double u) => u;
double _sineIn(double u) => 1 - math.cos((u * math.pi) / 2);
double _sineOut(double u) => 1 - _sineIn(1 - u);
double _sineInOut(double u) =>
    u < 0.5 ? _sineIn(2 * u) / 2 : 1 - _sineIn(2 - 2 * u) / 2;
double _quadIn(double u) => u * u;
double _quadOut(double u) => 1 - _quadIn(1 - u);
double _quadInOut(double u) =>
    u < 0.5 ? _quadIn(2 * u) / 2 : 1 - _quadIn(2 - 2 * u) / 2;
double _cubicIn(double u) => u * u * u;
double _cubicOut(double u) => 1 - _cubicIn(1 - u);
double _cubicInOut(double u) =>
    u < 0.5 ? _cubicIn(2 * u) / 2 : 1 - _cubicIn(2 - 2 * u) / 2;
double _quartIn(double u) => u * u * u * u;
double _quartOut(double u) => 1 - _quartIn(1 - u);
double _quartInOut(double u) =>
    u < 0.5 ? _quartIn(2 * u) / 2 : 1 - _quartIn(2 - 2 * u) / 2;
double _expoIn(double u) => u == 0 ? 0 : math.pow(2, 10 * u - 10).toDouble();
double _expoOut(double u) => 1 - _expoIn(1 - u);
double _expoInOut(double u) =>
    u < 0.5 ? _expoIn(2 * u) / 2 : 1 - _expoIn(2 - 2 * u) / 2;
double _backIn(double u) => u * u * ((_back + 1) * u - _back);
double _backOut(double u) => 1 - _backIn(1 - u);
double _backInOut(double u) =>
    u < 0.5 ? _backIn(2 * u) / 2 : 1 - _backIn(2 - 2 * u) / 2;
double _bounceOut(double u) {
  const n = 7.5625;
  if (u < 1 / 2.75) return n * u * u;
  if (u < 2 / 2.75) return n * math.pow(u - 1.5 / 2.75, 2) + 0.75;
  if (u < 2.5 / 2.75) return n * math.pow(u - 2.25 / 2.75, 2) + 0.9375;
  return n * math.pow(u - 2.625 / 2.75, 2) + 0.984375;
}

double _bounceIn(double u) => 1 - _bounceOut(1 - u);

double _elasticOut(double u) => u == 0 || u == 1
    ? u
    : math.pow(2, -10 * u) * math.sin((u * 10 - 0.75) * ((2 * math.pi) / 3)) +
          1;

/// A back curve that pulls back by [amount] before it goes ([EaseDirection.inward]), overshoots by it as it
/// ends ([EaseDirection.outward]), or both ([EaseDirection.inOut]); `amount: 0` is the cubic.
Ease backEase({required double amount, required EaseDirection direction}) {
  if (!(amount >= 0)) {
    throw RangeError('backEase: amount must be at least 0.');
  }
  double curve(double u) => u * u * ((amount + 1) * u - amount);
  switch (direction) {
    case EaseDirection.inward:
      return curve;
    case EaseDirection.outward:
      return _out(curve);
    case EaseDirection.inOut:
      return _inOut(curve);
  }
}

const double _settled = 0.001;

/// A spring from 0 settling on 1, fitted to the span; lower `damping` rings more. As `easeTo`'s
/// `ease` it overshoots and settles within `ms`.
Ease springEase(SpringOptions options) {
  final settle = springMemory(options, _settled) / 2;
  if (!settle.isFinite) {
    throw RangeError('springEase: damping must be above 0.');
  }
  final left = spring(-1, 0, settle, options).offset;
  return (u) => u <= 0
      ? 0
      : u >= 1
      ? 1
      : 1 + spring(-1, 0, u * settle, options).offset - u * left;
}

/// A CSS `cubic-bezier(x1, y1, x2, y2)` curve from (0, 0) to (1, 1): [x1] and [x2] in [0, 1], [y1] and [y2]
/// may overshoot.
Ease cubicBezier(double x1, double y1, double x2, double y2) {
  if (![x1, x2].every((x) => x >= 0 && x <= 1)) {
    throw RangeError('cubicBezier: x1 and x2 must be in [0, 1].');
  }
  if (!y1.isFinite || !y2.isFinite) {
    throw RangeError('cubicBezier: y1 and y2 must be finite.');
  }
  ({double a, double b, double c}) coefficients(double p1, double p2) {
    final c = 3 * p1;
    final b = 3 * (p2 - p1) - c;
    return (a: 1 - c - b, b: b, c: c);
  }

  final xk = coefficients(x1, x2);
  final yk = coefficients(y1, y2);
  double sample(({double a, double b, double c}) k, double t) =>
      ((k.a * t + k.b) * t + k.c) * t;
  double slope(double t) => (3 * xk.a * t + 2 * xk.b) * t + xk.c;
  double solve(double u) {
    var t = u;
    for (var i = 0; i < 8; i++) {
      final error = sample(xk, t) - u;
      final d = slope(t);
      if (d.abs() < 1e-6) break;
      final next = t - error / d;
      if (!(next >= 0 && next <= 1)) break;
      if ((next - t).abs() < 1e-12) return next;
      t = next;
    }
    double lo = 0;
    double hi = 1;
    t = u;
    for (var i = 0; i < 60; i++) {
      final error = sample(xk, t) - u;
      if (error < 0) {
        lo = t;
      } else {
        hi = t;
      }
      t = (lo + hi) / 2;
    }
    return t;
  }

  return (u) {
    if (u <= 0) return 0;
    if (u >= 1) return 1;
    return sample(yk, solve(u));
  };
}

/// `linear`, `sine*`, `quad*`, `cubic*`, `quart*`, `expo*`, `back*` (`In`/`Out`/`InOut`),
/// `elasticOut`, `bounceIn`, `bounceOut`. `In` starts slow, `Out` ends slow, `InOut` does both.
abstract final class Eases {
  /// Even speed from start to end.
  static const Ease linear = _linear;

  /// Starts slow on a sine.
  static const Ease sineIn = _sineIn;

  /// Ends slow on a sine.
  static const Ease sineOut = _sineOut;

  /// Slow at both ends on a sine.
  static const Ease sineInOut = _sineInOut;

  /// Starts slow, t squared.
  static const Ease quadIn = _quadIn;

  /// Ends slow, t squared.
  static const Ease quadOut = _quadOut;

  /// Slow at both ends, t squared.
  static const Ease quadInOut = _quadInOut;

  /// Starts slow, t cubed.
  static const Ease cubicIn = _cubicIn;

  /// Ends slow, t cubed.
  static const Ease cubicOut = _cubicOut;

  /// Slow at both ends, t cubed.
  static const Ease cubicInOut = _cubicInOut;

  /// Starts slow, t to the fourth.
  static const Ease quartIn = _quartIn;

  /// Ends slow, t to the fourth.
  static const Ease quartOut = _quartOut;

  /// Slow at both ends, t to the fourth.
  static const Ease quartInOut = _quartInOut;

  /// Starts very slow, exponential.
  static const Ease expoIn = _expoIn;

  /// Ends very slow, exponential.
  static const Ease expoOut = _expoOut;

  /// Very slow at both ends, exponential.
  static const Ease expoInOut = _expoInOut;

  /// Pulls back a little before it goes.
  static const Ease backIn = _backIn;

  /// Overshoots a little as it ends.
  static const Ease backOut = _backOut;

  /// Pulls back at the start and overshoots at the end.
  static const Ease backInOut = _backInOut;

  /// Rings past the end and settles, like a plucked string.
  static const Ease elasticOut = _elasticOut;

  /// Bounces to rest at the end.
  static const Ease bounceOut = _bounceOut;

  /// Bounces away from the start.
  static const Ease bounceIn = _bounceIn;
}
