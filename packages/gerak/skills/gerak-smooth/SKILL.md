---
name: gerak-smooth
description: How to hunt down stutter in a Flutter app that uses gerak, in the order that works - measure on a real phone, find the slow frame in a FrameLog, fix its cause, guard it with a test. Use it whenever motion stutters, lags, jumps, janks, drops or skips frames, or feels heavy or "not smooth" on a phone, also when it happens only now and then, and before changing any code to make motion faster. Also for reading FRAMES lines or GerakPerfOverlay numbers.
---

# Hunting stutter in a gerak app

Find the slow frame before you fix anything. What costs the most time is a fix for a cause that was guessed. The
guide's "Keeping it smooth" section (`doc/guide.md` in `package:gerak`) explains the tools and what costs frames; this
is the order to use them in. Motion that goes to the wrong place is another matter: see the `gerak-check` skill.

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
5. **Make the cause happen in a test that counts it:** pictures taken, layouts, pages drawn. A count is the same on
   every computer; a time is not. See it fail before the fix.
6. **Change one thing per build,** and repeat the same gesture on the same phone. Two fixes in one build leave you not
   knowing which one helped. Compare in turn, A B A B, because a warm phone slows down.
7. **Keep the counting test,** so it doesn't come back.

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
motion stutters by hand: on one phone, a touch moved the app to the slow cores and doubled its frame times.

## Reading the log

`FRAMES   #7 at 0.42 after 33.4, wait 0.3, UI 21.0 (tick 1.0, build 14.2, ...), GPU 6.1 | notes` is one slow frame: 42%
of the way, 33.4 ms after the frame before it. All times are in ms.

- **Where (`at`).** Look between 0.1 and 0.9 first. A pause right at the tap, before anything has visibly moved, went
  unnoticed even at 60 ms; the same pause in the middle is a stutter.
- **UI is high:** something was built, laid out or painted that didn't need to be. The parts say which.
- **GPU is high:** offscreen layers, large fades, or letters drawn at a new size.
- **`wait` is high but UI is not:** something ran between frames, such as a message from a plugin or loading data.
- **Every part is about twice as slow, with nothing extra done:** the phone may be running the app on its slow cores.
  Less work per frame is what helps.
- **On a 120 Hz screen** a frame has 8.3 ms, not 16.7. A phone may go to 120 Hz at each touch, whatever the app asks.

<!-- Remove this paragraph once FrameLog leaves idle gaps after a landing out of its slow frames. -->
**A false alarm after the landing:** the log keeps counting for a quarter of a second after a move. When nothing needs
drawing, the next frame comes 100 ms or more later and is listed as slow, with a UI time of a few ms. Nobody sees it.

## Causes and fixes

| What you see | Likely cause | Fix |
| --- | --- | --- |
| UI high while pictured items move (`Snapshot`, covers) | Pictures taken again though nothing in them changed, because the widgets above rebuilt | Keep the same child widget until something it shows changes |
| The same, when the theme or look changes | The pictured widget follows Material's text style, which fades over many frames | Give it a fixed text style |
| UI high on every frame of a fade, mostly in layout and paint | Words that fade by colour are laid out again in every frame | Fade a picture of them; keep colour fades for a few short labels |
| A page jumps as it opens | The time to build it counted as part of its movement | `GerakPageRoute` waits by itself (`waitsForPage`); start your own motion after the page's first frame |
| GPU high as pages change | Two full pages fade across each other in layers | `PageVeil` or `veil:`, one page after the other |
| One long pause in the middle of a page move | A page of live text changes size, so each letter is drawn again at every size | Keep the page at its size, or scale a picture of it |
| GPU high under a page that covers a 3D scene | The scene is still drawn, often because something writes to a scene node on every frame | Pause it while covered, and write to a node only when its value changes |
| Work on every frame, also at rest | Something keeps asking for frames or for the phone's side, such as an audio player polling its position | Turn the polling off; pause ambient motion with `PauseWhenHidden` |

**What did not help:** drawing the new page fully transparent in its first frame, because Flutter then only lays it
out.

## Guarding it with a test

- `checkScene(..., checkCost: true)` finds large fades, elements awake at rest, pictures taken again for nothing and
  resized text. Turn it on in the scene checks the app already has.
- For anything else, count it. Wrap what should stay still in this, play the motion, and expect no more layouts or
  paints than it needs:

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

- Judge by the longest gap between frames and the worst GPU time between 0.1 and 0.9, not by the number of slow
  frames, which stayed high in builds that felt smooth.
- For scale: one app was called smooth on a 120 Hz phone when, over 45 page moves, that gap was at most 25 ms and that
  GPU time at most 16 ms, with pauses of 15 to 60 ms left at the tap.
- **The user's hands decide.** Once they call it smooth and the counting test is in, stop.
