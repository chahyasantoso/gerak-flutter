# Toy shop example: handover

Status on 2026-12-16: the plan below is agreed with the user and milestone 1 has started, but no
code is written yet. This file is the only thing in `packages/gerak_flutter/examples/shop`. Pick up
at "Next steps".

## How the user works

- Plan first: show a short plan and wait for an OK before editing; fold new asks into a revised
  plan and show it again (global CLAUDE.md).
- Write files with the file tools, not a shell heredoc (Git Bash on Windows breaks them).
- The user allowed spinning up workers (subagents) to make the toy models.
- Commit and push only when asked.
- At the end of each milestone, show the contact sheet.

## What to build

A front-end-only toy shop that uses every part of gerak_flutter and gerak_scene together: widgets,
canvas and real 3D in one engine. Folder `packages/gerak_flutter/examples/shop`, store name
"Toy Box", made-up prices in $, hard-coded catalogue. "Place order" only waits a moment and shows a
made-up order number; nothing is sent or saved.

### The toys

| Toy | Category | Its own move (Play button on the product page) |
| --- | --- | --- |
| Toy digger | Vehicles | Tap the sandbox: the arm reaches there and scoops (`rig` with two-bone IK, `pointOnPlane`). Sand spills on the canvas. |
| Wooden train | Vehicles | Runs a figure-eight track (`along` a `path`, `rotate: true`). Steam puffs on the canvas. |
| Spinning top | Classics | `kick` on a spin lane, then a wobble that dies down. |
| Stacking rings | Classics | Rings jump off one after another (`stagger`) and land back with a bounce (`keyframes`). |
| Wind-up robot | Wind-ups | Waddles with `oscillate`; its key turns. |

### The flow

One 3D stage stays behind every screen, so toys move between screens instead of cutting.

1. **Shop:** "Toy Box" sign comes in letter by letter (`SplitText` + `stagger`). The toys stand on
   a 3D shelf that slowly turns; scrolling the product list turns the shelf to the toy in view
   (`scrollValue` + `scrub`). Chips (All, Vehicles, Classics, Wind-ups) filter the list and the
   cards glide (`relayout`). Tap a toy on the shelf to open it (`pointOnPlane`).
2. **Product:** the toy hops onto a turntable, others fade back; drag to turn it. Colour swatches
   fade the paint through a `SceneWriter` `custom` key (`tint`); a size choice rolls the price
   digits (`SplitText`). Labels pinned to parts with `project3d` + `lensOf` ("Boom", "Bucket",
   "Tracks" on the digger). Feature-card fan in `Perspective` + `DepthStack`: tap a card and the toy
   turns to show that part. Scrolling the spec sheet pulls the toy apart into an exploded view
   (`scrollValue`); a 2D blueprint canvas follows the same poses (`composeWriters`). "360 tour" on a
   looping `Timeline` with a `Scrubber`.
3. **Add to cart:** a thumbnail leaves the toy's screen point (`project3d`) and flies on an `arc` into
   the cart icon, aimed with `place`; the icon bumps (`kick` on a lane); sparkles on the canvas.
4. **Cart drawer:** lines spring in; a removed line is thrown out (`throwOut` via `removeWith`) and
   the rest glide up (`relayout`); quantity steppers; subtotal digits roll; empty state.
5. **Checkout:** Delivery, Payment, Review steps slide in; a field with an error shakes; the card
   preview flips in 3D for the CVV (`DepthStack` front and back faces); Gift wrap switch on Review.
6. **Order placed:** the toys drop into a 3D gift box, the lid with its bow closes, the box hops
   away; confetti on the canvas; order number comes in letter by letter.

Also: reduced motion (cuts instead of springs, a still tour frame), a wide desktop layout (3D left,
panel right) and a phone layout (3D on top, panel below).

### Milestones

Each ends with `flutter analyze` clean, the tests passing, and a contact sheet shown to the user.

1. Groundwork and the shop screen: app, runners with Flutter GPU, domain with tests (catalogue,
   cart, machine), the 3D shelf with all five toys, the list turning the shelf, the chips, the sign.
2. Product page, including each toy's own move.
3. Cart and fly-to-cart.
4. Checkout and order placed.
5. Checks and docs: `gerak_flutter:check` on the motion files, `checkScene` over a whole shopping
   trip at 1280x800 and 390x844, GPU tests and `renderReel` with `verify`, the example README, an
   entry in the root README, a run on Windows.

## Architecture decided

- Same split as the other examples: `domain/` (pure Dart: catalogue, cart math, form validation,
  state, events, effects, `transition(state, event)`), `state/` (a `ChangeNotifier` controller that
  knows nothing about gerak), `motion/` (stages that implement a `ShopMotion.play(effect)`, plus
  pure-Dart motion files), `models/` (one file per toy), `ui/`, and `app.dart` wiring with provider
  over a `WidgetsApp`. Material only for text fields and keyboard focus; gerak moves everything that
  moves.
- **Live engine:** one engine whose writer is
  `routeWriters<GerakNode, Object>(WidgetWriter(), routeWriters<Sparkle, Node>(canvasWriter, sceneWriter))`,
  so widgets, canvas particles and flutter_scene nodes share one clock.
- **Tour timeline:** a second engine (a looping `createTimeline`) for the product tour. Where both
  move one toy, nest nodes: the outer node belongs to the timeline, the inner one to the live engine,
  so no node has two owners (the helix and jar examples also run two engines on separate nodes).
- **Pure motion files:** `MotionInputs x<N>(MotionScene<N> scene)` importing only `package:gerak/...`,
  so `dart run gerak_flutter:check lib/src/motion/x.dart script.json --name x` can check them. The app
  calls them with `motionScene(engine, (name, props) => ...)` and the factory returns a `GerakNode`,
  a canvas particle or a flutter_scene `Node` by name, which `routeWriters` then sends to its writer.
  Pass the camera in as a `Lens3d` (from `lensOf`) since motion files cannot import Flutter.
- **No GPU, still testable:** building meshes needs Flutter GPU. The app must run its widget layers
  when 3D cannot start (inject `initialize` and `Scene` as `BlocksApp` does, and show an error note
  as `BlocksPage` does), so `checkScene` works in a plain `flutter test`.

## Findings from reading the code

- Toolchain here: Flutter 3.50.3, Dart 3.14.3. **GPU tests run on this machine:**
  `flutter test --enable-impeller --enable-flutter-gpu` passed the blocks example's widget tests
  (about 30 s).
- pubspec (from `packages/gerak_scene/example`): `flutter_scene: 0.24.6` (pinned), `gerak_scene`,
  `gerak`, `gerak_flutter` by path, `provider: ^6.1.6`, `vector_math: ^2.1.4`,
  `flutter: ">=3.47.0"`, `sdk: ^3.14.3`. From `examples/shop` the paths are `../../../gerak`,
  `../..` and `../../../gerak_scene`. The lists example gets Material from `package:material_ui`;
  copy its dependency line if text fields need it.
- GPU in the runner: `windows/runner/main.cpp` calls `project.set_enable_flutter_gpu(true);`
  (copy from `packages/gerak_scene/example`; its README says the Linux, macOS and Android runners do
  the same).
- GPU tests: `setUpAll` tries `Scene.initializeStaticResources()` and each test
  `markTestSkipped`s on failure; use `Scene()..maxGpuFramesInFlight = 0` (unpaced) and the
  `settledImage` helper in `packages/gerak_scene/example/test/support/capture.dart`;
  `FrameClock(now: () => elapsed)` to step time.
- flutter_scene 0.24.6 has `SphereGeometry`, `CylinderGeometry(bottomRadius, topRadius, height)`
  (a cone when one radius is small), `CapsuleGeometry`, `TorusGeometry`, `RingGeometry`,
  `DiscGeometry`, `CuboidGeometry`, `PlaneGeometry`, plus `PointLightComponent`,
  `SpotLightComponent` (`node.addComponent`). `Node(name:, mesh:)`, `position`, `rotation`,
  `scale`, `visible`, `add`, `globalTransform`. `PhysicallyBasedMaterial()..baseColorFactor`,
  `roughnessFactor`, `metallicFactor`. `SceneView(scene, camera:)`.
- Camera: `PerspectiveCamera(position:, target:, fovRadiansY:)`, default at (0, 0, -5) looking at the
  origin. It is left-handed: it looks along +z with +x to the right, so a toy's front should face -z.
  `lensOf(camera)` gives the matching `Lens3d`; `pointOnPlane(camera, tap, size, origin:, normal:)`
  finds a tap on a plane (see `packages/gerak_scene/examples/arm/lib/src/ui/arm_view.dart`).
- `SceneWriter`: the first write captures rest; `x`, `y`, `z` add to the rest position in the
  parent's space; `rotate`, `rotateX`, `rotateY` in degrees (Z, X, Y order); `scale`, `scaleX`,
  `scaleY`, `scaleZ`; `opacity` fades the node's own materials in place (give a node that must not
  fade its own material); `custom: {'tint': (node, value) {...}}` for own keys; `poseOf(node)`.
- `routeWriters` takes two writers, so nest it for three. `composeWriters<N>([...])` sends the same
  node to several writers of one type (the blueprint canvas).
- `CanvasWriter` paints by `z` then first write, reading `x`, `y`, `rotate`, `scale`, `scaleX`,
  `scaleY`, `opacity`; `GerakCanvas(writer:, origin:, size:)` ignores pointers. Example of routing
  widgets and a canvas: `packages/gerak_flutter/example/lib/src/motion/jar_stage.dart`.
- `rig` gives each joint `x`, `y`, `rotate` in the driver's plane. On primitive models, make the joint
  nodes flat siblings under one plane node with identity rest, each mesh extending along its local
  +x, so `SceneWriter` places them directly (`rigSkeleton` is for skinned glTF joints).
- `along` moves `x` and `y`. For the train, put the track in a node turned -90 degrees about X so its
  x-y plane is the floor; local +z is then world up. `MotionPath.sample(u)` and `length` let the model
  lay track along the same path.
- Moves (look up with `dart run gerak:docs <name>` from `packages/gerak`): `springTo`, `kick`,
  `oscillate`, `follow`, `scrub(move, ms:)`, `loop(move, ms:)`, `stagger(i, count, each:)`,
  `keyframes`, `along` + `pathOf([Cubic(...)])`, `arc(ArcParams(to:, ms:, height:))`, `throwOut`,
  `easeTo`, `shift`, `seeded(seed)`. Write `1000.0`, not `1000`, and `<String, double>{...}` for
  pose literals passed as params.
- Engine: `element`, `derive(node, inputs, fn)`, `value`, `smooth`, `draw`, `watch`, `cross`,
  `time()`. Element: `lane(name, mode:, order:)`, `run(move, params, lane:, at:, time:)`, `cut`,
  `remove`, `removeWith`, `runs()`.
- `checkScene` follows only `Moved` widgets (3D and canvas poses are not checked there; test them
  through `SceneWriter.poseOf` and `CanvasWriter.painted`). `renderReel(tester, app, ms:, out:,
  verify:, sheet:, size:)`.
- Patterns worth copying: `StoppableClock` (lists) to stop an engine on dispose; the lists example's
  `cover_section.dart` (scroll value) and `list_stage.dart` (enter, throw, `relayout`, `engine.draw()`
  right after a layout change); `stickman_scene` for a timeline with a scrubber and a state machine.
- The working tree had unrelated changes in `examples/stickman_scene/{linux,windows}/flutter/generated_*`
  before this work; leave them alone. Running `flutter test` or `pub get` in an example rewrites its
  generated plugin files with LF line endings (no content change); restore them with `git checkout --`
  rather than committing them.

## Toy model contract (draft, for the model workers)

`lib/src/models/toy_model.dart`:

```dart
final class Hotspot {
  final String part;      // a key of ToyModel.parts
  final vm.Vector3 at;    // in that part's local space
  final String label;
}

final class ToyModel {
  final String id;
  final Node root;                  // base centre at the origin, y up, front facing -z, fits ~1.2 cube
  final Map<String, Node> parts;    // named parts the motion moves
  final Map<String, Pose> exploded; // per part, its offset in the exploded view
  final List<Hotspot> hotspots;
  final List<PhysicallyBasedMaterial> paint; // the materials a colourway tints
}
```

- Digger: side-on, so the arm swings in the x-y plane facing the camera. An `arm` plane node at the
  shoulder with flat sibling joints `boom`, `stick`, `bucket`, lengths exported as constants.
- Train: `track` node turned -90 degrees about X; `engine` (and a carriage) built forward +x, up +z;
  the figure-eight cubics live in a pure-Dart `motion/train_track.dart` shared with the model.
- Top: pivot at the tip; part `body`.
- Rings: `peg` and `ring 0` to `ring 4` (tori).
- Robot: `body`, `head`, `armL`, `armR`, `legL`, `legR`, `key`.
- Plan for workers: three in parallel (digger; train; top + rings + robot), each checking its model
  with a GPU preview test (`test/models/model_preview_test.dart` rendering
  `build/previews/<id>.png`) and looking at the picture. Running several `flutter test`s in one
  package at once is unverified.

## Next steps (milestone 1)

1. `flutter create --org dev.gerak --project-name shop --platforms windows,linux,macos,android .` in
   this folder, then match the other examples: pubspec as above, `analysis_options.yaml`, GPU switch
   in the runners.
2. Domain: `catalogue.dart` (five toys, categories, colourways, sizes, prices in cents), `cart.dart`,
   `shop_state.dart`, `shop_event.dart`, `shop_effect.dart`, `shop_machine.dart`, with tests.
3. `models/toy_model.dart` with the contract, a placeholder builder per toy, and the preview test;
   then start the model workers.
4. Shop stage: `Scene`, shelf, live engine with routed writers, pure motion file for the shelf and the
   sign, scroll value turning the shelf, chips with `relayout`.
5. Shop screen UI, wide and phone layouts.
6. Tests: machine, controller, stage (GPU-guarded), `checkScene` with a sheet; `flutter analyze`;
   show the sheet.
