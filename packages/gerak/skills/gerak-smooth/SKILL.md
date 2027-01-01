---
name: gerak-smooth
description: How to hunt down stutter in a Flutter app that uses gerak, in the order that works - measure on a real phone, find the slow frame in a FrameLog, find what it is busy with, fix the cause, guard it with a test. Use it whenever motion stutters, lags, jumps, janks, drops or skips frames, moves like stop motion, or feels heavy or "not smooth" on a phone, also when it happens only now and then, when a 3D picture jerks although no frame is late, and before changing any code to make motion faster. Also for reading FRAMES lines or GerakPerfOverlay numbers, for profiling on a phone, for comparing two builds on a phone, and before letting a script tap a phone.
---

# Hunting stutter in a gerak app

Find the slow frame before you fix anything. What costs the most time is a fix for a cause that was guessed. The
guide's "Keeping it smooth" section (`doc/guide.md` in `package:gerak`) explains the tools and what costs frames; this
is the order to use them in. Motion that goes to the wrong place is another matter: see the `gerak-check` skill. To
build a new app so that it starts out smooth, see `gerak-app`.

The findings come from three apps on one Android phone (a Poco X6), so check them on yours. The newer ones say whether
they were *measured*, only *seen*, or are a *guess*. The third app has a 3D figure on a page with many states. Its whole
hunt, from 60% late frames until its owner called it smooth, with the wrong turns and what each step gained, is in
[references/a-whole-hunt.md](references/a-whole-hunt.md): read that when you don't know where to begin.

## The order

1. **Ask what the user did** when it stuttered, how fast, and whether it goes away on the second try. One answer can
   rule out a whole theory, such as "it needs a warm-up". Take the words literally: who says it looks like stop
   motion may mean exactly that.
2. **Get a number from a real phone.** Use a release or profile build, never a debug build, and never the web. Show
   `GerakPerfOverlay` and write down the worst UI and GPU time for one exact gesture, done slowly and done fast.
3. **If it comes only now and then, let the phone write it down.** Take the overlay out, since it costs work itself,
   and start a `FrameLog` (below). The user just uses the app; nobody has to catch the moment.
4. **Give each state a row, also while nothing changes.** An app that is slow at rest is not slow because of its
   transitions, and a log that only follows motion will not say so. Keep this first table: it is what every fix is
   compared with.
5. **See who is slow:** the UI thread, the raster thread, or neither (see "Reading the log"). With 3D on the page look
   first at how many of its pictures were skipped: then no frame is late, and it still jerks.
6. **Find out what the slow frames are busy with.** Don't read the code for suspects yet.
   [references/what-costs.md](references/what-costs.md) says how: a profile with a name for each change, only the frames
   that are too long, and for the graphics chip, one part of the screen left out at a time. In the shop example everyone
   blamed the 3D shelf, but hiding it saved only 3 to 4 ms a frame. **A cause is found when taking it out makes the
   number go away,** and not before: say "likely" until then.
7. **Make the cause happen in a test that counts it:** pictures taken, layouts, paints, builds. A count is the same on
   every computer; a time is not. See it fail before the fix.
8. **Fix it where it comes from,** not where it shows. "The title is painted less often" is a patch; "a painter knows
   what it has read" is a fix, and the next painter has it too. A number that is chosen by hand gets a comment that says
   so.
9. **Change one thing per build,** and repeat the same gesture on the same phone. Two fixes in one build leave you not
   knowing which one helped. Compare in turn, A B A B A B: a warm phone holds its processor back, and if it does so more
   in one of the runs, the comparison misleads. Identical code varies a lot too, so do at least three runs of each, and
   believe a change only if every run with it beats every run without it. Best of all is one build with a switch in it
   for the old way. Run `dart run gerak_flutter:phone phone.json` to do the interleaved starts, safe taps, property
   restore, and comparison table in one command (see [references/phone-runs.md](references/phone-runs.md) for how to
   leave the phone alone and what to read from a run).
10. **See that it still looks the same.** What is painted less often can show something old (see "Guarding it").
11. **Go round again.** Causes lie behind each other: with the first one gone the second is the slowest. In the third
    app it was the graphics chip, then painting, then building, then the chip again, and in the end the thing that keeps
    the pace.
12. **When the app's own numbers are good, ask Android** when each picture was on the screen
    ([references/what-costs.md](references/what-costs.md)). The app does not know.
13. **Keep the counting test, take the switches out,** and look whether each fix also belongs in the package.
14. **End with a try by hand,** all over the app. In the shop the numbers for one page already looked good when the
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

**One page with many states** has no page moves to follow. Call `frames.change` at each state change: it follows the
move (`moves:`, default 1400 ms) and then `'<what>, after'` (`rest:`, default 2 s) to catch work still drawn at rest.
Its name becomes the row of the table, such as `resting > ready` and `resting > ready, after`:

```dart
void onStateChange(String from, String to) {
  final stretch = '$from > $to';
  frames.change(stretch);
  UserTag(stretch).makeCurrent(); // from dart:developer: a profile then knows the stretch by this name too
}
```

**Machine-readable JSON lines** and **counters**: pass `onReport: FrameLog.printJson` so a script can read `FRAMES {...}`
lines from logcat (slow frames go on follow-up lines kept below Android's ~1000-character limit), and pass `counters:`
for anything not in frame times, such as 3D pictures skipped:

```dart
final frames = FrameLog(
  onReport: FrameLog.printJson,
  counters: {'3D pictures skipped': () => scene.pacedFrameCount},
);
```

Let the measured build take its orders from the phone, so that one build can be compared with itself. A release build
ignores what an intent brings along from outside, but it can read a property (`Process` is from `dart:io`):

```dart
bool isOn(String name) => '${Process.runSync('getprop', ['debug.myapp.$name']).stdout}'.trim() == '1';
```

```sh
adb shell setprop debug.myapp.old 1     # then start the app again
```

**Use real taps, or `dart run gerak_flutter:phone phone.json`.** Motion that the app plays by itself can look fine while
the same motion stutters by hand: on one phone, a touch kept the app on the slow cores for a second, and the same frame
took five times as long. The `phone` command checks before each tap in one shell call that the app is in front, stops if
another app comes up, and never unlocks the phone or changes its settings (see
[references/phone-runs.md](references/phone-runs.md) for how to leave the phone alone).

## Reading the log

`FRAMES   #7 at 0.42 after 33.4, wait 0.3, UI 21.0 (tick 1.0, build 14.2, ...), GPU 6.1 | notes` is one slow frame: 42%
of the way, 33.4 ms after the frame before it. All times are in ms.

`FRAMES   middle (0.1 to 0.9): 41 frames, longest gap 16.7, worst GPU 9.8` sums up the middle of the move. Read it
first: it matches what a user feels better than the number of slow frames does. A motion followed without `progress` has
no such line. A gap marked `idle` is a wait in which no frame was asked for, which nobody sees; it is never the reason a
frame is listed as slow.

- **Where (`at`).** Look between 0.1 and 0.9 first. A pause right at the tap, before anything has visibly moved, went
  unnoticed even at 60 ms; the same pause in the middle is a stutter.
- **UI is high:** something was built, laid out or painted that didn't need to be. The parts say which.
- **GPU is high:** offscreen layers, large fades, or letters drawn at a new size.
- **Raster is high all the time, also at rest:** the same picture is drawn many times over, or things are drawn that
  nobody can see. It is not the choreography.
- **Neither is high, and a 3D picture jerks:** the scene shows its last picture again when the graphics chip isn't done,
  and the page goes on without it. No frame is late, so the log says nothing. Count them: `Scene.pacedFrameCount` before
  and after each stretch. *Measured* in the third app: the figure stood still in 15% of the frames of a state with no
  late frame at all.
- **The late frames are the first of a change:** between changes there is little to do, and the phone lowers its speed
  until that little fills most of the time. The change then starts at the low speed. What counts is the frame with the
  most to do, not the mean one, so move work away from the first 150 ms.
- **`wait` is high but UI is not:** something ran between frames, such as a message from a plugin or loading data.
- **Every part is two to five times as slow, with nothing extra done:** the phone is probably running the app on its slow
  cores, so don't look for one expensive widget. If it comes right after a touch and is over within about a second, the
  phone may have made the app's thread real-time, which keeps it there. `SteadyBinding` gives that back at each frame.
  How to see it, and what it was worth: [references/what-costs.md](references/what-costs.md), "The cores".
- **On a 120 Hz screen** a frame has 8.3 ms, not 16.7. If only some frames make that, motion is uneven. Asking Android
  for 60 Hz may not hold, as one phone went to 120 at every touch. The app can keep the pace itself by drawing on every
  second refresh: `SteadyBinding.ensureInitialized()` first in `main`. A frame that takes a little too long is made up
  for, as the next one begins right after it. One that is done early waits for its turn, so that pictures stay for equal
  times; the log gives that as `held`, which is no work. `after` in the log goes by the frames' time stamps, which is
  how far the motion moved on, so the frame that makes up for a long one isn't listed as late.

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
| Custom painter listening to a `GerakNode` repaints during unrelated wobble or spring tails | `super(repaint: node)` fires on rotation/position changes and sub-1/255 opacity tails | `Painted(node:, paint:)`, or `repaint: node.numbers` on a painter of your own: both hear only of the node's own numbers, never of its place, turns, scales or opacity. For a flat dim use `Scrim` (*measured in tests*: 20/20 idle wobble repaints → 0) |
| Mid-transition frame spike on F2–F3 when deferred page sections mount | Full-screen `setState` rebuilds the whole route (including the scroll view) on the same frame `AsPicture` takes snapshots | Gate deferred sections with a `ValueNotifier<bool>` inside `ValueListenableBuilder` and stagger them past the snapshot frames (*measured in tests*: warm F2 rebuilds −51%, F3 −81%) |
| Everything is painted on every frame, because something always moves: a figure that breathes, a clock | Painters and widgets that listen to everything that moves hear of every move, also of those they don't show | Let each know which numbers it read, and hear only of those. Give each thing that moves by itself a layer. *Measured* on a phone: about a quarter less work at rest. For the numbers of one node `Painted` and `Posed` do it; `checkScene(checkRepaints: true)` finds what was forgotten. An example for a whole app, with its two tests: [references/paint-what-changed.md](references/paint-what-changed.md) |
| What lies round a moving widget is painted again, though the widget has a layer | Its place belongs to the layer it lies in | `Moved(repaintBoundary: true)`. *Measured in tests*: a page round a moving prop, 64 paints to 1 |
| Everything is built again a few times a second | Something tells the app that time went by | Nobody needs to be told: what shows the time reads it while it is painted. Look out for what such a tick was hiding; one of the pages had only ever been right because of it |
| Building and layout high while a list or a card only moves or folds | Its rows are built again on every step | Make them once, outside of what is built with the moving numbers, and hand them in as `child`; put them in place with a `Transform`. Keep a row for as long as all it is made from is the same. *Measured* on a phone: build and layout from 27 to 13% of the UI time as a page opened, from 16 to 5% in two other changes |
| The same, and the list has numbers to fill in | Each is a text field all the time, the most expensive way there is to show a number | Plain text, and a field from the tap on it until it is left |
| Everything below an `InheritedWidget` is built again on every frame | Its data is made anew with the same values and has no `==` | Give it one. And let `==` begin with `identical`: comparing a large value with itself took 0.7 to 1.3 ms a frame |
| Raster time high all the time | A rim or a shadow made of copies of a picture: twelve in a circle, six for a soft edge. Impeller keeps no layer from the last frame, so all are drawn again | Draw rim and shadow once and keep them: `Rimmed`. *Measured* with four large ones that move: 32% late frames to none, raster 22 ms to 1, and 24 at once still ran smoothly |
| The same, and the picture itself changes in every frame, as a live 3D figure does | There is nothing to keep | A shader that reads the picture as often as there were copies, and only over the box where there is something of it. *Measured* with twelve: raster 60 ms to 25. Count the reads: one with 47, scattered for a softer shadow, took 125 |
| The same, and leaving the figure out isn't enough | Something large lies hidden behind an opaque page and is painted whole, with its soft shadows | Paint only what can be seen of it. *Measured*: 16.0 ms a frame to 11.1. It was the most expensive thing on the page. `checkCost` names it now, as "hidden paint" |
| A small 3D figure costs as much as a page | Its view is as large as the page, so that it can stand anywhere: every dot is cleared, resolved and mixed | Draw only a window round it with `cameraOnPart` and `partInWholeDots` (`gerak_scene`), always of the same size. A size that changes makes new targets in the middle of a move. *Measured* with four views at once: 3% late frames to none, the 90th percentile of the raster time from 24 ms to 1. With one or two there was nothing to gain on that phone |
| 3D stands still although nothing is late | One picture may be on its way to the chip at a time | First give the chip less to do; then `Scene.maxGpuFramesInFlight = 2`. The other way round it only moves the wait to the raster thread (12 to 15 ms, *measured*) |
| A hole of 3 to 10 ms in the profile, in a function that does nothing much | A new buffer for the graphics chip: colours or points sent as new geometry on every step | Make room a few times when it is loaded and write over it in turns; send only what is different |
| A few frames of a change late, most after one that took 16 to 20 ms | The pace keeper asked for its refresh too late, and lost a whole turn | gerak's `SteadyFrames` did that once, so update gerak. In one of your own, look at the clock when the refresh in between is offered; if it is too late for the next, begin at once. *Measured*, in turns in one build: 10 to 24% late to 0 to 3 |

**What did not help:** drawing the new page fully transparent in its first frame, because Flutter then only lays it
out. Joining the shop's 3D pieces, from 26 draws to 10, was a gain its owner barely felt, because the 3D wasn't the main
cost. Five more, so try them again only with a new reason:

- **Rehearsing the effects behind the loading page** (*measured*, 2 runs): no clear gain, and loading took 5 seconds
  longer. Warm up what is known to be slow the first time instead, as in the table.
- **Drawing the 3D 30 times a second while it only sways** (*measured*, 1 run): about a third less UI time during the
  sway, but effects and page openings were not clearly smoother. It may save battery (a *guess*).
- **Deferring a small form section on a shallow sheet onto F2** (*measured in tests* on the shop's checkout
  `DeliveryStep`): trimmed ~20 ms off F1 (before visible movement) but made F2 4× slower (12.5 → 42–76 ms) mid-slide.
  Always measure both F1 and F2–F3 before deferring.
- **Asking Android for 60 pictures a second** (*measured*, a run through the whole app each): `preferredRefreshRate`,
  `preferredDisplayModeId`, `Surface.setFrameRate(60)`, and the last two with the touch boost off. HyperOS kept the
  screen at 120 and all numbers as they were. So a picture that is done early is also shown early, by 8 ms. Other phones
  may listen.
- **More pictures of a scene on their way to the chip,** as long as the chip had too much to do (in the table).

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

A faster page can fail in two ways. It gets slow again, so count. And it shows something old, because a painter that
decides for itself when to paint can miss a reason. So compare it with itself:

- **The page against the same page made anew.** At each step through the app take a picture, mark everything dirty, pump
  without moving the clock, take another: they have to be the same. `buildOwner.reassemble(rootElement)` and
  `renderObject.reassemble()` mark it all; have whatever keeps a widget forget it in `State.reassemble`, or this test is
  blind to exactly that. It found a note that stayed on a page it was not on, which no film had shown.
- **Against the build from before,** picture by picture, on the web: the skill `gerak-film`.
- **Put the mistakes in on purpose,** one by one, and see that a test notices. Run those tests without a mistake first:
  a file that has moved doesn't load, and that looks like a test that noticed.

For counting:

- `checkScene(..., checkCost: true)` finds large fades, elements awake at rest, pictures taken again for nothing,
  resized text, widgets built again and again that look the same, and large things painted while nobody can see them.
  Turn it on in the scene checks the app already has, and lower `costlyOpacityArea` (e.g. `2000`) when hunting smaller
  `saveLayer`s on buttons and headers.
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
- In the third app, held to 60, the late frames in its changes went from 11 to 49% down to 0 to 3%, with none at rest.
  By then the screen itself still showed 14 to 49% of the pictures of a change 8 ms early or late, since it ran at 120.
  Its owner called that smooth. So that last part is worth knowing, not worth a week.
- **The user's hands decide.** Once they call it smooth and the counting test is in, stop.
