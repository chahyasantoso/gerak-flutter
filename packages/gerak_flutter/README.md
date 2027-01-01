# gerak_flutter

[gerak](../gerak) for Flutter: a frame clock and writers that put gerak's poses on widgets and
canvases, plus widgets for text, timelines, scroll, layout and depth, and test tools that check a
scene and render it to frames. It exports the gerak core too, with gerak's `Element` named
`GerakElement`, so Flutter's own `Element` keeps its name.

The full guide is [`../gerak/doc/guide.md`](../gerak/doc/guide.md). How it compares with plain Flutter,
using a real app, is in [`doc/why-gerak.md`](doc/why-gerak.md).

## Features

- **Widgets:** `GerakNode` holds a pose, and `Moved` paints its child with that pose's transform
  and opacity, without touching layout. `WidgetWriter` writes the poses, and `FrameClock` ticks
  the engine once a frame.
- **Stage:** `GerakStage` owns the clock, writer, engine and nodes, and `GerakStageScope` hands them
  to the widgets below.
- **Fades without a layer:** `Scrim` paints a dimming backdrop from a node's opacity with zero
  rebuilds, alpha quantisation, and its own `RepaintBoundary`. `Moved(selfFade: true)` leaves the
  fade to the child, `Moved(repaintBoundary: true)` isolates both parent and child boundaries while
  keeping outside-bounds hit-testing, and `Moved(fadeScope: true)` passes opacity down in a
  `FadeScope` for the child's own colours (`fadeColour`, `fadeTextStyle`). `AsPicture` draws one
  cached picture of its child while its node fades *or* scales (with optional directional
  `bleedInsets`), or continuously inside a `FittedBox`. See
  [Keeping it smooth](../gerak/doc/guide.md#keeping-it-smooth).
- **Canvas:** `CanvasWriter` and `GerakCanvas` draw many things, such as particles, in one painter.
  `SpriteWriter` draws hundreds of sprites from one image in one call.
  `composeWriters` and `routeWriters` send poses to more than one writer.
- **Text:** `splitText` cuts text into letters or words, each with a node, and `SplitText` lays the
  whole text out once and places each piece at its measured box.
- **Timelines:** the `Scrubber` widget plays, pauses and drags through a gerak `Timeline`.
- **Scroll:** `scrollValue` turns a `ScrollController` into a 0 to 1 value that motion can follow,
  with overscroll and speed; `nestedScrollValue` covers a `NestedScrollView`, and
  `CollapsingHeader` is a header that shrinks as its slivers scroll.
- **Routes and swipe-back:** `GerakPageRoute` is a page route that gerak moves, and `routeValue` puts
  any route's animation on the engine. `HandSwipe` with `EdgeSwipe` and `BackGesture` lets a finger
  drag a page back, by the screen's edge or Android's predictive back gesture. `RouteMotion` has
  standard transitions, and `PageVeil` fades a page by drawing its flat colour over it.
- **Lists:** `GerakPresence` and `SliverGerakPresence` keep items until their exit ends (with
  optional `selfFade: true` for `AsPicture` rows), and `GerakReorder` is drag to reorder.
- **Layout moves:** `place` and `relayout` let widgets glide from their old layout spot to the new
  one, such as on a reorder.
- **Depth:** `Perspective` gives a 3D camera, and `DepthStack` paints children back to front.
- **Ready-made widgets:** `Eased` fades, slides or scales to a value in place of Flutter's
  `AnimatedOpacity` and its kin, `RollingCount` rolls a number's changed digits like an odometer,
  and `RouteFlight` with `FlightSpot` flies a widget from one page to the next.
- **Shapes:** `MorphBox` animates size and corners without stretching its child.
- **Stickers:** `Rimmed` shows a cut-out picture with a rim and a soft shadow, drawn once and kept.
- **Less motion, less work:** `GerakMotionScope` follows the phone's reduced motion setting,
  `PauseWhenHidden` pauses what nobody sees, and `GerakHapticCueSink` plays haptics on cues.
- **Debugging:** `GerakInspector` slows, freezes and inspects motion, and `GerakPerfOverlay` shows
  frame times. `FrameLog` writes each page transition's slow frames to the phone's log, and
  `dart run gerak_flutter:phone phone.json` taps through an installed Android app and makes one
  table of what it reports and one of what the screen really showed, or compares several ways to
  run it, in turns.
- **Screens with states:** `package:gerak_flutter/theater.dart` has `GerakTheater`, `Prop`, and
  `Shared` (along with `package:gerak/theater.dart`) for screens where each thing has a place in
  each state.
- **Testing:** `package:gerak_flutter/testing.dart` has `checkScene`, which drives an app in a
  widget test (tap, drag, type, hold and wait steps) and reports jumps, drawing that differs from
  the pose and motion held over text; `renderReel`, which saves PNG frames, a contact sheet and an
  MP4; and `RepaintTracker` with `fractionalOpacityLayerCount` for guarding repaint isolation and
  zero offscreen opacity layers in smoothness regression tests.

## Getting started

gerak_flutter isn't on pub.dev yet. Clone
[gerak-flutter](https://github.com/chahyasantoso/gerak-flutter) and add both packages by path:

```yaml
dependencies:
  gerak:
    path: ../gerak-flutter/packages/gerak
  gerak_flutter:
    path: ../gerak-flutter/packages/gerak_flutter
```

## Usage

A box that springs to the right and pops when tapped. The spring runs on the base lane and the pop
on an add lane named `pop`, so they combine.

```dart
import 'package:flutter/widgets.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

class Bouncy extends StatefulWidget {
  const Bouncy({super.key});

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> {
  final clock = FrameClock();
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(clock: clock, writer: writer);
  final box = GerakNode(name: 'box');
  late final element = engine.element(box, const {'x': 0, 'scale': 1});

  void _poke() {
    element.run(springTo, const SpringToParams(to: {'x': 120}));
    element.run(kick, const KickParams(speed: {'scale': 3}), lane: 'pop');
  }

  @override
  void dispose() {
    engine.dispose();
    clock.stop();
    box.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: _poke,
    child: Moved(
      node: box,
      child: Container(width: 80, height: 80, color: const Color(0xFF38BDF8)),
    ),
  );
}
```

In `dispose`, `engine.dispose()` stops the engine for good and disposes its writer, so a move still
running when the screen closes writes nothing more. [`test/readme_example_test.dart`](test/readme_example_test.dart)
runs this example as it stands.

## Examples

- [`example`](example): the cookie jar, with cookies as widgets, crumbs on a canvas and a split title.

The complete app is at the top of the repo:

- [`examples/shop`](../../examples/shop): a toy shop with page transitions, a 3D turntable, a sack and a
  checkout, checked from start to order on three phone sizes.

Each has its own README with how it is split and how to run it.

## Tests

```sh
flutter pub get
flutter test
```

## License

MIT. A port of [gerak](https://github.com/chahyasantoso/gerak).
