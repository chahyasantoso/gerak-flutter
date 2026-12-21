# gerak UI/UX and motion gap proposal

Dec 21, 2026 · @chahya · Updated after verification against `gerak-flutter` `main` (`2ec2325`)

gerak’s core is already ahead of most motion libraries on the hard part: every run starts from where things are and how fast they move, lanes combine moves, and the checks catch jumps without anyone watching. What it lacks is the layer modern apps reach for daily: springs described the way designers talk about them, gesture physics (fling, snap and rubber-band), shape and size morphs, and a single place to set reduced motion. This doc proposes 22 fixes in four groups, with verified evidence from `gerak-flutter` `main` (`2ec2325`) and historical context from Playlift (`f94e9c6`).

The seven P1 items remain the highest-leverage core, joined in Phase 1 by core **C3** (zero-rebuild hidden-pointer/semantics handling and `NodeState.leaving`):

1. **A1 Spring by feel:** `ms` and `bounce`, plus spatial and effects tokens.
2. **A2 Fling and snap:** a pure closed-form decay move with projected snap targets.
3. **A4 Retargetable flights:** a second `fly` on the same tag currently snaps the first one to its end.
4. **B1 Container transform:** size and corner-radius keys, and a morphing flight.
5. **B2 Presence:** keyed children that stay until their exit ends while siblings glide immediately.
6. **C1 One motion policy:** reduced motion set once per engine instead of `reduced:` on every widget.
7. **C4 Honour Flutter’s clock controls:** `timeDilation` idle sync and scoped `TickerMode` pausing.

In total the P1 items are about 4 to 7 weeks of focused work. Most P2 items are small and can ride along with them.

**Execution status:** This revision updates the plan only; **no library or example code is modified until this plan is approved.** Approved implementation will run on branch `feat/motion-ux-roadmap` (branched off `main` at `2ec2325`) using a coordinator/orchestrator and isolated worktree workers following the standing engineering rules and [Very Good Ventures AI Flutter Plugin](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin) standards below.

## Scope

This doc asks two questions:

- **For the people who use an app:** which motion qualities and UI patterns does gerak make hard or impossible?
- **For the developer:** how pleasant and safe is it to build UI with gerak?

The evidence is the guide (`packages/gerak/doc/guide.md`), `why-gerak.md`, the agent skills, `examples/shop`, the package examples, and the local Flutter SDK. References to Playlift (`f94e9c6`, `docs/gerak-feedback.md`) come from an external repository not present in this workspace; only the excerpts reproduced in `packages/gerak_flutter/doc/why-gerak.md` were checked locally. The yardsticks are Material 3 and M3 Expressive motion, Apple’s spring model, gesture physics, accessibility (WCAG 2.2), haptics, and frame cost.

### Already landed on `main` (`2ec2325`, PRs #24–#28)

The five items previously listed as in progress at `112ddbb` have now merged into `main`:

- **PR #24 (`6ea9e78`):** typed motion inputs (`Input0`, `Input`, `Input2`, `Input3`, `inputsOf`).
- **PR #25 (`e99ea5b`):** `Moved.mirror`.
- **PR #26 (`d3833b2`):** `EasedValue` and `GerakSwitcher`.
- **PR #27 (`19540e4`):** `SwipeAside` and `swipedAside`.
- **PR #28 (`2ec2325`):** `flutter_scene` 0.25.1.

Where a proposal touches one of these merged APIs, it reflects the current `main` code.

Each fix gives the problem, verified evidence, the proposed API or behaviour, a priority, and a size. **P1** means users or developers feel the gap today. **P2** means it is clearly worth doing. **P3** is polish. Size is rough focused work including tests and guide text: **S** is 1 to 2 days, **M** is 3 to 5 days, and **L** is 1 to 2 weeks.

## Standing Engineering Rules & VGV Flutter Standards

Every implementation PR on `feat/motion-ux-roadmap` must follow these rules. Reviewers reject diffs that violate them.

### Core engineering rules

- **Maintainability & readability first:** clear names, small focused modules, shallow control flow, early returns, and no god-objects.
- **Separation of concerns:**
  - `packages/gerak` stays **pure Dart** (zero Flutter imports): engine, math, moves, policy, cues, stats, replay, and motion checks.
  - `packages/gerak_flutter` stays **widgets-layer only** (no `material.dart` dependency): clock, render objects, scopes, widgets, routes, flights, scroll adapters, and scene checks.
  - `packages/gerak_scene` owns `flutter_scene` 3D bindings only.
- **KISS, SOLID, DRY:** single-responsibility types, composition over inheritance, no duplicated helper math or lifecycle plumbing across widgets/moves/routes, and backwards-compatible extensions over breaking rewrites.
- **Discriminated unions with exhaustive switches:** model all multi-state lifecycles and variant inputs with Dart `sealed class` hierarchies or `enum`s and exhaustive `switch` expressions/statements. Avoid parallel boolean flags that allow impossible states, and avoid catch-all `default:` / `_` branches that hide newly added variants. Planned unions across this roadmap include:
  - `MotionPolicy` (C1)
  - `NodeState` including `leaving` (C3)
  - `SpringSpec` (A1, if `const` feel specs are introduced alongside precomputed tokens)
  - `ValueMotionState` (`ManualValue` / `FlingValue` / `SmoothValue`, A2)
  - `FlightState` (`Locating` / `Timed` / `Scrubbed` / `Retargeting` / `Landed`, A4)
  - `PresenceItemState` (`Entering` / `Present` / `Leaving`, B2)
  - `ReorderState` (`Idle` / `Lifted` / `Dragging` / `Dropping`, B5)
  - `CueEvent` (C5)
  - `SceneFinding` (C2, C6)
- **Core gerak invariants preserved:** moves stay pure functions of `t`, `Moved` preserves its zero-rebuild render-object fast path on its default path (`builder == null && !fadeScope`), `record`/`replay` stays deterministic (every new engine mutation adds a `Call<N>` variant handled exhaustively in `replay()`), and every motion change ships with `gerak:check` and/or `checkScene` coverage.

### Very Good Ventures (`vgv-ai-flutter-plugin`) standards

Workers apply the skills from [VeryGoodOpenSource/vgv-ai-flutter-plugin](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin), adapted to gerak’s motion-library architecture:

- **`ui-package` conventions:** one public widget per `snake_case` file under `lib/src/`, private `lib/src/` behind clean barrel exports (`lib/gerak.dart`, `lib/moves.dart`, `lib/tools.dart`, `lib/gerak_flutter.dart`), `Gerak*` prefixes to avoid Flutter collisions, `const` constructors wherever possible, dartdoc on every public class/parameter/method, typed callbacks (`VoidCallback`, `ValueChanged<T>`, explicit typedefs — never raw `Function`), and minimal focused constructors. *(Keep `gerak_flutter` widgets-only without introducing a `material.dart` dependency.)*
- **`animations` performance & token discipline:** named motion tokens (`GerakMotion` — no inline magic numbers), dispose every controller/resource in `dispose()` before `super.dispose()`, pass static `child` through unbuilt to keep animated subtrees minimal, and avoid layout-triggering per-frame rebuilds (`width`/`height`/`padding`) in favor of compositing/paint layers (`Transform`, `Opacity`, paint-clip `MorphBox`) and `RepaintBoundary`. *(Applied as a motion-library author: drive animations through gerak’s engine rather than replacing it with `AnimationController`.)*
- **`accessibility` (WCAG 2.2 AA baseline + 2.3.3 / 2.2.2):** semantic labels and roles on interactive controls, keyboard/switch operability (no bare pointer-only `GestureDetector` for actionable controls where keyboard access is expected), touch target minimums (≥ 24×24 CSS px for WCAG 2.5.8 AA; 48×48 dp VGV recommended), WCAG 2.5.7 non-drag alternatives (`GerakReorder`, `GerakPresence`, `SwipeAside`), `MediaQuery.disableAnimations` gating (C1), never `ExcludeSemantics` on live actionable content (only decorative content or leaving/hidden items in C3), and accessibility widget tests (`matchesSemantics`, `meetsGuideline`) locking in every fix.
- **`testing` conventions:** mirror `lib/` under `test/`, use natural-sentence `group(Type, ...)` → `group('method', ...)` → `test('returns $Type when ...')` hierarchy, keep `setUp`/`tearDown` inside `group` (never top-level `main()`), instantiate fresh `late` subjects in `setUp`, declare private `_MockX` classes with `package:mocktail` (never `mockito`) when mocks are needed, use a shared `pumpApp` helper in `test/helpers/pump_app.dart` for new widget suites, prefer `pump()` over `pumpAndSettle()` when animations may loop, run with randomized ordering (`--test-randomize-ordering-seed random`), and pair unit/widget tests with gerak’s `checkMotion`, `checkScene`, and `renderReel`.
- **`green-gate` quality loop:** every worker and phase gate runs four gates strictly in order — **analyze → format → test → coverage** — per package (`packages/gerak`, `packages/gerak_flutter`, `packages/gerak_scene` when touched, `examples/shop`), never caching green, exiting only when one final iteration passes all four with observed numbers, and never weakening gates (no deleted assertions, no lowered thresholds, no `// coverage:ignore` on reachable code). Use Dart / Very Good CLI MCP tools where connected, or cross-harness CLI equivalents (`dart analyze`, `dart format`, `very_good test --coverage` / `dart test` / `flutter test`).
- **`flutter-reviewer` read-only review contract:** independent reviewer workers never edit files, self-scope to changed `.dart` files (`git status` / `git diff <base>...HEAD`), and emit a single aligned markdown findings table (`location | problem | fix | standard`).

## What gerak already does well

The fixes below build on these strengths. None of them should be traded away.

- **Interruptible by default.** Every run starts from the element’s pose and speed. `springTo`, `kick`, `shift`, `arc`, `throwOut` and `follow` carry speed, and a re-aimed run never snaps.
- **Composition.** Lanes (`replace`, `add`, `weight`, `release`) let a tap’s spring, a scroll’s scrub and an ambient loop share one widget without fighting.
- **Determinism.** Moves are pure functions of time, so seek, replay, the 30 vs 60 fps check and reels all work. Every proposal below keeps moves pure.
- **Value-driven motion.** `engine.value`, `engine.smooth`, `routeValue` and `scrollValue` make a drag, a route or a scroll just another time source. `HandSwipe`, `EdgeSwipe` and `BackGesture` already give predictive back on Android 14+.
- **Layout moves.** `relayout` is a correct FLIP: it measures, changes and glides back, and it adds up when interrupted.
- **Checks.** `gerak:check`, `checkScene` and `renderReel` test motion, not still frames. Plain Flutter has nothing like them.
- **Cost awareness.** On its default path (`builder == null && !fadeScope`), `Moved` reads its pose in render objects with no rebuild per pose. `selfFade` and `fadeScope` avoid `saveLayer`, and `pausableTime` lets ambient motion sleep.

The gaps are mostly in what sits on top of this core: ready-made physics, shapes, presets, policy, and tooling.

## A. Motion quality: springs, physics and gestures

### A1. Springs by feel, and motion tokens (P1, S)

- **Problem:** springs are set only as raw `stiffness` and `damping` on a unit mass. Designers and both platforms think in *how long it feels* and *how much it bounces*. Picking 520 and 17 means trial and error on a phone, and nothing ties one screen’s springs to another’s.
- **Evidence:** raw `stiffness` and `damping` are duplicated across six APIs: `SpringToParams`, `KickParams`, `ShiftParams`, `SpringOptions` (`moves/springs.dart`, `math/spring.dart`), plus `engine.smooth` (`core/types.dart:273`), `relayout` (`layout.dart:54`), and `RouteFlightState.fly` (`flight.dart:99`). Playlift’s plate bump uses `stiffness: 520, damping: 17` (`why-gerak.md`). Flutter has [`SpringDescription.withDurationAndBounce`](https://api.flutter.dev/flutter/physics/SpringDescription/SpringDescription.withDurationAndBounce.html) (non-`const` factory matching SwiftUI’s `spring(duration:bounce:)`, [WWDC23 Animate with springs](https://wwdcnotes.com/notes/wwdc23/10158)). Compose’s [`MotionScheme`](https://composables.com/docs/androidx.compose.material3/material3/interfaces/MotionScheme) splits springs into *spatial* (position, size, shape) and *effects* (colour, alpha), each fast, normal, or slow, in standard and expressive schemes.
- **Proposal:**

```dart
// Non-const factory (Dart forbids math.pow/math.sqrt in const constructors).
final snappy = SpringOptions.feel(ms: 350, bounce: 0.15); // open interval: -1 < bounce < 1

// Precomputed const scheme tokens: spatial.{fast,normal,slow}, effects.{fast,normal,slow}
SpringToParams(to: {'x': 120}, spring: GerakMotion.spatial.fast);
final motion = GerakMotion.expressive(); // standard or expressive, overridable
```

- **Key constraints:**
  - Keep `stiffness` and `damping` as the low-level form. If `const` feel specs are desired beyond the precomputed `GerakMotion` tokens, model them with a `sealed class SpringSpec` (`RawSpring` / `FeelSpring`) resolved when evaluated.
  - Validate `bounce` on the **open interval `(-1, 1)`** (`-1 < bounce < 1`): Flutter’s formula `1 / (bounce + 1)` divides by zero at `bounce = -1`, and `1 - bounce` yields `damping = 0` at `bounce = 1` (which throws `RangeError` in `springs.dart` and never settles).
  - Match Flutter’s conversion formula so a value tuned in Flutter behaves the same in gerak.
  - Wire `spring:` across `SpringToParams`, `KickParams`, `ShiftParams`, `engine.smooth`, `relayout`, and `RouteFlightState.fly`.
  - Expose `spring.settlesIn` as a **perceptual** ms estimate, clearly distinct from exact `springLanding` (`1e-4` threshold).
  - Effects springs never overshoot (`bounce <= 0`), even in the expressive scheme.

### A2. Fling, decay and snap points (P1, M)

- **Problem:** gerak has no inertia. After a drag, an app must guess where a flick would coast and spring there. iOS scroll views, the iOS app switcher, and M3 carousels all *project* the landing from the release speed, then pick the nearest snap point.
- **Evidence:** Playlift’s cover drum hand-tunes coasting as `velocity / stepPx * 0.22` and rounds (`library_controller.dart` `release`). Note that `guide.md:287-288` excludes *multi-body collision and stacking* physics because frame-stepped simulation breaks seek/replay — single-body decay has a closed form and stays pure.
- **Proposal:**

```dart
// Unit-consistent closed form (start.speed in units/s, t in ms, rate per ms):
//   kSec = -1000 * ln(rate)
//   x(t) = x0 + (v0 / kSec) * (1 - rate^t)
el.run(decay, const DecayParams(keys: ['x'], rate: 0.998)); // iOS normal = 0.998, fast = 0.99

// Projected landing -> nearest snap -> spring preserving start speed:
final end = projectedEnd(from: x, speed: vx, rate: 0.998);
el.run(snapTo, SnapToParams(key: 'x', points: [0, 120, 240], rate: 0.998, spring: GerakMotion.spatial.normal));

// On Value (drum, carousel):
spin.flingTo(points: [for (var i = 0; i <= last; i++) i.toDouble()], speed: vx / stepPx);
```

- **Key constraints:**
  - Include a settle velocity/distance cutoff so `decay` returns `null` and lets the engine sleep.
  - Note `SetValueState.speedAt` averages over a 100 ms window, and speed inheritance follows lane rules (`replace` inherits below, `add` starts from identity).
  - Support `points` as either a list or a snap function (`(projected) => projected.roundToDouble()`) for even steps.
  - Model `Value`’s motion state (`spin.flingTo(...)`) as a `sealed class ValueMotionState` (`ManualValue` / `FlingValue` / `SmoothValue`) with exhaustive switches, plus corresponding `Call<N>` variant and `replay()` support.
  - Add `FlingStep` (`{"fling": {...}}`) to `SceneScript`.

### A3. Rubber-band limits (P2, S)

- **Problem:** dragging past an edge either stops dead or moves 1:1. iOS and Android stretch scrolling both resist more the further you pull.
- **Evidence:** Playlift’s drum clamps spin to `(-0.35, last + 0.35)`, a hard wall (`library_controller.dart` `dragBy`). gerak has no helper.
- **Proposal:** a pure `rubberBand(n, min:, max:, give:)` using the iOS formula `(1 - 1 / (d * 0.55 / give + 1)) * give` for overshoot distance `d >= 0` and `give > 0`, signed by edge. Optionally add `engine.value(0, min:, max:, give:)` that records bounds in `ValueCall` for `replay()`.
- **Key constraint:** `Value` has no implicit gesture “release” event — callers invoke `flingTo` / `snapTo` explicitly on drag end, and callers feeding rubber-banded values must track the **raw unclamped drag offset** separately (not `value.current + delta`) to prevent asymmetric drift across the boundary.

### A4. Retargetable route flights (P1, M)

- **Problem:** if a user pushes and quickly pops, or taps a second cover while the first flies, the first flight jumps to its end. A shared element must never teleport.
- **Evidence:** `RouteFlightState.fly()` starts with `_flights.remove(tag)?.land()` (`packages/gerak_flutter/lib/src/flight.dart:103`), ending the old flight immediately. Destination lookup gives up after 30 frames (`flight.dart:138`). `examples/shop/lib/src/ui/product_route.dart:88-117` already works around this with `skipIfFlying: true`.
- **Proposal:**
  - Model each flight’s lifecycle as a `sealed class FlightState` (`Locating`, `Timed`, `Scrubbed`, `Retargeting`, `Landed`) with exhaustive switches.
  - When `fly(tag, route: sameRoute, reverse: true)` arrives for an active scrubbed flight on that route, reverse the existing scrubbed flight natively without landing or recreating it.
  - For timed retargets (a second `fly` on the same tag, or `RouteFlight.of(context).retarget(tag, toSpot)`), keep the live flyer element and carry its *drawn* rect and velocity into the new target.
  - Add a `checkScene` script to `examples/shop` that pushes and pops 120 ms apart and asserts zero jump.

### A5. Turns the short way round (P3, S)

- **Problem:** `springTo({'rotate': 10})` from 350 spins 340 degrees backwards. Dials, compasses, turntables, and drums want the short way.
- **Evidence:** nothing in `moves/` wraps angles (`turnBetween` exists only for 3D in `tools/turn.dart`). `examples/shop/lib/src/motion/product_stage.dart:525` hand-rolls `((to - turned + 180) % 360 + 360) % 360 - 180`.
- **Proposal:** `SpringToParams(to:, wrap: {'rotate': 360})` and matching `wrap:` support on `easeTo` and `snapTo`. The move picks the nearest equivalent angle at start so it stays pure.
- **Key constraint:** update `checkMotion`’s `settledOff` comparison with modulo-wrap awareness so equivalent settled angles (e.g., `370°` vs `10°`) do not report false failures.

### A6. “Has landed” as a signal (P2, S)

- **Problem:** gerak deliberately has no end callbacks, so apps compute landing times by hand to chain the next step, fire a haptic, or enable a button. Apple’s answer is a *perceptual* completion when the spring is mostly done.
- **Evidence:** `guide.md:196-197` recommends computing times by hand, `engine.after`, or `engine.cross` on `engine.time()`. `springLanding` must be called manually with raw params.
- **Proposal:** `run.lands` and `run.settles` returning clock times (or `null`), plus `element.signal('x')` exposing a read-only `Signal` of one key of the element’s composed pose so `cross` and `watch` work on poses (e.g., a detent tick per whole slot).
- **Key constraints:**
  - `Move<P>` is opaque, so `lands` / `settles` rely on optional move timing metadata — returning `null` for custom, value-driven, or pausable moves, and recomputing after `run.change()`.
  - Explicitly bar `element.signal(key)` from `run(time:)`, `lane(weightBy:)`, and `engine.smooth` (matching `engine.time()` in `engine.dart:410`) so `replay()` stays pure and unaffected. Note that in pure Dart it reads composed pose, not Flutter’s drawn screen position.

## B. Patterns apps reach for

### B1. Container transform: size and shape morphs (P1, L)

- **Problem:** a pose can move, turn, scale, and fade, but it cannot change a box’s width, height, or corner radius without stretching text and corners. The signature M3 pattern is the container transform: a card grows into its page, a FAB into a sheet, a circle button into a squircle.
- **Evidence:** `RouteFlight`’s flyer is “an offset and scale of a box laid out at the source rect, so it follows a page that is still sliding in” (`flight.dart:433-434`), and its child swaps to the destination’s alone (`flight.dart:152-155`). `EasedValue<T>` (merged in PR #26) already lets single widgets lerp `BorderRadius` / `BoxDecoration` / `ShapeBorder` via per-frame rebuilds, but paint-only size/radius morphs and cross-fading container transforms are still missing.
- **Proposal:**
  - New pose keys `width`, `height`, and `radius` (with optional `radiusTL`, `radiusTR`, `radiusBR`, `radiusBL`), with explicit `identity` and `add`/`replace` lane semantics.
  - A paint-clipped `MorphBox(node:, child:)` widget that clips with a rounded rect in paint without triggering per-frame layout.
  - **Layout contract:** `RouteFlight` knows both `fromRect` and `toRect`, so it can lay out the source child at `fromRect.size` and the destination child at `toRect.size`, clipping both inside the morphing rounded rect and cross-fading with M3 fade-through timing (out 0–35%, in 35–100%). Standalone `MorphBox` does not know future pose sizes in advance, so it must declare an explicit child layout/alignment and paint-clip contract (e.g., optional `maxSize` or child-sized box with clip/alignment).
  - `RouteFlight.fly(tag, morph: true)` and `FlightSpot(radius:)`.
  - Track `MorphBox` bounds/corners in `checkScene`.

### B2. Presence: children that stay until their exit ends (P1, M)

- **Problem:** removing an item from a list with an exit move requires boilerplate to keep the item mounted, run `removeWith`, drop it in `onRemoved`, and start siblings’ glide in the same frame to avoid flicker.
- **Evidence:** `packages/gerak/skills/gerak/references/lists.md:8-18` (“Items that animate in and out”) documents this recipe in three bullets, including the flicker trap. `GerakSwitcher` (PR #26) handles a single swapped child, not a keyed collection.
- **Proposal:**

```dart
GerakPresence<Track>(
  engine: stage.engine,
  items: tracks,
  itemKey: (t) => t.id,
  enterRest: (cue) => const {'y': 24, 'opacity': 0},
  enter: (el, cue) => el.run(springTo, const SpringToParams(to: {'y': 0, 'opacity': 1})),
  exit: (el, cue) => el.removeWith(throwOut, const ThrowOutParams(vx: 0, vy: 400, ms: 300)),
  relayout: true, // siblings glide immediately on the 'layout' lane
  builder: (context, track, node) => TrackRow(track),
  layout: (children) => Column(children: children),
)
```

- **Key constraints:**
  - Model each item with a `sealed class PresenceItemState` (`Entering`, `Present`, `Leaving`).
  - Hoist `Leaving` items **out of layout flow** (e.g., painted in an overlay `Stack` at their measured `place()`) with `IgnorePointer` and `ExcludeSemantics` so `relayout: true` glides siblings *immediately during the exit* rather than waiting until the exit finishes.
  - Provide a dedicated `SliverGerakPresence` (or sliver delegate) for lazy `SliverList`s rather than an eager `layout: (children) => ...` callback.
  - `cue` carries `index`, `stagger`, and `calm` (C1).

### B3. Route transition presets (P2, M)

- **Problem:** `GerakPageRoute` draws no transition by itself and its animation runs at an even pace (`guide.md:455`), which is right for bespoke trips, but apps still need standard transitions: M3 shared axis X/Y/Z, fade through, iOS push with parallax and dimming, and M3 predictive-back scale-down.
- **Evidence:** `examples/shop/lib/src/ui/` has `product_route.dart` (159 lines), `checkout_route.dart` (72 lines), and `sack_route.dart` (62 lines) — mostly stage and flight lifecycle glue, showing the need for clean defaults when a screen does not want bespoke route choreography.
- **Proposal:** `RouteMotion` presets as pure functions of `(open, secondary, viewportSize)`: `RouteMotion.sharedAxis(Axis.horizontal)`, `.fadeThrough()`, `.cupertino()` (including scrim/shadow styling), and `.predictiveBack()`. `GerakPageRoute(motion: ...)` applies one, defaulting `engine:` and `policy` from `GerakStageScope` (D1) when omitted. Curves come from `GerakMotion` (A1).

### B4. Scroll: overscroll, speed and the cases it skips (P2, M)

- **Problem:** scroll-linked motion stops at `[0, 1]` and ignores scroll velocity. Headers stretch on overscroll, cards tilt with speed, and collapsing toolbars snap open or shut on release.
- **Evidence:** `scrollShare` clamps to `[0, 1]` (`scroll.dart:28`). `packages/gerak/skills/gerak/references/scroll.md:61-65` explicitly lists `reverse: true` and `NestedScrollView` as unsupported.
- **Proposal:**
  - Capture `OverscrollNotification` in `ScrollValueRefresh` so `scroll.overscroll` works on Android (`ClampingScrollPhysics` / `StretchingOverscrollIndicator`) as well as iOS bouncing physics.
  - Clarify that `scroll.value.speed` is normalized to `[0, 1]` (**shares/sec**, varying with list length); add `scrollSpeed(scroll)` returning smoothed **px/sec**.
  - Add `reverse: true` support and explicit `NestedScrollView` inner/outer coordinator handling.
  - Add a `CollapsingHeader` recipe using `scrub` and A2 snapping.

### B5. Long-press lift and drag-to-reorder (P2, M)

- **Problem:** lifting an item on long press, dragging it while siblings glide aside, auto-scrolling near edges, and dropping it into its slot are all hand-built today.
- **Evidence:** Playlift’s editor (`editor_screen.dart:298`) and cover drum (`library_controller.dart`) each hand-roll lift/drag/drop.
- **Proposal:** `GerakReorder(items:, itemKey:, onReorder:, builder:)` built on top of B2.
  - Model drag lifecycle with a `sealed class ReorderState` (`Idle`, `Lifted`, `Dragging`, `Dropping`).
  - `Moved`’s `depth` is 3D z-translation, not a drop shadow, so `GerakReorder` renders lifted elevation/shadow itself alongside scale `1.04`.
  - Drop-into-slot uses `springTo` (A2 is optional for cross-slot fling projection).
  - Add WCAG 2.5.7 non-drag reorder semantics actions (move up / move down / move to), aligned with C3 and VGV’s `accessibility` skill.

## C. Accessibility, haptics and performance

### C1. One motion policy per engine (P1, M)

- **Problem:** reduced motion is a `bool` passed manually to every widget and motion file. Missing one breaks accessibility.
- **Evidence:** **six** Flutter widgets now take `reduced:` by hand (`Eased`, `EasedValue`, `GerakSwitcher`, `RollingCount`, `SwapText`, `TypedText`), plus `SheetCascade` and `LetterCue` take `calm:`. `reducedMotion(context)` (`scroll.dart:208`) is the only reader. Playlift reportedly references `calm` / `reduced` across dozens of files.
- **Proposal:**

```dart
GerakMotionScope(engine: engine, child: ...); // reads MediaQuery.disableAnimations, updates live
engine.policy; // MotionPolicy.full | MotionPolicy.reduced (exhaustive enum, settable for tests/settings)
```

- **Locked design decision (reduced mode behaviour):**
  - Under `MotionPolicy.reduced`, built-in spatial moves (`springTo`, `arc`, `snapTo`) **snap/cut cleanly to their target pose** — they **never** silently write or claim `opacity` on the lane (which would clobber independent opacity runs or blink elements moving on `x`/`y`/`glow`).
  - `kick` and `oscillate` do nothing / end immediately.
  - `loop` holds its first frame.
  - Widgets and route presets (`GerakSwitcher`, `GerakPresence`, `RouteMotion`) handle cross-fades explicitly.
- **Wiring & determinism:**
  - All six widgets default `reduced:` from `engine.policy`; an explicit flag still overrides.
  - Record policy changes as `PolicyCall<N>` so `replay()` reproduces them deterministically, and define explicit live-toggle semantics for already-running `loop` / `oscillate` runs (since `Start` is learned once at segment start).
  - Expose `calm` on `MotionScene` (`scene.calm` / `scene.engine.policy`) for pure-Dart motion files.

### C2. Checks for reduced motion (P2, S)

- **Problem:** running a scene check under reduced motion does not enforce reduced-motion rules, so an accidental large slide still reports `clean`.
- **Evidence:** `checkScene` checks jumps, `drawn differs`, `held over text`, and `drawn unmoved`, with no policy-aware checks.
- **Proposal:** with `calm: true`, `checkScene` reports typed `SceneFinding` entries for:
  - `reducedTravel`: node-local pose travel exceeding 8 px, 15°, or 10% scale (excluding scroll/user-dragged layout shift so scrolling does not false-positive). Extend `_Sample` in `scene_check.dart:588-595` to record rotation and scale alongside `x`, `y`, `opacity`, and `inView`.
  - `autoMotion`: loops running longer than 5 s without pause control ([WCAG 2.2.2](https://www.w3.org/WAI/WCAG22/Understanding/pause-stop-hide)). Because `SceneScript` defaults `settle` to 3000 ms, check active loop metadata or run explicit >5 s scenarios.

### C3. Faded-out and leaving widgets: taps and screen readers (P2, S — core moved to Phase 1)

- **Problem:** a `Moved` faded to opacity 0 still accepts taps, and a leaving item can remain focusable by screen readers during its exit.
- **Evidence:** `Moved` wraps `_PoseOpacity` / `Opacity` or uses `selfFade` (`widget.dart:225-255`) with no pointer/semantics rule tied to opacity. `GerakSwitcher` already wraps leaving children in `IgnorePointer` (`switcher.dart:148`), but still lacks `ExcludeSemantics`.
- **Proposal:**
  - `Moved(hiddenBelow: 0.05)` (on by default) implemented in the **render-object layer** (a custom `RenderProxyBox` overriding `hitTest` and semantics) so `Moved`’s zero-rebuild fast path stays intact.
  - Add `NodeState.leaving` (updating every switch on `NodeState` exhaustively) and a `Writer.leaving(node)` hook so elements exiting via `removeWith` drop semantics and hit testing immediately.
  - Presence and reorder WCAG 2.5.7 custom semantics actions land with B2 and B5.

### C4. Honour Flutter’s clock controls (P1, S)

- **Problem:** Flutter’s “Slow animations” (`timeDilation`) can drift against idle clock reads in `FrameClock`, and `TickerMode(enabled: false)` does not pause gerak motion in covered routes or offstage tabs.
- **Evidence:** `SchedulerBinding.currentFrameTimeStamp` in Flutter **already divides elapsed time by `timeDilation`** (`scheduler/binding.dart:1120-1138`). `FrameClock._readFrame` (`clock.dart:65-75`) reads `currentFrameTimeStamp`, so frames already slow down; the actual bug is that `FrameClock._readIdle` (`clock.dart:57-63`) reads the **undilated** `_watch` stopwatch (advancing `_lastNow` at 1x speed and stalling frames until vsync catches up), and `_vsyncToClock` is never re-anchored when `timeDilation` changes.
- **Proposal:**
  - Scale **only** idle deltas in `FrameClock._readIdle` by `timeDilation` and re-anchor `_vsyncToClock` whenever `timeDilation` changes. **Never divide `currentFrameTimeStamp` again** (that would double-dilate frame time by `1 / timeDilation²`).
  - Provide `GerakTickerScope` to pause a **route-local engine or explicitly bound `PausableTime` instances** (C7) when `TickerMode` is off — never blindly pause an entire shared app-wide engine (like `ShopStage`) when one covered route reports `TickerMode(enabled: false)`.

### C5. Haptics in time with motion (P2, M)

- **Problem:** haptics fired from input handlers rather than motion events drift visually and are invisible to checks and reels.
- **Evidence:** Playlift’s `feel.dart` uses `Timer(110 ms)` off gerak’s clock. gerak has no cue primitive.
- **Proposal:** `engine.cue(name, at:)` (returning a cancel handle or bound to a run so interrupted runs never fire stale haptics) and `element.signal(key)` + `cross` (A6), modeled with a `sealed class CueEvent`.
  - Add a **test-only engine observer hook** (parallel to `FrameClock.debugNowOverride`) so `checkScene` and `renderReel` capture cues without needing direct engine references.
  - Add a `gerak_flutter` cue sink mapping cue names to `HapticFeedback` / sound.
  - `renderReel` draws timeline ticks or writes a sidecar `.json`.

### C6. Frame cost in the checks (P2, M)

- **Problem:** gerak’s smoothness guidance is manual; nothing flags costly `saveLayer` fades or excessive awake elements automatically.
- **Evidence:** `examples/shop/lib/src/ui/perf_hud.dart` is 147 lines of custom HUD. `Engine` has no `stats()` or DevTools `Timeline` instrumentation.
- **Proposal:**
  - `engine.stats()` returning awake elements, runs, and writes per tick; reuse C5’s test-only engine observer hook so `checkScene` inspects awake counts at rest.
  - `checkScene` reports `costly` `SceneFinding` entries for large `RenderOpacity` layers (`0 < opacity < 1`) lasting more than N frames (with allow-listing for intentional calm full-screen fades) and excessive awake elements at rest.
  - `dart:developer` `Timeline` events (`gerak.tick`, `gerak.write`) and a `GerakPerfOverlay` widget.

### C7. Pause what nobody sees, by itself (P2, S–M)

- **Problem:** `pausableTime` lets ambient loops sleep, but apps wire `pause()` / `resume()` manually for every visibility condition.
- **Evidence:** `examples/shop/lib/src/motion/shop_stage.dart:595-648` toggles `ambient`, `skyTime`, and `_idleTimes` by hand. *(Note: `product_stage.dart` pauses `tour` in five places, but `tour` is a `Timeline` paused for reset/user interaction rather than hidden visibility.)*
- **Proposal:** `PauseWhenHidden(time: ambient, child: ...)` pauses on `TickerMode` off, when a covering route reaches `secondaryAnimation >= 1` (needed specifically for non-opaque `GerakPageRoute(opaque: false)`), when scrolled out of the enclosing `Scrollable` via `RenderAbstractViewport` (< 1% visible, with no per-frame polling or external package), and on background `AppLifecycleState`.

## D. Developer experience

### D1. A stage in the library (P2, M)

- **Problem:** every gerak app writes its own “stage” owning the clock, engine, node map, policy, and disposal order.
- **Evidence:** `guide.md:46` mentions “the examples keep it in a ‘stage’ object” but ships none. `shop_stage.dart` (1,514 lines) and `product_stage.dart` (828 lines) are mostly 3D/toy orchestration, while Playlift defines its own `MotionStage` interface.
- **Proposal:** `GerakStage` in `gerak_flutter` owns the clock, engine, optional custom `Writer` (supporting `routeWriters` and `SceneWriter`), `node(name, rest:)`, `policy` (C1), `pausable(name)` (C7), and `dispose()` — with clear node ownership semantics alongside `GerakOwner`. Expose `GerakStageScope.of(context)` so gerak widgets default `engine:` and `reduced:` from it.

### D2. Typed pose keys (P2, M)

- **Problem:** poses are `Map<String, double>`. A typo like `'opactiy'` silently becomes a custom key.
- **Evidence:** `why-gerak.md:174` calls out string pose keys. `examples/shop/lib` accesses `pose['...']` on 23 lines (25 occurrences).
- **Proposal:**
  - Keep `Pose` as `typedef Pose = Map<String, double>` for speed and compatibility.
  - Because `Pose.of` already resolves to `Map.of` (used across core), do **not** shadow it with a named-parameter builder. Instead add a top-level `pose(x:, opacity:, custom:)` helper and `extension type const PoseKey(String name) implements String` for zero-cost map-key compatibility.
  - Gate debug unknown-key warnings on `.pose` access tracking (or explicit opt-in) so `CustomPainter`s reading custom keys (`melt_painter.dart`, `sky_painter.dart`, `sparkle_painter.dart`) do not trigger false positives.
  - Add a string pose-literal lint note to the `gerak-check` skill.

### D3. A live inspector and slow motion (P2, M)

- **Problem:** when motion looks wrong on a phone, developers cannot inspect a node’s active lanes, runs, or speed live.
- **Evidence:** `runs()`, `RunInfo`, and `record` exist, but only for tests.
- **Proposal:** a debug-only `GerakInspector` overlay with 0.1× / 0.25× / 1× speed controls (via C4) and tap-to-inspect pose, lanes, runs, and per-key speed.
- **Key constraints:**
  - Add a debug `GerakNode → GerakElement` registry and per-key speed inspection API.
  - For “freeze and scrub the last 3 s”, naive 3 s `Call<N>` slicing crashes `replay()` with `ReplayError` whenever a call references an element or value created earlier. Use full-session recording with live-element compaction or periodic state snapshots before feeding `Scrubber`.

### D4. Shorter run calls, and no inference trap (P2, S)

- **Problem:** `element.run(move, params)` infers `P` from both arguments, producing confusing errors on direct `Move<double>` / `Move<Pose>` calls (`run(move, 1000)` or bare map literals), and common calls are verbose. *(Note: Dart already coerces `int` literals inside typed constructors like `EaseToParams(ms: 1000)`.)*
- **Evidence:** `README.md:262-265` (“A Dart note”).
- **Proposal:** thin extension methods wrapping `run` (`card.springTo({'x': 120}, spring: motion.spatial.fast)`, `card.easeTo(...)`, `card.kick(...)`, `card.snapTo(...)`, `card.decay(...)`) so checks, replay, and `onCall` see the same calls. Accept `num` only where runtime `int` variables add genuine convenience.

### P3 note: publishing to pub.dev

`packages/gerak` is version `1.0.0` with no `publish_to: none`, while `gerak_flutter` and `gerak_scene` are `0.1.0` with `publish_to: none`. Publishing with a version policy removes git pins when external apps adopt gerak.

## Team Structure & Execution Workflow (Coordinator / Workers)

Once this plan is approved, implementation runs on branch `feat/motion-ux-roadmap` (off `main` `2ec2325`) with a coordinator/orchestrator and isolated parallel workers.

### Branch & integration model

- **Single feature branch:** `feat/motion-ux-roadmap` holds all integrated roadmap work.
- **Isolated worktrees:** parallel workers execute in isolated git worktrees (`isolation: "worktree"`) with non-overlapping file ownership, then merge back into `feat/motion-ux-roadmap` only after independent code review and green tests.
- **No direct pushes** to remote or `main` without explicit user approval.

### Coordinator (Orchestrator) responsibilities

- Owns `feat/motion-ux-roadmap` and phase progression.
- Publishes a brief per-item design contract (types, discriminated unions, edge cases, acceptance tests) before spawning workers.
- Injects the assigned `vgv-ai-flutter-plugin` skills into every worker brief.
- Enforces non-overlapping file ownership, merges reviewed worktrees, resolves cross-package integration, runs VGV `green-gate` across affected packages, and pauses at every phase gate for user sign-off.

### Worker roles, model allocation, file ownership & assigned VGV skills

To keep token usage efficient without risking subtle core regressions, implementation workers use `gemini-4-carbon` scaled by task risk (`medium` for self-contained math/API/wiring, `high` for core engine invariants, replay, and custom render objects), mechanical doc/test-only follow-ups use `gemini-4-hydrogen` (`low`/`medium`), and read-only code reviews use a cross-family reviewer (`claude-sonnet-5-5`, `medium`) to catch blind spots at mid-tier cost.

| Worker role | Model | Thinking level | Owned paths | Assigned items | VGV skills applied |
| --- | --- | --- | --- | --- | --- |
| **Core Math & Moves** | `gemini-4-carbon` | `medium` | `packages/gerak/lib/src/moves/`, `math/` | A1, A2 moves, A3 math, A5, D4 | `testing`, `green-gate`, `animations` (token semantics) |
| **Core Engine & Replay** | `gemini-4-carbon` | `high` | `packages/gerak/lib/src/core/`, `tools/` | C1 policy + `PolicyCall`, A2 `Value` fling state, A6 signals/landing, C3 `Writer.leaving`, C5 cues + test hook, C6 stats/Timeline, D2 `PoseKey` | `testing`, `green-gate` |
| **Flutter Clock & TickerScope** | `gemini-4-carbon` | `medium` | `packages/gerak_flutter/lib/src/clock.dart`, `ticker_scope.dart` | C4 (`FrameClock` idle dilation + `GerakTickerScope`) | `ui-package`, `testing`, `green-gate` |
| **Flutter Render Objects & Policy Scope** | `gemini-4-carbon` | `high` | `packages/gerak_flutter/lib/src/` (`widget`, `motion_scope`, `owner`, `combine`, `presence`, `reorder`, `inspector`, existing 6 widgets) | C1 `GerakMotionScope` + widgets, core C3 `Moved` render object, B2, B5, D3 | `ui-package`, `animations`, `accessibility`, `testing`, `green-gate` |
| **Flutter Stage & Spring Wiring / Flights, Morphs, Routes & Scroll** | `gemini-4-carbon` | `medium` | `packages/gerak_flutter/lib/src/stage.dart`, `layout.dart`, `flight.dart`, `route.dart`, `scroll.dart`, new `morph_box.dart` | D1, A1 `relayout`/`flight` `spring:`, C7, A4, B1, B3, B4 | `animations`, `ui-package`, `accessibility`, `testing`, `green-gate` |
| **Checks & Tooling** | `gemini-4-carbon` | `medium` | `packages/gerak_flutter/lib/src/testing/`, `packages/gerak/skills/`, `examples/shop/test/` | A2 `FlingStep`, C2, C5 cue capture, C6 frame-cost checks, D2 lint rule, A4/shop integration checks | `testing`, `accessibility`, `green-gate` |
| **Mechanical / Doc / Test Follow-ups** | `gemini-4-hydrogen` | `low`–`medium` | As scoped per task | Low-risk doc updates, formatting fixes, targeted unit tests | `testing`, `green-gate` |
| **Independent Code Reviewer** (read-only) | `claude-sonnet-5-5` | `medium` | Changed `.dart` files via `git status` / `git diff <base>...HEAD` | Fresh review per batch before merge; checks SoC/KISS/SOLID/DRY, exhaustive switches, zero-rebuild `Moved`, `replay()` coverage, and emits one `location \| problem \| fix \| standard` table | `flutter-reviewer` contract (`testing`, `accessibility`, `animations`, `ui-package`, `static-security`) |

### Phase gate (VGV Green Gate)

A phase closes only when all three hold in one observed final pass:

1. **analyze → format → test → coverage** are all green in the same round for every affected package (`packages/gerak`, `packages/gerak_flutter`, `packages/gerak_scene` when touched, `examples/shop`), with no lowered thresholds and no skipped gates.
2. The **Independent Code Reviewer** reports zero blocking findings.
3. The **user approves** advancing to the next phase.

## Roadmap

The work runs in four phases in order. Phase 1 unblocks the rest because later items depend on the spring tokens, clock controls, motion policy, core `NodeState.leaving` / hit-test safety, and `GerakStageScope`.

| Phase | Fix | Priority | Size | Needs |
| --- | --- | --- | --- | --- |
| 1 Foundations | A1 Springs by feel, and motion tokens | P1 | S | - |
| 1 Foundations | C4 Honour timeDilation (idle sync) and scoped TickerMode | P1 | S | - |
| 1 Foundations | C1 One motion policy per engine | P1 | M | - |
| 1 Foundations | C3 Core: faded-out hit-test/semantics & `NodeState.leaving` | P2 | S | - |
| 1 Foundations | D1 A stage in the library | P2 | M | C1 |
| 2 Gestures | A6 Has landed as a signal | P2 | S | - |
| 2 Gestures | A2 Fling, decay and snap points | P1 | M | A1 |
| 2 Gestures | A3 Rubber-band limits | P2 | S | A2 |
| 2 Gestures | A5 Turns the short way round | P3 | S | - |
| 3 Patterns | A4 Retargetable route flights | P1 | M | - |
| 3 Patterns | B1 Container transform | P1 | L | A4 |
| 3 Patterns | B2 Presence lists (+ WCAG 2.5.7 actions) | P1 | M | C1, C3 |
| 3 Patterns | B5 Long-press lift and reorder (+ WCAG 2.5.7 actions) | P2 | M | B2, C3 (A2 optional) |
| 3 Patterns | B3 Route transition presets | P2 | M | A1, C1, D1 |
| 3 Patterns | B4 Scroll overscroll and speed | P2 | M | A2 |
| 4 Quality and tools | C2 Checks for reduced motion | P2 | S | C1 |
| 4 Quality and tools | C7 Pause what nobody sees | P2 | S–M | C4 |
| 4 Quality and tools | C5 Haptics in time with motion (shared test hook) | P2 | M | A6 |
| 4 Quality and tools | C6 Frame cost in the checks (reuses C5 hook) | P2 | M | C5 |
| 4 Quality and tools | D4 Shorter run calls | P2 | S | A1 |
| 4 Quality and tools | D2 Typed pose keys | P2 | M | - |
| 4 Quality and tools | D3 Live inspector and slow motion | P2 | M | C4 |

S is 1 to 2 days, M is 3 to 5 days, and L is 1 to 2 weeks. The “Needs” column lists items that should land first.

**Ready for approval:** confirm which phase/items to kick off first (recommended: **Phase 1 Foundations — A1, C4, C1, core C3, D1**) before workers start coding.

## Sources

- `gerak-flutter` `main` at `2ec2325` (verified Dec 21, 2026) and local Flutter SDK `scheduler/binding.dart` & `physics/spring_simulation.dart`.
- Playlift `main` at `f94e9c6` (external historical reference; excerpts in `packages/gerak_flutter/doc/why-gerak.md`).
- [Very Good Ventures AI Flutter Plugin](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin) (`ui-package`, `animations`, `accessibility`, `testing`, `green-gate`, `flutter-reviewer`).
- [SpringDescription.withDurationAndBounce](https://api.flutter.dev/flutter/physics/SpringDescription/SpringDescription.withDurationAndBounce.html) (Flutter API).
- [Animate with springs, WWDC23](https://wwdcnotes.com/notes/wwdc23/10158) (Apple’s duration and bounce springs, velocity on retarget, gesture handoff).
- [Compose Material 3 MotionScheme](https://composables.com/docs/androidx.compose.material3/material3/interfaces/MotionScheme) (spatial and effects specs, standard and expressive).
- [WCAG 2.2 Understanding 2.2.2 Pause, Stop, Hide](https://www.w3.org/WAI/WCAG22/Understanding/pause-stop-hide).
- [WCAG 2.2 Understanding 2.5.7 Dragging Movements](https://www.w3.org/WAI/WCAG22/Understanding/dragging-movements).
