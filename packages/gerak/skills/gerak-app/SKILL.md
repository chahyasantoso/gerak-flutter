---
name: gerak-app
description: How to build a whole Flutter app with gerak so that it moves well from the start - layers, page transitions, buttons during animations, things that hide, 3D under other pages, a steady 60 frames a second, which tests to write, and test builds a person can try. Use it when starting an app or a new screen with gerak, adding a page, a sheet, a cart, a checkout or a 3D view to one, planning its structure, or getting a build ready for someone to try on a phone.
---

# Building an app with gerak

These are the lessons of the shop example (`examples/shop` in the gerak-flutter repo): pages, a cart, a checkout and a live
3D shelf on one phone screen. The `gerak` skill says how to make one thing move, `gerak-check` how to check it, and
`gerak-smooth` what to do when it stutters. This one is about the choices that are dear to change later.

Each lesson says what it rests on: *measured* on a phone (one Android phone, a Poco X6), *seen* by a person or in a test,
or a *guess*. One with no mark is how the shop does it, with no other way compared.

## The order to build in

1. **Settle the look on a web page,** before any phone build (see "Test builds"). *Seen:* two versions of a title were
   tried and turned down there.
2. **Write the app's states and events** as sealed classes, with no Flutter and no gerak in them.
3. **Write each motion in a file of its own** and check it with `gerak:check`.
4. **Wire the pages,** then walk the whole app in a `checkScene`.
5. **Add the counting tests** below while each page is new.
6. **Measure on a real phone early,** in a release build with real taps. *Measured:* a page move that the app played by
   itself took 9.8 ms a frame on the UI thread, and 20.6 when a finger started it.

## Layers

| Layer | Holds | Knows about |
| --- | --- | --- |
| `domain/` | State, events, effects and the pure `transition(state, event)` that gives the next state and an effect | Dart only |
| `state/` | A `ChangeNotifier` that steps the machine and hands the effect to an interface, such as `ShopMotion.play(effect)` | `domain/` and that interface |
| `motion/` | The stage that owns the engine and plays each effect, and one pure file per motion | gerak |
| `ui/` | Widgets and routes: `Moved` round what moves, taps that call the controller | all of the above |

- Make events and effects `sealed`, and `switch` over them with no `default`: a new effect then doesn't compile until
  the stage plays it.
- **State tells what has changed, never that time went by.** A clock that notifies every 100 ms has every widget below it
  built again for nothing. What shows the time reads it while it is painted.
- **Data handed down has an `==`, and it begins with `identical(this, other) ||`.** Without an `==`, data made anew with the
  same content rebuilds everything that reads it. Without `identical`, comparing a large value with itself took 0.7 to
  1.3 ms a frame (*measured* in one app).
- **Switch on `strict-inference`, `strict-casts` and `strict-raw-types`** in `analysis_options.yaml`, under `analyzer:
  language:`. *Seen:* a widget used without its types ran in the web build and failed only on the phone, because web builds
  leave out that check by default (`-O2` keeps it).
- The state is the truth and motion follows it, so an animation cut short can't leave the app in a wrong state.
- Which pages are open is state too. Build the `Navigator`'s `pages` from it, and tell the controller in
  `onDidRemovePage` when a swipe closed one.
- An app whose 3D can't start should still run: catch the error and show the rest. It also lets plain `flutter test` walk the
  app on a machine without a GPU.

## Pages

- **One number moves the page.** `GerakPageRoute.onRoute` sets one gerak value from 0 to 1, and everything on the page runs
  on it. A finger, a back key and a change of mind half way then need no code of their own. Keep `onRoute(t)` cheap:
  run scene-pacing or visibility side effects on open, close, and direct value listeners instead of every route tick.
- **Two full pages don't fade across each other.** Use `PageVeil` or `veil:`; each fading page costs a layer. For a
  dimming backdrop over a covered page or sheet, use `Scrim(node: ..., color: ..., onTap: ...)` — zero widget rebuilds,
  zero `OpacityLayer`, and its own `RepaintBoundary` (*measured in tests*).
- **Fade and scale words as a picture:** `Moved(node: n, selfFade: true, child: AsPicture(node: n, child: ...))`.
  *Measured*, 18 rounds of each build: with the words fading by colour, 351 of 759 frames came late as a toy's page
  opened; as pictures, 14 of 1000. `AsPicture(node: n, oversample: maxScale)` now also snapshots while `scaleX`/`scaleY`
  differs from 1 and returns live at scale 1 (*measured in tests*: flying total live-text sizes 28 → 1; shrinking header
  title `ResizedTextFinding` → 0). Put `AsPicture` *inside* `FlightSpot` (never outside, where `FlightSpot` hides it with
  `Opacity(0)` and wastes snapshots), and use `bleedInsets` when overflow is on one axis only (*measured in tests*: −59%
  bitmap area on 3 carousel tiles).
- **Fly text as a picture** when a `FittedBox` scales it without a node:
  `FittedBox(child: AsPicture(oversample: ..., child: Text(...)))`. *Measured*, few runs: about half the raster time.
  Both numbers are from the shop's own widgets, which `AsPicture` replaced with no clear difference (*measured*, 3 runs
  of each build).
- **Isolate moving parts, ink ripples, and `Hero` shuttles.**
  - Pass `repaintBoundary: true` on `Moved` nodes inside a sheet, `Viewport`, or stacked route so their transform does
    not dirty the enclosing shadow or route boundary (it preserves outside-bounds hit-testing).
  - Wrap Material `FilledButton`/`InkWell` triggers that push a new route in a `RepaintBoundary` so their 300–500 ms ink
    ripple does not repaint the covered sheet behind the opening route (*measured in tests*: 35/35 → 0/35).
  - Wrap the child inside a `Hero` `flightShuttleBuilder`'s `FittedBox` in a `RepaintBoundary` so it stays cached across
    interpolated shuttle sizes (*measured in tests*: 38/48 open and 30/42 close repaints → 0).
  - Use granular `MediaQuery.sizeOf`, `paddingOf`, and `viewInsetsOf` (never `MediaQuery.of`) on stacked routes so
    keyboard frames don't rebuild covered pages underneath (*measured in tests*: 10/10 → 0/10).
- **Stage heavy below-the-fold sections cleanly, and allocate later sub-stages lazily.** Gate deferred sections with a
  `ValueNotifier<bool>` inside `ValueListenableBuilder` (never full-screen `setState`) and stagger them past F2–F3
  snapshot frames (*measured in tests*: warm F2 rebuilds −51%, F3 −81%). Only defer genuinely heavy sections — deferring
  a small form on a shallow sheet hurt F2 4× for ~20 ms off F1. Instantiate sub-stages for later steps lazily (e.g. an
  order-placed stage only when entered), and `precacheImage(ResizeImage(...))` thumbnails with matching `cacheWidth` /
  `cacheHeight` when adding items before a cart or summary sheet opens.
- **What two pages share stays in one place.** *Seen:* the sack's button stood at the top right on one page and at the
  bottom left on the next, and its owner found that inconsistent. Give the new page its own copy in exactly the same spot
  from its first frame, and hide the old one while the page is there.
- **One tap, one step.** *Seen:* a "Look closer" button between a toy and its page was in the way. A tap now plays the toy
  and opens its page. The price, *measured* in 3 runs of each build: the toy's move adds 1.5 to 2 ms to a frame just after
  the page opens, and probably makes more frames late during the opening. Starting the move once the page has landed
  should avoid that (a *guess*, not tried).
- **A page's own stage goes with its route.** Make it with the route, and dispose it in `onDispose`. Attach `time:
  ambient` (`PausableTime`) to every endless `oscillate`/idle loop so covered stages truly sleep.
- **Back on Android.** Set `android:enableOnBackInvokedCallback="true"`, wrap pages in `BackGesture`, and keep a back that
  comes while a page is still closing. *Seen:* without these, one swipe sometimes closed the page and then the app.

## Buttons while something moves

Decide it for each button. *Seen:* a double tap on "Next" also pressed the next step's button, and once skipped the payment.

| The button | While its animation runs |
| --- | --- |
| Starts something that must happen once at a time (add to the cart, place the order) | Off, and dimmed if the wait is long enough to notice |
| Opens a page that something is still flying towards | Off, not dimmed |
| Moves to a step that has a button in the same spot | Off until the step has arrived |
| Takes a picture of the screen, such as a change of theme | Off until the change is done |
| Back, steppers, colours, filters | On: they take quick taps, and the motion carries on from where it is |

- Turn it on again from the motion itself (`engine.cue` on its `run.lands`, `engine.after`, or the stage's own state), not
  from a `Timer` of the same length. With reduced motion nothing flies, so it stays on.
- Make buttons at least 48 px, also where the picture on them is smaller.

## Things that hide

- **A spring that hides something must not bounce.** *Seen:* toys that a filter hid blinked, because the spring swung
  `visible` back over 0. Damp it (damping of at least `2 * sqrt(stiffness)`) and let `visible` end a little below 0.
- **Hide it inside what covers it.** *Seen:* toys sank 1.25 down through a shelf 0.34 deep and showed under it. Shrink
  the thing into its place rather than moving it further away.
- **Hide 3D with `visible: 0`, not `opacity: 0`,** and it is not drawn either.

## 3D under other pages

- **One 3D view for the whole app,** behind see-through pages, rather than one for each page. A second small one is fine
  for something that flies over every page.
- **Stop it while a page covers it:** `autoTick: false`, `PauseWhenHidden` on its idle motion, and any turntable or tour on
  hold. Then write to its nodes only what changed, because any write draws a paused scene again. *Measured* as a page
  slid in over it, played by the app itself: 17 of 175 late frames before, 4 of 188 after.
- **Warm it up behind the loading page** with `Scene.warmUp`. Show what is hidden at first, and pass `warmUpNode()` for
  sprites. *Measured* in fresh starts: the worst frame of an effect's first use took 57 to 65 ms before, 12 to 15 after.
- **Rehearsing whole effects there didn't help:** no clear gain, and 5 seconds more loading (*measured*, 2 runs).
- **`SceneView.maxFrameRate` doesn't slow down a scene that gerak moves.** Slower writes would, but drawing the swaying
  shelf 30 times a second made nothing clearly smoother (*measured*, 1 run).
- **Join the still pieces of one material** and cap the view's pixel ratio (the shop: 1.75). Joining was a small gain.

## A steady 60

- **Hold an app with 3D to 60 frames a second on a mid-range phone.** *Measured* as a toy's page opened: 127 of 1253 frames
  late at up to 120, 14 of 1000 at 60. The price is that scrolling never runs at 120, so it is the app owner's choice.
- **Asking Android isn't enough:** the phone went back to 120 at every touch. Call `SteadyBinding.ensureInitialized()`
  first in `main` instead: it draws on every second refresh on Android.
- **It also keeps the app off the slow cores.** HyperOS makes the app's thread real-time for a second after each touch, and
  Linux then leaves it on a slow core. *Measured* in the shop's swipes: 44 to 53% of the pictures came at uneven times
  without this, 4 to 6% with it. So an app that stutters only by hand needs `SteadyBinding` before anything else.
- **An app that is only 2D** may well keep up at 120. Measure before you slow it down.

## Tests to write

| Test | What it catches | In the shop |
| --- | --- | --- |
| `gerak:check` on each motion file | Jumps, and ends that depend on timing | `tool/*.json` |
| `checkScene` over a whole trip, on a small, a normal and a large phone, with the notch's `padding`, and once with reduced motion | Wiring, a second owner, text covered at rest | `test/widget_test.dart` |
| The same with `checkCost: true` | Layers, needless pictures, resized text | the `gerak-smooth` skill |
| `RepaintTracker` + `fractionalOpacityLayerCount` across page open/close | Sheet/route/viewport/Hero repaints, `OpacityLayer` regressions, hidden route rebuilds, awake background engines | `test/sack_checkout_perf_test.dart`, `test/product_perf_test.dart` |
| The state machine, event by event | Double taps, going back, wrong order | `test/domain/` |
| The covered 3D view stops, and goes on after | 3D drawn for nobody | `test/motion/scene_pacing_test.dart` |
| A hidden thing is hidden once and stays hidden | Blinking | `test/motion/shop_front_test.dart` |
| A shared button's place, at every 50 ms of a page's opening | Jumps between pages | `test/sack_place_test.dart` |
| A line flown as a picture looks like the live one where it lands | Text that changes as it lands | gerak_flutter's `test/as_picture_test.dart` |

Tests that draw 3D need a GPU, so tag them and run them on a computer that has one before a merge. A clean run says nothing
about speed; only a phone does.

## Test builds

- **A web page first,** for a look or a small change: it builds faster than a phone app and opens from a link, 3D
  included. It says nothing about speed on a phone. `examples/motion_art/tool/build_site.sh` builds one that needs no
  other host.
- **A computer has a mouse and a wheel.** A list takes a mouse drag only with a `ScrollBehavior` whose `dragDevices` hold
  the mouse, and a scroller of your own needs `Listener(onPointerSignal: ...)` for the wheel. In a window that is smaller
  than the phone, scale the page down; don't cut it.
- **A phone build of its own.** Give it another app id (`applicationIdSuffix`) and name, so that it sits beside the real app
  and leaves its data alone. Build it with `--release`.
- **Show which build it is.** Put a small tab at the screen's edge, away from the app's own buttons, with the pull
  request's number; a tap on it shows the commit and the build time. Pass them in with `--dart-define`, and leave the tab out
  when they are missing. *Seen:* without it, nobody could tell which build was on the phone.
- **Say what to try,** in two or three steps. The hand that tries it decides, and the numbers say why.
- **Before a script taps the phone,** read the `gerak-smooth` skill's `references/phone-runs.md`.
