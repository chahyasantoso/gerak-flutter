/// Throws unless [ms] is a finite number above 0.
void checkMs(String name, double ms) {
  if (!(ms > 0 && ms.isFinite)) {
    throw RangeError('$name: ms must be a finite number above 0.');
  }
}

/// Throws unless every number given is finite, so a bad param fails loudly instead of drawing NaN.
void checkFinite(String name, Map<String, double> numbers) {
  // Moves check their params every frame: the values are read without building an entry each.
  for (final value in numbers.values) {
    if (value.isFinite) continue;
    for (final MapEntry(:key, :value) in numbers.entries) {
      checkNumber(name, key, value);
    }
  }
}

/// Throws unless [value], the param [key], is finite: [checkFinite] for one number, with no map
/// to build on each frame.
void checkNumber(String name, String key, double value) {
  if (!value.isFinite) {
    throw RangeError('$name: $key must be a finite number.');
  }
}
