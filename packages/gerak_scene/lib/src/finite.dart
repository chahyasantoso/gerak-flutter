/// [value], or [fallback] when a pose leaves it out or it isn't a number.
double finiteOr(double? value, double fallback) =>
    value != null && value.isFinite ? value : fallback;
