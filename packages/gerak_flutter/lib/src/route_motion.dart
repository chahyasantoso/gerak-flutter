import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Pose;
import 'package:gerak/moves.dart' show Eases, GerakMotion, SpringOptions;

double _clamp01(double value) => value.isNaN ? 0.0 : value.clamp(0.0, 1.0);

double _interval(double t, double begin, double end) {
  if (t <= begin) return 0.0;
  if (t >= end) return 1.0;
  return (t - begin) / (end - begin);
}

Duration _durationFromSpring(SpringOptions spring) =>
    Duration(milliseconds: spring.settlesIn.round());

final Duration _defaultSpatialDuration = _durationFromSpring(
  GerakMotion.standardDefaults.spatial.slow,
);

final Duration _defaultSpatialNormalDuration = _durationFromSpring(
  GerakMotion.standardDefaults.spatial.normal,
);

final Duration _defaultEffectsDuration = _durationFromSpring(
  GerakMotion.standardDefaults.effects.slow,
);

const List<BoxShadow> _cupertinoLeadingShadow = <BoxShadow>[
  BoxShadow(
    color: Color(0x26000000),
    offset: Offset(-6.0, 0.0),
    blurRadius: 16.0,
  ),
];

/// Where in the transition the page that goes has gone, and the page that comes starts to show.
const double _pagesMeet = 0.35;

/// A frame of a transition that goes through a flat colour: the colour covers what lies under the
/// page, the page comes out of its veil, and goes under it again once another page covers it. Only
/// one page is drawn at a time, whole, and never through a layer.
RouteMotionFrame _veiledFrame(
  double open,
  double secondary,
  Color veil, {
  double x = 0.0,
  double y = 0.0,
  double scale = 1.0,
}) {
  final shown = open >= _pagesMeet && secondary < _pagesMeet;
  final seen =
      Eases.cubicOut(_interval(open, _pagesMeet, 1.0)) *
      (1.0 - Eases.cubicIn(_interval(secondary, 0.0, _pagesMeet)));
  final atRest = open >= 1.0 && secondary <= 0.0;
  return RouteMotionFrame(
    pose: <String, double>{
      'x': x,
      'y': y,
      'scale': scale,
      'opacity': shown ? 1.0 : 0.0,
    },
    veilColor: veil,
    veilOpacity: shown ? 1.0 - seen : 0.0,
    behindOpacity: atRest
        ? 0.0
        : Eases.cubicIn(_interval(open, 0.0, _pagesMeet)),
  );
}

RouteMotionFrame _calmFrame(double open, double secondary) {
  final opacity = (_clamp01(open) * (1.0 - _clamp01(secondary))).clamp(
    0.0,
    1.0,
  );
  return RouteMotionFrame(
    pose: <String, double>{
      'x': 0.0,
      'y': 0.0,
      'scale': 1.0,
      'opacity': opacity,
    },
  );
}

/// Direction or depth mode for [SharedAxisRouteMotion].
enum SharedAxisKind {
  /// Horizontal shared-axis translation along the X axis.
  horizontal,

  /// Vertical shared-axis translation along the Y axis.
  vertical,

  /// Depth shared-axis scaling along the Z axis.
  scaled,
}

/// Visual state evaluated for a route at a given `(open, secondary)` progress.
///
/// Combines a gerak [pose] (`x`, `y`, `scale`, `opacity`) with optional surface
/// effects ([scrimOpacity], [scrimColor], [shadows], and [borderRadius]) and a flat colour to fade
/// the page with ([veilColor], [veilOpacity], and [behindOpacity]).
final class RouteMotionFrame {
  /// Gerak pose with `x`, `y`, `scale`, and `opacity` channels.
  final Pose pose;

  /// Opacity of the transition scrim in `[0.0, 1.0]`.
  final double scrimOpacity;

  /// Base color of the transition scrim (alpha is driven by [scrimOpacity]).
  final Color scrimColor;

  /// Drop shadows painted behind the transitioning page surface.
  final List<BoxShadow> shadows;

  /// Corner radius clipped onto the transitioning page surface.
  final double borderRadius;

  /// The colour of the veil over the page and of the fill behind it.
  final Color veilColor;

  /// How strongly [veilColor] is drawn over the page, moving with it, in `[0.0, 1.0]`. On a page
  /// whose background is that colour it looks like a fade, and costs a plain rectangle where the
  /// pose's `opacity` costs a layer.
  final double veilOpacity;

  /// How strongly [veilColor] is drawn behind the page, over whatever lies under it, in
  /// `[0.0, 1.0]`.
  final double behindOpacity;

  /// Creates a [RouteMotionFrame] with [scrimOpacity], [veilOpacity] and [behindOpacity] clamped to
  /// `[0.0, 1.0]`.
  const RouteMotionFrame({
    required this.pose,
    double scrimOpacity = 0.0,
    this.scrimColor = const Color(0xFF000000),
    this.shadows = const <BoxShadow>[],
    double borderRadius = 0.0,
    this.veilColor = const Color(0x00000000),
    double veilOpacity = 0.0,
    double behindOpacity = 0.0,
  }) : scrimOpacity = scrimOpacity > 0.0
           ? (scrimOpacity < 1.0 ? scrimOpacity : 1.0)
           : 0.0,
       borderRadius = borderRadius > 0.0 ? borderRadius : 0.0,
       veilOpacity = veilOpacity > 0.0
           ? (veilOpacity < 1.0 ? veilOpacity : 1.0)
           : 0.0,
       behindOpacity = behindOpacity > 0.0
           ? (behindOpacity < 1.0 ? behindOpacity : 1.0)
           : 0.0;
}

/// Evaluates a [RouteMotionFrame] for a route transition frame.
///
/// - [open] is the route's primary animation progress in `[0, 1]` (`0` closed, `1` open).
/// - [secondary] is the covering route's animation progress in `[0, 1]` (`0` uncovered, `1` covered).
/// - [viewportSize] is the available viewport size in logical pixels.
/// - [calm] indicates reduced motion (WCAG 2.3.3).
typedef RouteMotionEvaluator = RouteMotionFrame Function({
  required double open,
  required double secondary,
  required Size viewportSize,
  required bool calm,
});

/// Declarative transition preset for [GerakPageRoute].
///
/// Use one of the built-in Material 3 or Cupertino presets—[RouteMotion.sharedAxis],
/// [RouteMotion.sharedAxisScaled], [RouteMotion.fadeThrough], [RouteMotion.cupertino],
/// [RouteMotion.predictiveBack]—or supply a custom evaluator via [RouteMotion.custom].
///
/// All built-in presets automatically switch to a fade-only transition with zero
/// spatial displacement, scaling, shadows, scrim, or corner rounding when
/// `calm: true` (honoring reduced motion / WCAG 2.3.3).
///
/// With the phone's "Remove animations" on, Flutter also shortens a page's transition to 5% of its
/// length, so the page appears at once.
///
/// The shared axis and fade-through presets fade a whole page, which a phone draws to the side first
/// on every frame. Give them a `veil`, the flat colour the pages lie on, and they fade by drawing
/// that colour over the page instead.
sealed class RouteMotion {
  /// Creates a [RouteMotion] base instance.
  const RouteMotion();

  /// Forward transition duration when pushing this route.
  Duration get duration;

  /// Reverse transition duration when popping this route.
  Duration get reverseDuration;

  /// Whether the page moves as a picture of itself, taken as the transition starts. A phone draws
  /// each letter again for every size it is seen at, so a live page that grows or shrinks has all its
  /// letters drawn again on every frame. The picture stands still: what moves inside the page waits
  /// for the end of the transition. A page that holds a platform view stays live, and so does every
  /// page on the web and under reduced motion.
  bool get picture => false;

  /// Evaluates the visual [RouteMotionFrame] at [open] and [secondary] progress
  /// for a viewport of [viewportSize].
  ///
  /// When [calm] is `true`, built-in presets return a fade-only frame with
  /// `x: 0`, `y: 0`, `scale: 1`, `borderRadius: 0`, `shadows: const []`, and
  /// `scrimOpacity: 0`.
  ///
  /// [dragged] says a finger moves the route now, as in a swipe back. [CupertinoRouteMotion] then
  /// keeps the page under the finger instead of easing its place; the other presets ignore it.
  RouteMotionFrame evaluate({
    required double open,
    required double secondary,
    required Size viewportSize,
    bool calm = false,
    bool dragged = false,
  });

  /// Material 3 shared-axis transition along [axis] (`Axis.horizontal` or `Axis.vertical`).
  ///
  /// The entering page slides `+travel -> 0` and fades in over `[0.35, 1.0]`.
  /// The covered page slides `0 -> -travel` and fades out over `[0.0, 0.35]`.
  /// With [veil], the pages' own flat colour, they fade through that colour.
  factory RouteMotion.sharedAxis(
    Axis axis, {
    Duration? duration,
    Duration? reverseDuration,
    double travel = 30.0,
    Color? veil,
  }) => SharedAxisRouteMotion(
    kind: switch (axis) {
      Axis.horizontal => SharedAxisKind.horizontal,
      Axis.vertical => SharedAxisKind.vertical,
    },
    duration: duration,
    reverseDuration: reverseDuration,
    travel: travel,
    veil: veil,
  );

  /// Material 3 shared-axis Z (scaled) transition.
  ///
  /// The entering page scales `0.8 -> 1.0` and fades in over `[0.35, 1.0]`.
  /// The covered page scales `1.0 -> 1.1` and fades out over `[0.0, 0.35]`.
  /// With [veil], the pages' own flat colour, they fade through that colour.
  ///
  /// The pages scale as pictures of themselves, see [picture], unless [live].
  factory RouteMotion.sharedAxisScaled({
    Duration? duration,
    Duration? reverseDuration,
    Color? veil,
    bool live = false,
  }) => SharedAxisRouteMotion(
    kind: SharedAxisKind.scaled,
    duration: duration,
    reverseDuration: reverseDuration,
    veil: veil,
    live: live,
  );

  /// Material 3 fade-through transition for unrelated destinations.
  ///
  /// The entering page remains invisible below `0.35`, then fades `0 -> 1`
  /// over `[0.35, 1.0]`. The covered page fades `1 -> 0` over `[0.0, 0.35]`.
  /// With [veil], the pages' own flat colour, they fade through that colour.
  ///
  /// The page keeps its size. Material also grows it a little as it comes: pass
  /// `scaleFrom: 0.92` for that. It then grows as a picture of itself, see
  /// [picture], unless [live].
  factory RouteMotion.fadeThrough({
    Duration? duration,
    Duration? reverseDuration,
    Color? veil,
    double scaleFrom = 1.0,
    bool live = false,
  }) => FadeThroughRouteMotion(
    duration: duration,
    reverseDuration: reverseDuration,
    veil: veil,
    scaleFrom: scaleFrom,
    live: live,
  );

  /// iOS-style horizontal push transition with parallax and dimming scrim.
  ///
  /// The entering page slides `viewportSize.width -> 0` with a leading-edge
  /// shadow while transitioning. The covered page shifts `0 -> -viewportSize.width / 3`
  /// under a dimming scrim of `secondary * maxScrimOpacity`.
  factory RouteMotion.cupertino({
    Duration? duration,
    Duration? reverseDuration,
    Color scrimColor = const Color(0xFF000000),
    double maxScrimOpacity = 0.12,
  }) => CupertinoRouteMotion(
    duration: duration,
    reverseDuration: reverseDuration,
    scrimColor: scrimColor,
    maxScrimOpacity: maxScrimOpacity,
  );

  /// Material 3 predictive-back transition.
  ///
  /// As `open` pulls `1 -> 0`, the page scales `1.0 -> minScale`, rounds its
  /// corners `0 -> radius`, shifts slightly inward, fades out in the closing
  /// tail `[0.0, 0.35]`, and paints a subtle scrim.
  ///
  /// The page scales as a picture of itself, see [picture], unless [live].
  factory RouteMotion.predictiveBack({
    Duration? duration,
    Duration? reverseDuration,
    double minScale = 0.9,
    double radius = 24.0,
    double maxScrimOpacity = 0.16,
    bool live = false,
  }) => PredictiveBackRouteMotion(
    duration: duration,
    reverseDuration: reverseDuration,
    minScale: minScale,
    radius: radius,
    maxScrimOpacity: maxScrimOpacity,
    live: live,
  );

  /// Custom route transition driven by [evaluate]. Pass [picture] for one that
  /// changes the page's size.
  factory RouteMotion.custom(
    RouteMotionEvaluator evaluate, {
    Duration duration = const Duration(milliseconds: 300),
    Duration? reverseDuration,
    bool picture = false,
  }) => CustomRouteMotion(
    evaluate,
    duration: duration,
    reverseDuration: reverseDuration,
    picture: picture,
  );
}

/// Material 3 shared-axis route transition (horizontal, vertical, or scaled).
final class SharedAxisRouteMotion extends RouteMotion {
  /// Axis mode for this shared-axis transition.
  final SharedAxisKind kind;

  /// Slide distance in logical pixels for horizontal and vertical modes.
  final double travel;

  /// The flat colour the pages fade through, or null to fade the pages themselves.
  final Color? veil;

  /// Whether the scaled page stays live instead of moving as a [picture].
  final bool live;

  final Duration? _duration;
  final Duration? _reverseDuration;

  /// Creates a [SharedAxisRouteMotion] for [kind] with optional [duration],
  /// [reverseDuration], [travel] distance and [veil].
  const SharedAxisRouteMotion({
    required this.kind,
    this._duration,
    this._reverseDuration,
    this.travel = 30.0,
    this.veil,
    this.live = false,
  });

  @override
  bool get picture => kind == SharedAxisKind.scaled && !live;

  @override
  Duration get duration => _duration ?? _defaultSpatialDuration;

  @override
  Duration get reverseDuration =>
      _reverseDuration ?? _duration ?? _defaultSpatialNormalDuration;

  @override
  RouteMotionFrame evaluate({
    required double open,
    required double secondary,
    required Size viewportSize,
    bool calm = false,
    bool dragged = false,
  }) {
    final o = _clamp01(open);
    final s = _clamp01(secondary);
    if (calm) {
      final veil = this.veil;
      return veil == null ? _calmFrame(o, s) : _veiledFrame(o, s, veil);
    }

    final easedOpen = Eases.cubicOut(o);
    final easedSecondary = Eases.cubicOut(s);
    final slide = travel * (1.0 - easedOpen) - travel * easedSecondary;
    final x = kind == SharedAxisKind.horizontal ? slide : 0.0;
    final y = kind == SharedAxisKind.vertical ? slide : 0.0;
    final scale = kind == SharedAxisKind.scaled
        ? (0.8 + 0.2 * easedOpen) * (1.0 + 0.1 * easedSecondary)
        : 1.0;
    if (veil case final veil?) {
      return _veiledFrame(o, s, veil, x: x, y: y, scale: scale);
    }

    final enterOpacity = Eases.cubicOut(_interval(o, _pagesMeet, 1.0));
    final exitOpacity = 1.0 - Eases.cubicIn(_interval(s, 0.0, _pagesMeet));
    return RouteMotionFrame(
      pose: <String, double>{
        'x': x,
        'y': y,
        'scale': scale,
        'opacity': (enterOpacity * exitOpacity).clamp(0.0, 1.0),
      },
    );
  }
}

/// Material 3 fade-through route transition.
final class FadeThroughRouteMotion extends RouteMotion {
  /// The flat colour the pages fade through, or null to fade the pages themselves.
  final Color? veil;

  /// The size the entering page grows from; 1 keeps its size.
  final double scaleFrom;

  /// Whether a page that grows stays live instead of moving as a [picture].
  final bool live;

  final Duration? _duration;
  final Duration? _reverseDuration;

  /// Creates a [FadeThroughRouteMotion] with optional [duration],
  /// [reverseDuration], [veil] and [scaleFrom].
  const FadeThroughRouteMotion({
    this._duration,
    this._reverseDuration,
    this.veil,
    this.scaleFrom = 1.0,
    this.live = false,
  });

  @override
  bool get picture => scaleFrom != 1.0 && !live;

  @override
  Duration get duration => _duration ?? _defaultSpatialNormalDuration;

  @override
  Duration get reverseDuration =>
      _reverseDuration ?? _duration ?? _defaultEffectsDuration;

  @override
  RouteMotionFrame evaluate({
    required double open,
    required double secondary,
    required Size viewportSize,
    bool calm = false,
    bool dragged = false,
  }) {
    final o = _clamp01(open);
    final s = _clamp01(secondary);
    if (calm) {
      final veil = this.veil;
      return veil == null ? _calmFrame(o, s) : _veiledFrame(o, s, veil);
    }

    final enterProgress = Eases.cubicOut(_interval(o, _pagesMeet, 1.0));
    final scale = scaleFrom + (1.0 - scaleFrom) * enterProgress;
    if (veil case final veil?) return _veiledFrame(o, s, veil, scale: scale);

    final exitOpacity = 1.0 - Eases.cubicIn(_interval(s, 0.0, _pagesMeet));
    final opacity = (enterProgress * exitOpacity).clamp(0.0, 1.0);

    return RouteMotionFrame(
      pose: <String, double>{
        'x': 0.0,
        'y': 0.0,
        'scale': scale,
        'opacity': opacity,
      },
    );
  }
}

/// iOS-style Cupertino horizontal push route transition.
final class CupertinoRouteMotion extends RouteMotion {
  /// Base color for the covered-route dimming scrim.
  final Color scrimColor;

  /// Maximum opacity applied to the covered-route dimming scrim.
  final double maxScrimOpacity;

  final Duration? _duration;
  final Duration? _reverseDuration;

  /// Creates a [CupertinoRouteMotion] with optional [duration], [reverseDuration],
  /// [scrimColor], and [maxScrimOpacity].
  const CupertinoRouteMotion({
    this._duration,
    this._reverseDuration,
    this.scrimColor = const Color(0xFF000000),
    this.maxScrimOpacity = 0.12,
  });

  @override
  Duration get duration => _duration ?? _defaultSpatialDuration;

  @override
  Duration get reverseDuration =>
      _reverseDuration ?? _duration ?? _defaultSpatialDuration;

  @override
  RouteMotionFrame evaluate({
    required double open,
    required double secondary,
    required Size viewportSize,
    bool calm = false,
    bool dragged = false,
  }) {
    final o = _clamp01(open);
    final s = _clamp01(secondary);
    if (calm) return _calmFrame(o, s);

    // Under a finger the page stays where the finger is, so nothing eases it.
    double eased(double share) => dragged ? share : Eases.cubicOut(share);
    final enterX = viewportSize.width * (1.0 - eased(o));
    final coveredX = -(viewportSize.width / 3.0) * eased(s);
    final scrimOpacity = (s * maxScrimOpacity).clamp(0.0, 1.0);
    final shadows = o > 0.0 && o < 1.0
        ? _cupertinoLeadingShadow
        : const <BoxShadow>[];

    return RouteMotionFrame(
      pose: <String, double>{
        'x': enterX + coveredX,
        'y': 0.0,
        'scale': 1.0,
        'opacity': 1.0,
      },
      scrimOpacity: scrimOpacity,
      scrimColor: scrimColor,
      shadows: shadows,
    );
  }
}

/// Material 3 predictive-back route transition.
final class PredictiveBackRouteMotion extends RouteMotion {
  /// Minimum scale reached as the route pulls fully back (`open == 0`).
  final double minScale;

  /// Corner radius in logical pixels reached as the route pulls fully back (`open == 0`).
  final double radius;

  /// Maximum opacity of the backdrop scrim during the transition.
  final double maxScrimOpacity;

  /// Whether the page stays live instead of moving as a [picture].
  final bool live;

  final Duration? _duration;
  final Duration? _reverseDuration;

  /// Creates a [PredictiveBackRouteMotion] with optional [duration],
  /// [reverseDuration], [minScale], [radius], and [maxScrimOpacity].
  const PredictiveBackRouteMotion({
    this._duration,
    this._reverseDuration,
    this.minScale = 0.9,
    this.radius = 24.0,
    this.maxScrimOpacity = 0.16,
    this.live = false,
  });

  @override
  bool get picture => !live;

  @override
  Duration get duration => _duration ?? _defaultSpatialDuration;

  @override
  Duration get reverseDuration =>
      _reverseDuration ?? _duration ?? _defaultSpatialNormalDuration;

  @override
  RouteMotionFrame evaluate({
    required double open,
    required double secondary,
    required Size viewportSize,
    bool calm = false,
    bool dragged = false,
  }) {
    final o = _clamp01(open);
    final s = _clamp01(secondary);
    if (calm) return _calmFrame(o, s);

    final pull = 1.0 - o;
    final easedPull = Eases.cubicOut(pull);
    final scale = 1.0 - (1.0 - minScale) * easedPull;
    final borderRadius = radius * easedPull;
    final shiftX = viewportSize.width * 0.05 * easedPull;
    final opacity = Eases.cubicOut(_interval(o, 0.0, 0.35));
    final pullScrim = 4.0 * o * pull * maxScrimOpacity;
    final secondaryScrim = s * maxScrimOpacity;
    final scrimOpacity = math.max(pullScrim, secondaryScrim).clamp(0.0, 1.0);

    return RouteMotionFrame(
      pose: <String, double>{
        'x': shiftX,
        'y': 0.0,
        'scale': scale,
        'opacity': opacity,
      },
      scrimOpacity: scrimOpacity,
      borderRadius: borderRadius,
    );
  }
}

/// Custom route transition delegating evaluation to a [RouteMotionEvaluator].
final class CustomRouteMotion extends RouteMotion {
  final RouteMotionEvaluator _evaluate;

  @override
  final Duration duration;

  @override
  final Duration reverseDuration;

  @override
  final bool picture;

  /// Creates a [CustomRouteMotion] backed by [_evaluate].
  const CustomRouteMotion(
    this._evaluate, {
    this.duration = const Duration(milliseconds: 300),
    Duration? reverseDuration,
    this.picture = false,
  }) : reverseDuration = reverseDuration ?? duration;

  @override
  RouteMotionFrame evaluate({
    required double open,
    required double secondary,
    required Size viewportSize,
    bool calm = false,
    bool dragged = false,
  }) => _evaluate(
    open: _clamp01(open),
    secondary: _clamp01(secondary),
    viewportSize: viewportSize,
    calm: calm,
  );
}
