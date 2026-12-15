/// Throws unless [ms] is a finite number above 0.
void checkMs(String name, double ms) {
  if (!(ms > 0 && ms.isFinite)) {
    throw RangeError('$name: ms must be a finite number above 0.');
  }
}

/// Throws unless every number given is finite, so a bad param fails loudly instead of drawing NaN.
void checkFinite(String name, Map<String, double> numbers) {
  for (final MapEntry(:key, :value) in numbers.entries) {
    if (!value.isFinite) {
      throw RangeError('$name: $key must be a finite number.');
    }
  }
}
