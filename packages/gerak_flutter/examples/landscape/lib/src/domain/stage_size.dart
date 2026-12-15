import 'dart:math' as math;

/// The loop every move divides into, so the scene at the end matches the start exactly.
const double loopMs = 12000;

/// One full turn, in radians.
const double tau = math.pi * 2;

/// The scene's own size, in logical pixels; the page scales it to fit.
const double stageWidth = 1280;
const double stageHeight = 720;

/// Where the lake starts, and how tall it is.
const double lakeTop = 525;
const double lakeHeight = stageHeight - lakeTop;
