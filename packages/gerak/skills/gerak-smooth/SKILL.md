---
name: gerak-smooth
description: How to hunt down stutter in a Flutter app that uses gerak, in the order that works - measure on a real phone, find the slow frame in a FrameLog, fix its cause, guard it with a test. Use it whenever motion stutters, lags, jumps, janks, drops or skips frames, or feels heavy or "not smooth" on a phone, also when it happens only now and then, and before changing any code to make motion faster. Also for reading FRAMES lines or GerakPerfOverlay numbers, for comparing two builds on a phone, and before letting a script tap a phone.
---

# Hunting stutter in a gerak app

Find the slow frame before you fix anything. What costs the most time is a fix for a cause that was guessed. The
guide's "Keeping it smooth" section (`doc/guide.md` in `package:gerak`) explains the tools and what costs frames; this
is the order to use them in. Motion that goes to the wrong place is another matter: see the `gerak-check` skill. To
build a new app so that it starts out smooth, see `gerak-app`.

The findings come from two apps on one Android phone (a Poco X6), so check them on yours. The newer ones say whether they
were *measured*, only *seen*, or are a *guess*.

## The order

1. **Ask what the user did** when it stuttered, how fast, and whether it goes away on the second try. One answer can
   rule out a whole theory, such as "it needs a warm-up".
2. **Get a number from a real phone.** Use a release or profile build, never a debug build. Show `GerakPerfOverlay`
   and write down the worst UI and GPU time for one exact gesture, done slowly and done fast.
3. **If it comes only now and then, let the phone write it down.** Take the overlay out, since it costs work itself,
   and start a `FrameLog` (below). The user just uses the app; nobody has to catch the moment.
4. **Find the slow frame that matters,** and see whether the UI thread or the GPU was slow (see "Reading the log").
   If the log doesn't say what the app was doing, add `note()` where it does something expensive, such as building a
   page or taking a picture, and log again.
   **Test your suspect by switching it off,** one part of the screen at a time, and measure what each one saves. In the
   shop example everyone blamed the 3D shelf, but hiding it saved only 3 to 4 ms a frame.
5. **Make the cause happen in a test that counts it:** pictures taken, layouts, pages drawn. A count is the same on
   every computer; a time is not. See it fail before the fix.
6. **Change one thing per build,** and repeat the same gesture on the same phone. Two fixes in one build leave you not
   knowing which one helped. Compare in turn, A B A B A B: a warm phone holds its processor back, and if it does so
   more in one of the runs, the comparison misleads. Identical code varies a lot too, so do at least three runs of each,
   and believe a change only if every run with it beats every run without it.
   [references/phone-runs.md](references/phone-runs.md) has a safe tap script and what to read from a run.
7. **Keep the counting test,** so it doesn't come back.
8. **End with a try by hand,** all over the app. In the shop the numbers for one page already looked good when the
   owner's hands found another that still stuttered.

## Logging frames

```dart
final frames = FrameLog();

void main() {
  if (const bool.fromEnvironment('FRAMES')) {
    FrameLogBinding.ensureInitialized(); // times build, layout and paint apart
    frames.start();
  }
  runApp(MaterialApp(navigatorObservers: [frames.observer], home: const Home()));
}
```

```sh
flutter run --release --dart-define=FRAMES=true
adb logcat -d -s flutter      # lines starting FRAMES, about two seconds after each move
```

The observer follows pages. Put `frames.begin('reorder', progress: () => ...)` and `frames.end()` around any other
motion; without `progress`, every frame says `at 0.00`. If the app already makes a binding of its own, leave
`FrameLogBinding` out: the log still works, without the parts of the UI time.

**Use real taps, or `adb shell input tap <x> <y>`.** Motion that the app plays by itself can look fine while the same
motion stutters by hand: on one phone, a touch moved the app to the slow cores and doubled its frame times. A script that
taps must check before each tap that the app is in front, or it taps whatever is there instead: use the one in
[references/phone-runs.md](references/phone-runs.md).

## Reading the log

`FRAMES   #7 at 0.42 after 33.4, wait 0.3, UI 21.0 (tick 1.0, build 14.2, ...), GPU 6.1 | notes` is one slow frame: 42%
of the way, 33.4 ms after the frame before it. All times are in ms.

`FRAMES   middle (0.1 to 0.9): 41 frames, longest gap 16.7, worst GPU 9.8` sums up the middle of the move. Read it first:
it matches what a user feels better than the number of slow frames does. A motion followed without `progress` has no such
line. A gap marked `idle` is a wait in which no frame was asked for, which nobody sees; it is never the reason a frame is
listed as slow.

- **Where (`at`).** Look between 0.1 and 0.9 first. A pause right at the tap, before anything has visibly moved, went
  unnoticed even at 60 ms; the same pause in the middle is a stutter.
- **UI is high:** something was built, laid out or painted that didn't need to be. The parts say which.
- **GPU is high:** offscreen layers, large fades, or letters drawn at a new size.
- **`wait` is high but UI is not:** something ran between frames, such as a message from a plugin or loading data.
- **Every part is about twice as slow, with nothing extra done:** the phone is probably running the app on its slow
  cores, so don't look for one expensive widget. The phone we tried refused to keep the app on the fast ones. Less work
  per frame is what helped.
- **On a 120 Hz screen** a frame has 8.3 ms, not 16.7. If only some frames make that, motion is uneven. Asking Android
  for 60 Hz may not hold, as one phone went to 120 at every touch. The app can keep the pace itself by drawing on every
  second refresh: `SteadyBinding.ensureInitialized()` first in `main`.

## Causes and fixes

| What you see | Likely cause | Fix |
| --- | --- | --- |
| UI high while pictured items move (`Snapshot`, covers) | Pictures taken again though nothing in them changed, because the widgets above rebuilt | Keep the same child widget until something it shows changes |
| The same, when the theme or look changes | The pictured widget follows Material's text style, which fades over many frames | Give it a fixed text style |
| UI high on every frame of a fade, mostly in layout and paint | Words that fade by colour are laid out again in every frame | Fade a picture of them (`AsPicture` with the fading `node`); keep colour fades for a few short labels |
| A page jumps as it opens | The time to build it counted as part of its movement | `GerakPageRoute` waits by itself (`waitsForPage`); start your own motion after the page's first frame |
| GPU high as pages change | Two full pages fade across each other in layers | `PageVeil` or `veil:`, one page after the other |
| One long pause in the middle of a page move | A page of live text changes size, so each letter is drawn again at every size | Keep the page at its size, or scale a picture of it |
| GPU high under a page that covers a 3D scene | The scene is still drawn, often because something writes to a scene node on every frame | Pause it while covered, with any tour or idle motion in it, and write to a node only when its value changes: any write draws a paused scene again |
| A 3D scene is slow by itself | Many still pieces, each its own draw | Join the still pieces of one material into one mesh while none of them moves (`examples/shop/lib/src/models/joined.dart`). Switch the scene off first to see what there is to gain |
| Raster time high while live text flies and changes size | Its letters are drawn again at every size on the way | Fly a picture of the line, drawn once and then only scaled (`AsPicture` in a `FittedBox`). *Measured* with the shop's own widget, which `AsPicture` later replaced with no clear difference (3 runs of each build), as a toy's page opened: median raster time 3.8 to 5.3 ms before (3 runs), 2.3 to 2.5 after (2 runs); late frames 28, 37 and 70%, then 11 and 15% |
| An effect stutters the first time only | Its pipeline is built at its first draw. A warm-up that finds the effect empty, such as a sprite batch with no sprites yet, builds nothing | Give the warm-up something to draw: `SceneSpriteWriter.warmUpNode()` in the `extraNodes` of `Scene.warmUp`, behind the loading page. *Measured* in fresh starts of the app: worst frame 57 to 65 ms before, 12, 14 and 15 after |
| `SceneView.maxFrameRate` changes nothing | gerak writes the scene's nodes on every frame, and each write draws the scene again (*seen*) | Write less often; the cap alone can't help. First read below what a slower 3D view gave |
| UI time high with 3D on Android, though little is built | flutter_scene's work on the UI thread waits for a queue that the last frame holds until the display takes it | `EnableHcpp` in the manifest, as in `examples/shop/android/app/src/main/AndroidManifest.xml`; it needs Android 14. *Measured* in the shop: 3 to 4 ms of each frame |
| Work on every frame, also at rest | Something keeps asking for frames or for the phone's side, such as an audio player polling its position or an unpaused `oscillate` / `follow` | Turn the polling off; run every ambient loop on `time: ambient` (`PausableTime`) and pause it with `PauseWhenHidden` |
| Sheet shadow, stacked route, or `Viewport` repaints every frame while a child moves inside it | `Moved` changes a `RenderTransform`, which marks its enclosing `RepaintBoundary` dirty even when `child` has its own `RepaintBoundary` inside `Moved` | Pass `repaintBoundary: true` on `Moved` (isolates both parent and child without clipping outside-bounds hit-testing). *Measured in tests*: cut sheet, route, and `Viewport` repaints from 20–36 frames to 0 |
| Dimming scrim rebuilds widgets or repaints its parent route every frame | `Moved(selfFade: true, builder: ...)` with `ColoredBox` rebuilds on every tick and dirties the enclosing boundary | Use `Scrim(node: ..., color: ..., onTap: ...)` — paints in its own `RepaintBoundary` with 8-bit alpha quantisation, zero rebuilds, and zero `OpacityLayer` (*measured in tests*: 21–32 rebuilds and 29–36 route repaints → 0) |
| Flying/shrinking text or custom icon re-rasterises glyphs or repaints every frame as its `GerakNode` scales | Text or a complex `CustomPainter` stays live while `scaleX`/`scaleY` changes | Wrap it in `AsPicture(node: n, oversample: maxScale)` — snapshots while fading *or* scaling and returns live at scale 1 (*measured in tests*: flying total live-text sizes 28 → 1; shrinking header 24-letter × 32-size `ResizedTextFinding` → 0). Put `AsPicture` *inside* `FlightSpot` (never outside, where `FlightSpot`'s `Visibility.maintain` wastes snapshots). For one-axis overflow, pass `bleedInsets` instead of uniform `bleed` (*measured in tests*: −59% bitmap area on 3 carousel tiles) |
| Covered sheet behind an opening route repaints on every frame of the transition | Tapping a Material `FilledButton` / `InkWell` plays a 300–500 ms ink ripple inside the sheet's own `RepaintBoundary` | Wrap the button (or footer) in a `RepaintBoundary` (*measured in tests*: 35/35 → 0/35 hidden sheet repaints) |
| Covered routes underneath rebuild on every keyboard frame | `MediaQuery.of(context)` subscribes to `viewInsets` even on hidden routes | Use granular `MediaQuery.sizeOf`, `paddingOf`, `devicePixelRatioOf`, and `viewInsetsOf` (*measured in tests*: 10/10 → 0/10 hidden route rebuilds) |
| `Hero` shuttle child repaints on every interpolated frame | `FittedBox` resizes the shuttle each frame, forcing uncached custom painters to repaint | Wrap the child inside `FittedBox` in a `RepaintBoundary` (*measured in tests*: 38/48 open and 30/42 close repaints → 0) |
| Custom painter listening to a `GerakNode` repaints during unrelated wobble or spring tails | `super(repaint: node)` fires on rotation/position changes and sub-1/255 opacity tails | Listen only to the quantised value the painter actually uses (e.g. `(opacity * 255).round()`), or use `Scrim` for flat dims (*measured in tests*: 20/20 idle wobble repaints → 0) |
| Mid-transition frame spike on F2–F3 when deferred page sections mount | Full-screen `setState` rebuilds the whole route (including the scroll view) on the same frame `AsPicture` takes snapshots | Gate deferred sections with a `ValueNotifier<bool>` inside `ValueListenableBuilder` and stagger them past the snapshot frames (*measured in tests*: warm F2 rebuilds −51%, F3 −81%) |

**What did not help:** drawing the new page fully transparent in its first frame, because Flutter then only lays it
out. Joining the shop's 3D pieces, from 26 draws to 10, was a gain its owner barely felt, because the 3D wasn't the main
cost. Three more, so try them again only with a new reason:

- **Rehearsing the effects behind the loading page** (*measured*, 2 runs): no clear gain, and loading took 5 seconds
  longer. Warm up what is known to be slow the first time instead, as in the table.
- **Drawing the 3D 30 times a second while it only sways** (*measured*, 1 run): about a third less UI time during the
  sway, but effects and page openings were not clearly smoother. It may save battery (a *guess*).
- **Deferring a small form section on a shallow sheet onto F2** (*measured in tests* on the shop's checkout
  `DeliveryStep`): trimmed ~20 ms off F1 (before visible movement) but made F2 4× slower (12.5 → 42–76 ms) mid-slide.
  Always measure both F1 and F2–F3 before deferring.

**A 3D model that plays its own move while its page opens costs frames.** *Measured* in the shop, before and with
[PR 44](https://github.com/chahyasantoso/gerak-flutter/pull/44), 3 alternating runs of each:

| | Move not playing | Move playing |
| --- | --- | --- |
| Work per frame just after the page opened | 5.2, 5.2, 5.2 ms | 6.7, 6.7, 7.2 ms |
| Late frames as the digger's page opened | 10, 13, 26% | 15, 24, 39% |
| Late frames as the train's page opened | 10, 47, 49% | 17, 51, 63% |
| Late frames in an effect whose code was the same | 1, 1, 3% | 2, 2, 2% |

The extra 1.5 to 2 ms a frame is sure, as every run is apart. More late frames during the opening are likely but not
proven, as those runs overlap. Starting the move once the page has landed should avoid it (a *guess*, not tried).

## Guarding it with a test

- `checkScene(..., checkCost: true)` finds large fades, elements awake at rest, pictures taken again for nothing and
  resized text. Turn it on in the scene checks the app already has, and lower `costlyOpacityArea` (e.g. `2000`) when
  hunting smaller `saveLayer`s on buttons and headers.
- For boundary repaints and offscreen opacity layers, use `RepaintTracker` and `fractionalOpacityLayerCount` from
  `package:gerak_flutter/testing.dart`:

```dart
final route = RepaintTracker.of(tester.renderObject(find.byType(HomePage)));
await tester.tap(find.byKey(const ValueKey('open')));
for (var f = 0; f < 30; f++) {
  await tester.pump(const Duration(microseconds: 16667));
  route.sample();
  expect(fractionalOpacityLayerCount(tester), 0);
}
expect(route.repaints, 0);
```

- When you also need to count `performLayout()` calls (not just boundary repaints), wrap the widget in a small probe:

```dart
class DrawCount extends SingleChildRenderObjectWidget {
  const DrawCount({super.key, required super.child});

  @override
  RenderDrawCount createRenderObject(BuildContext context) => RenderDrawCount();
}

class RenderDrawCount extends RenderProxyBox {
  int layouts = 0, paints = 0;

  @override
  void performLayout() {
    layouts += 1;
    super.performLayout();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    paints += 1;
    super.paint(context, offset);
  }
}
```

  Read it with `tester.renderObject<RenderDrawCount>(find.byType(DrawCount))`. It is also painted again when something
  around it repaints, unless a `RepaintBoundary` stands between them.

## When to stop

- Judge by the `middle` line, the longest gap between frames and the worst GPU time from 0.1 to 0.9, not by the number
  of slow frames, which stayed high in builds that felt smooth.
- For scale: one app was called smooth on a 120 Hz phone when, over 45 page moves, that gap was at most 25 ms and that
  GPU time at most 16 ms, with pauses of 15 to 60 ms left at the tap. In the shop, held to 60 frames a second, frames
  over 20 ms apart fell from 351 of 759 to 14 of 1000 as a toy opened, and from 17 of 175 to 4 of 188 as the checkout
  slid in.
- **The user's hands decide.** Once they call it smooth and the counting test is in, stop.
