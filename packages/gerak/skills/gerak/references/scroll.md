# Scroll-driven motion in Flutter

Read this for anything that follows the scroll position: a progress bar, a pinned scene, parallax, sections that
reveal as they pass, a cover flow. Look each export up with `dart run gerak:docs <name>`; this page says which one a
need calls for and how they combine. The guide's "Scroll" section has the rules.

## Why a value and not a scroll listener

A listener that calls `setState` or sets a `Transform` itself owns the widget's transform, so the motion cannot
compose with a tap's spring on the same widget, and the checks cannot see it. Scroll as an engine value keeps the
engine the one owner of every pose: the motion starts and stops continuously, composes with other lanes, and
`checkScene` and `gerak:check` see it.

## What the need calls for

| Need | Use |
| --- | --- |
| Progress through the whole scroll range | `scrollValue(engine, controller)`: 0 at the start, 1 at the end |
| Progress through one widget in the list | `scrollValue(engine, controller, section: key)` with a `GlobalKey` on that widget; `ScrollSpan.pass` is 0 as it enters and 1 as it leaves |
| A pinned scene (a section taller than the view, with its content held in place) | `span: ScrollSpan.pin`: 0 to 1 over the stretch the section's start has passed the view's start and its end has not reached the view's end |
| The number to be right after layout, a resize or new content | wrap the scroll view in `ScrollValueRefresh(scroll: [...])`; call `refresh()` yourself after a layout change neither scrolling nor that widget reports |
| A motion that plays as the number moves | `element.run(move, params, time: scroll.value)`, wrapped in `scrub` when the move can end inside the range |
| Parallax | a move that returns a pose proportional to the number, run with `time:` the signal |
| A piecewise map of the number | `keyframes` with stops from 0 to 1; wrap it in `scrub` only if a stop ends before 1 |
| Something that fires once at a point | `scroll.cross(at, listener)`: called with `Direction.forward` or `Direction.back`; `engine.cross` does the same on any signal |
| Smooth, lagging scroll | `engine.smooth(scroll.value)` once, shared |
| A jump on a smoothed value (back to top) | `value.set(n, jump: true)` on the source: followers land at once and their elements are cut |
| A scroll view that goes away and comes back at another place | `scroll.reset(to)`: jumps the value past any smoothing |
| Each list item's tilt, scale or fade from its distance to the view's centre | a cover flow: `references/lists.md` |
| The platform asks for less motion | `reducedMotion(context)`, read in build; the app decides what to leave out |
| One number across a `NestedScrollView`'s header and body | `nestedScrollValue(engine, outer:, inner:)` |
| A stretch as the view is pulled past its edge | `scroll.overscroll`, in px, below 0 at the start |
| A tilt or blur from how fast it scrolls | `scrollSpeed(scroll)`, smoothed, in px a second |
| A header that shrinks as the content scrolls | `CollapsingHeader(controller:, builder:, slivers:)` |
| The pure share for given numbers (a test, a custom scroll) | `scrollShare` |

## How the pieces go together

- **Direction.** All four axis directions work, `reverse: true` included: 0 is always where the scroll starts.
- **Units.** A run on a scroll value measures in the value's units, so `ms: 1` spans the whole travel and a stop's
  `at` is between 0 and 1. A move that can end inside the range (`easeTo`, `arc`) needs `scrub(move, ms: 1)`, or
  scrolling back ends the run instead of playing it backwards; `keyframes` with stops up to 1 and a move that always
  returns a pose do not.
- **Smooth once.** Several elements read one `engine.smooth(scroll.value)` signal as `time:`, so they all agree on
  where the scroll is. Keep the raw `scroll.value` for `cross` and for reads that must not lag.
- **Taps on the same widget.** A press or a spring runs in another lane and adds to the scroll's pose
  (`Element.lane`), so a pinned title still reacts to a tap.
- **Scroll plus plays-by-itself.** Put the scroll's pose in a `scrub` run in one lane and what plays by itself in
  clock runs in a `replace` lane above it; when the scroll passes back, `element.release(lane, ms: 300)` returns the
  scroll's pose with no jump.
- **A clock run after a value run** continues at the value's speed only if its move takes the start speed
  (`springTo`, `kick`, `arc`, `throwOut`); `easeTo` sets its own speed.
- **Clean up.** Call `scroll.stop()` before disposing the controller; it removes its listener and every `cross`.

## In a state machine or a motion function

A motion function for `gerak:check` (or a controller that does not hold the `ScrollController`) makes
`engine.value(0)` and exposes an input that sets it; the widget feeds it from the scroll:

```dart
final off = engine.watch(scroll.value, (n) => motion.progress(n));
```

The motion's value then trails the scroll by one frame, since the watch runs after the frame's writes.

## What scroll does not cover

- A smoothed scroll can differ by a few px between 60 and 30 fps in the motion check; a time-driven motion does not.
- A controller with several positions reads as nothing yet (0); give each scroll view its own controller. For a
  `NestedScrollView` use `nestedScrollValue`.
