# Toy shop example: handover

Status on 2026-12-16: milestone 1 (the shop screen) is done for portrait phones, with Blender models
and the Christmas theme, and so is the user's feedback round on it: each toy has its own move, the
tree and the snow by the digger can be tapped, the centre toy idles, a shooting star crosses the sky.
Dark and light mode are done too: the night and a snowy day, switched with a melt. It runs on the
Pixel 9 emulator (Impeller on OpenGLES, Flutter GPU on). Commits up to `9dd716b` hold the first
milestone; the feedback round and the two looks are not committed yet. Pick up at "Next steps".

## How the user works

- Plan first: show a short plan and wait for an OK before editing; fold new asks into a revised
  plan and show it again (global CLAUDE.md).
- Write files with the file tools, not a shell heredoc (Git Bash on Windows breaks them).
- **The app is for portrait phones only.** No web, desktop or landscape layout (the user corrected
  this twice). The Windows runner opens a 412x892 phone-sized window for quick looks.
- Workers (subagents) may make models. Blender is installed and may be used, with the Blender skills.
- Commit and push only when asked.
- At the end of each milestone, show the contact sheet.

## What it is

A front-end-only Christmas toy shop, "Toy Box", that uses every part of gerak_flutter and
gerak_scene together: widgets, canvas and real 3D in one engine. Made-up prices in $, hard-coded
catalogue; "Place order" only waits a moment and shows a made-up order number.

### The toys (all from Blender)

| Toy | Category | Its own move (built; `lib/src/motion/<file>`) |
| --- | --- | --- |
| Dig-It Digger | Vehicles | `digger_dig.dart`: slews to its snow heap, the arm reaches by two-bone IK (`rig`, `TwoBoneIk` on boom and stick, `Bend.ccw`), scoops (the heap squashes), lifts and tips; snow specks fly off the bucket. A tap on the snow beside it digs there. |
| Figure-Eight Train | Vehicles | `train_run.dart`: two laps of its track (`along`, `rotate: true`), smoke puffs from `chimney mouth` timed to the speed, the chimney kicks with each puff. It wears a wreath. |
| Whirl Top | Classics | `top_spin.dart`: winds back, spins 8 turns easing out, leans more as it slows and precesses, its tip wanders, then a wobbly settle. |
| Stacking Rings | Classics | `rings_hop.dart`: the cap pops off, the rings rise one by one, flip and orbit the post, then drop back in order and squash; the cap lands and wobbles. |
| Wind-up Robot | Wind-ups | `robot_march.dart`: the key winds in 12 fps steps, the head looks round, it marches a full turn, crouches, jumps, and reaches up to catch a snowflake. It wears a Santa hat. |

### The flow

One 3D stage stays behind every screen, so toys move between screens instead of cutting.

1. **Shop (done):** night sky with a moon, falling snow and a sleigh that crosses now and then.
   A round red-and-snow shelf with a decorated tree in the middle (bulbs twinkle in a chasing wave,
   the star turns), presents between the five toys. The sign "Toy Box" drops in letter by letter and
   the letters swing like ornaments; a Santa hat lands on the "T". Below, a cream panel with chips
   (All, Vehicles, Classics, Wind-ups) and a sideways card carousel; swiping the cards turns the shelf
   (`scrollValue` on the `PageController`), dragging the shelf scrolls the cards. The carousel has
   no ends. Only the centre toy plays: a tap on it or its card plays its move (plus stars, flakes and
   a light cheer); a tap on a side toy or card slides it to the centre. A tap on the tree shakes it
   (a `kick`), chases the bulbs, spins the star, hops the presents and drops snow off its hems. The
   centre toy idles with a small loop on an `idle` add lane; a shooting star crosses every 36 s.
2. **Product (milestone 2):** the toy hops onto a turntable, others fade back; drag to turn it.
   Colour swatches fade the paint; a size choice rolls the price digits (`SplitText`). Labels pinned
   to the hotspots with `project3d` + `lensOf`. Feature cards; tap one and the toy turns to show that
   part. Scrolling the spec sheet pulls the toy apart (`exploded`, `scrollValue`); a 2D blueprint
   canvas follows the same poses (`composeWriters`). "360 tour" on a looping `Timeline` with a
   `Scrubber`.
3. **Add to cart (milestone 3):** the cart is a gift sack. The toy, wrapped as a present, leaves its
   screen point (`project3d`) and flies on an `arc` into the sack, which bumps (`kick` on a lane).
   Cart drawer: lines spring in, a removed line is thrown out (`throwOut` via `removeWith`), the
   rest glide up (`relayout`), quantity steppers, subtotal digits roll, empty state.
4. **Checkout and order placed (milestone 4):** Delivery, Payment, Review steps; a field with an
   error shakes; the card preview flips in 3D for the CVV; Gift wrap switch. Order placed: snow and
   stars burst on the canvas and "Merry Christmas" comes in letter by letter with the order number.
5. **Checks and docs (milestone 5):** `checkScene` over a whole shopping trip on the three phones,
   GPU tests and `renderReel` with `verify`, the example README, an entry in the root README.

**Night and day (dark and light mode).** The shop opens in the phone's own setting and follows it;
the sun/moon button in the top bar switches it too. Night: the deep blue sky with the moon, white
flakes, a pale gold sleigh, a midnight-blue panel, the bulbs at full glow. Day: a pale blue sky with
a low winter sun, white flakes in a blue-grey rim, the sleigh a dark silhouette, the cream panel, the
3D shelf brighter (`dayExposure`) and its bulbs dimmer (`dayGlow`), no shooting star. The switch is
never instant: the old look melts off the screen from the top, as snow melts off a window, with a
rippling wet edge, drips running ahead of it and drops left behind (about 1.7 s; a 320 ms fade with
reduced motion). Opening the app plays no melt.

Reduced motion: snow hangs still, the lights and star stay still, no sleigh or shooting star, the
sign and hat are already in place; picks and moves cut instead of spring, and each toy plays a short
calm version of its move (`calm: true`).

## Layout (portrait)

- `ui/shop_page.dart`: a Stack. The 3D stage fills the top and runs 24 px under the panel; the
  `TopBar` (72 px: sign, cart button) sits under the status bar; the bottom panel (rounded, cream)
  holds the chips and the carousel above the bottom inset. Edge to edge, transparent system bars,
  light status icons over the night sky. `main.dart` locks portrait; Android and iOS manifests too.
- `ui/stage_view.dart`: `shelfCamera(size, topInset)` (fov 38, distance from the aspect clamped to
  4.5..10, looking slightly down, target lifted for the top bar). Layers: sky gradient, moon,
  `SceneView`, the sky canvas (snow, sleigh) fitted with `BoxFit.cover` from its own 400x900 space,
  the sparkle canvas, an error note when 3D cannot start.
- `ui/toy_carousel.dart`: `PageView` with `viewportFraction` 0.84, cards 188 px tall.
- `ui/look.dart`: `ShopLook.starryNight` and `ShopLook.snowyDay`, the two colour sets for every
  screen; `ShopLook.of(context)` picks the one the shop shows (`ShopState.night`). The status-bar
  and navigation-bar icons follow it (`shop_page.dart`).
- `app.dart` `_Screen`: a `RepaintBoundary` round the page and the melt canvas; the stage's
  `snapshot` takes a `toImageSync` of it. A `WidgetsBindingObserver` turns the phone's setting
  changes into `ShopController.phoneLook`. `ShopApp(night:)` forces a look and stops following.

## Architecture

- Same split as the other examples: `domain/` (pure Dart: catalogue, cart, state, events, effects,
  machine), `state/` (a `ChangeNotifier` controller that knows nothing about gerak), `motion/`
  (the stage plus pure motion files), `models/` (loading the GLBs), `ui/`, and `app.dart` wiring
  with provider over a `WidgetsApp`.
- **One live engine** in `motion/shop_stage.dart` whose writer is
  `routeWriters<GerakNode, Object>(widgets, routeWriters<Sparkle, Object>(sparkles,
  routeWriters<SkyThing, Node>(sky, SceneWriter(custom: {'glow': writeGlow}))))`.
- **Pure motion files**, each checked by `dart run gerak_flutter:check lib/src/motion/<file>.dart
  tool/<file>.json --name <fn> --text`:
  - `shop_front.dart` (`shopFront`): shelf turn and sway, toy hops, sign letters, hat. Clean;
    "still moving" lists the endless sway and swing.
  - `festive_lights.dart` (`festiveLights`): `bulbs 0..3` glow waves, star turn and glint, a
    `cheer` input. Clean; "still moving" is the endless twinkle.
  - `sky.dart` (`sky`): 48 flakes, the sleigh on `loop(along)` and the shooting star. Clean.
  - The five toy moves (`diggerDigWith`, `trainRunWith`, `ringsHopWith`, `robotMarchWith`,
    `topSpinWith`), each with its own `tool/<file>.json`. Each returns inputs: `play`, `idle(on)`,
    and for the digger `dig(angle, distance)`. `idle.dart` `idleOn` blends a toy's idle loops in
    and out with a smoothed weight on an add lane.
  - `specks.dart`: snow, smoke and flake specks for the sparkle canvas. `throwSpeck` makes the node
    when the move starts and runs a `drift` with `removeWith(at:)`, so its timing does not depend on
    the frame rate. A speck's `origin` is found from its 3D part at its first visible draw.
  - `melt.dart` (`meltWith`, checked as `melting`): the melt sheet's `front`, `wave` and each
    drip's tip `d<i>`, all shares of the screen's height; `removeWith(melt)` so the sheet goes
    when it is done. `ui/melt_painter.dart` draws the old picture below the edge with the drips
    cleared (`Path.combine`), slush along the rim, a bright meniscus and drops.
  - The look: `LookToggled` and `PhoneLookChanged` give `LookChanged`; the stage takes the
    picture first, then changes the look under it (exposure, glow, `redraw()` of the canvases) and
    melts the picture as a `MeltSheet` node. A second change while one melts covers the older
    sheet (its picture is in the new one); `_SheetWriter` frees each picture when its node goes.
  - `shop_stage.dart` feeds all of them from one `motionScene` whose `_sceneNode` finds the tree,
    star, bulbs, presents, toy roots and `'<toy> <part>'`; `'<toy> rig <name>'` gives a bare `Node`
    for a rig's helpers; any other name throws. `treeAt` and `snowAt` turn a tap into a tree hit or
    a dig angle and distance.
- **Glow:** `SceneWriter` custom key `glow` scales `emissiveStrength` of every material under the
  node (`writeGlow`, rest strengths kept in an `Expando`).
- **Models:** `models/shop_models.dart` `loadShopModels({bundle})` loads `shelf.glb` and the five
  toys; the stage takes a `models` loader so tests can load them up front.
  `models/toy_glb.dart` `toyFromGlb` finds parts by node name, hotspots from `hotspot <Label>`
  empties (part = the empty's parent) and paint from the materials of nodes named `paint...`.
  Each toy's `ToySpec` (`models/<toy>.dart`) lists its parts and exploded offsets.
- **No GPU, still testable:** without Flutter GPU the stage records `loadError`, the widgets and
  canvases still run, and `checkScene` works in a plain `flutter test`.

## Blender pipeline

- Scripts in `tool/blender/`: `toybox.py` (helpers and the export gate) and one script per model
  (`digger.py`, `train.py`, `top.py`, `rings.py`, `robot.py`, `shelf.py`).
  `dart run tool/build_models.dart [names]` finds Blender
  (`C:/Program Files/Blender Foundation/Blender 5.3/blender.exe`) and runs each headless; each
  writes `assets/models/<id>.glb` and prints triangles, materials, meshes and bounds.
- The export gate: triangle budget (20k per toy, 60k shelf), base on the floor, inside a 1.4 box,
  paint meshes single-material, hotspot parents are parts.
- Axes: Blender front -Y is the shop's front -z, right +X, up Z. For a part, the shop's `x` is local
  +X, `y` local +Z, `z` local -Y; `rotate` turns about local Y carrying +X toward +Z (Blender
  rotation Y = -angle); `rotateX` and `rotateY` run mirrored. The imported root has determinant -1.
- Colours: hex swatches are sRGB; both `toybox.colour` and the app's `colourOf` convert to linear,
  so the 3D paint matches the swatch dots.
- Draw calls: the shelf joins meshes by material, inside each group (`join_by_material(groups=)`
  keeps the `tree` pivot and each `present <i> under|big|small` apart so they can move; 46 meshes).
  The digger (77 meshes) and train (55) could join meshes per part by material, as `robot.py` does.
- The digger has a `snow` empty with a `snow heap` at front right (`SNOW_AT` in `digger.py`).
- Previews: `flutter test --enable-impeller --enable-flutter-gpu test/models/model_preview_test.dart`
  writes `build/previews/<id>-<view>.png` (front, three-quarter, side, exploded, hotspots, paint).

## Findings

- Toolchain: Flutter 3.50.3, Dart 3.14.3. GPU tests run here with
  `flutter test --enable-impeller --enable-flutter-gpu`.
- `Scene.initializeStaticResources()` hangs inside a `testWidgets` body; call it in `setUpAll`.
  Importing a GLB also needs real async: load the models with `tester.runAsync` and hand the stage a
  loader returning a `SynchronousFuture` (see `test/widget_test.dart`, `test/support/toys.dart`
  `DiskBundle`).
- `checkScene` sets the size and dpr 1 but not the view padding; `_insets` in the widget test fakes
  the notch and home bar.
- `loop(move, ms:)` throws if the move ends before `ms`; a move that should wait between runs must
  last the whole `ms` (the sleigh uses an ease that finishes early).
- An `oscillate` started with a phase jumps; start each one from rest at a staggered time instead.
- The Pixel 9 emulator has little free storage: the multi-ABI debug APK (184 MB) does not install.
  Use `flutter build apk --release --target-platform android-x64` (20 MB) and `adb install`.
- The working tree had unrelated changes in `examples/stickman_scene/{linux,windows}/flutter/generated_*`
  before this work; leave them alone.
- An empty `examples/shop_work_digger` folder may be left from a worker; delete it when nothing holds it.
- Fake time: the engine walks a long gap between frames in short steps, but springs still need real
  frames. One `tester.pump(3500ms)` leaves the toys mid-landing; pump frame by frame (`_frames`).
- A node made inside a `cross` callback starts on the next frame, so it differs at half frame rate.
  Make specks up front and start them with `removeWith(at:)`; give them an unseen rest pose.
- After a filter change the carousel's cards are new: card nodes are keyed by filter and slot
  (`'<filter>:<slot>'`), or a card's drawn position jumps.
- `adb` from Git Bash rewrites `/sdcard/...` into a Windows path; set `MSYS_NO_PATHCONV=1`.
- `FrameClock()` reads a real stopwatch, so in a plain `testWidgets` the engine sees only the real
  ms the pumps take. Pass `ShopApp(clock: FrameClock(now: <the test's fake time>))` (see
  `_testClock` in `test/widget_test.dart`); `checkScene` sets fake time itself.
- An element that is already leaving (`removeWith` or `remove` called) ignores a later
  `remove()`, so a melt cannot be cut short; the stage hides the older sheet instead.
- `RenderRepaintBoundary.toImageSync` captures the 3D `SceneView` too. In a debug build it asserts
  if the boundary still needs paint; `_picture` returns null then and the look changes at once.

## Checks (all passing on 2026-12-16)

- `flutter analyze lib test`: no issues.
- `flutter test test/domain test/state test/motion test/widget_test.dart`: all pass, GPU tests
  skipped. `checkScene` sheets for 360x800, 390x844 and 430x932 in `build/sheets/`.
- GPU: the widget walk with the shelf, the tree and snow taps (the 3D shelf must load without an
  error), the model previews, and `test/models/moves_preview_test.dart` (each toy's move at 8 times
  in `build/previews/moves-<toy>.png`).
- The nine motion files with `gerak_flutter:check`, each with its `tool/<file>.json`.
- Sheets for both looks: `shop-<phone>.png` (night), `shop-<phone>-day.png`, `shop-melt.png`, and
  with the shelf `shop-phone-day-3d.png` and `shop-phone-melt-3d.png`.

## Next steps

1. Milestone 2, the product page: turntable, swatches with a paint fade, hotspot labels, feature
   cards, exploded view on scroll with the blueprint canvas, the 360 tour on a `Timeline`, and each
   toy's own move. The digger's joints are nested in the GLB (`stick` under `boom`, `bucket` under
   `stick`, each at its parent's (0.5, 0, 0)), so drive them as a skeleton.
   Agreed additions for M2–M4 (screen transitions and scroll): a gerak-made hero from the card to
   the header (`place` plus an `Overlay`, an interruptible spring); a `PageRouteBuilder` whose
   animation scrubs a gerak timeline (a swipe from the left edge scrubs it back, Android back plays
   it in reverse); a `CustomScrollView` with a pinned `SliverPersistentHeader` whose `shrinkOffset`
   drives a spring; `scrollValue(section:)` with `ScrollSpan.pass` and `ScrollSpan.pin`; hotspot
   labels that `follow` the scroll; a Hero whose `flightShuttleBuilder` wraps the copy in `Moved`;
   a README section "Screen transitions and scroll". The card's button opens the product page.
2. Milestone 3: gift-sack cart and fly-to-cart as wrapped presents; a cart sheet that scrubs its
   timeline.
3. Milestone 4: checkout (steps that change on the route scrub) and the "Merry Christmas"
   order-placed screen.
4. Milestone 5: whole-trip checks, reel, README entries.
