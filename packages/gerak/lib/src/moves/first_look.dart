/// How strongly a page is drawn to have it drawn without being seen: too faint to see, and enough for
/// Flutter to draw it. At 0 it doesn't draw a page at all.
const firstLookOpacity = 0.004;

/// [opacity] for a page that only shows later in its way from 0 to 1: at 0 while [t] is below [until],
/// it gives [firstLookOpacity] instead, so the page is drawn as the motion sets off.
///
/// A phone takes longest over a page's first drawing. At opacity 0 that would only come where the page
/// starts to show, half-way through, and hold the motion up there. The ready-made `RouteMotion`
/// transitions do this by themselves; use it for a page that your own move shows, as under a
/// `PageVeil`:
///
/// ```dart
/// Pose pageAt(double t) => {
///   'opacity': firstLook(t, t < 0.5 ? 0 : 1),
///   'veil': (2 - 2 * t).clamp(0, 1),
/// };
/// ```
///
/// It counts from [t] 0, as the first frame of a page may only lay it out. Make [until] reach over two
/// or three frames: the default does for a motion of a second. A page that stays on screen at [t] 0,
/// unseen, is drawn there too; leave it out for one that rests there for long.
double firstLook(double t, double opacity, {double until = 0.02}) =>
    opacity <= 0 && t < until ? firstLookOpacity : opacity;
