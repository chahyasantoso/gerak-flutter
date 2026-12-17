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
- **Canvas:** `CanvasWriter` and `GerakCanvas` draw many things, such as particles, in one painter.
  `composeWriters` and `routeWriters` send poses to more than one writer.
- **Text:** `splitText` cuts text into letters or words, each with a node, and `SplitText` lays the
  whole text out once and places each piece at its measured box.
- **Timelines:** the `Scrubber` widget plays, pauses and drags through a gerak `Timeline`.
- **Scroll:** `scrollValue` turns a `ScrollController` into a 0 to 1 value that motion can follow.
- **Layout moves:** `place` and `relayout` let widgets glide from their old layout spot to the new
  one, such as on a reorder.
- **Depth:** `Perspective` gives a 3D camera, and `DepthStack` paints children back to front.
- **Testing:** `package:gerak_flutter/testing.dart` has `checkScene`, which drives an app in a
  widget test and reports jumps, drawing that differs from the pose and motion held over text, and
  `renderReel`, which saves PNG frames, a contact sheet and an MP4.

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
    clock.stop();
    writer.dispose();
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

In `dispose`, stop the clock before you dispose the writer, so an engine stopped mid-motion writes
nothing to a disposed writer. [`test/readme_example_test.dart`](test/readme_example_test.dart)
runs this example as it stands.

## Examples

- [`example`](example): the cookie jar, with cookies as widgets, crumbs on a canvas and a split title.
- [`examples/helix`](examples/helix): cards on a 3D helix that you drag, fling, scroll or tap, flat
  or bent round it, with a tour on a timeline and a scrubber.
- [`examples/lists`](examples/lists): gerak with Flutter lists: items that spring in, fly out and
  glide on a shuffle, a cover flow, and the helix on a real scroll view.
- [`examples/stickman_scroll`](examples/stickman_scroll): a scroll story driven by `scrollValue`.
- [`examples/stickman_scene`](examples/stickman_scene): a looping scene on a timeline with a rig.
- [`examples/bang_motion`](examples/bang_motion): a looping title bumper with a scrubber.
- [`examples/landscape`](examples/landscape): a sunset landscape that loops and reacts to the pointer.
- [`examples/reel`](examples/reel): a title piece, and a tool that renders it to frames and an MP4.

Each has its own README with how it is split and how to run it.

## Tests

```sh
flutter pub get
flutter test
```

## License

MIT. A port of [gerak](https://github.com/chahyasantoso/gerak).
