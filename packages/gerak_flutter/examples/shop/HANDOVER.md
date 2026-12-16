# Toy shop example: handover

Status on 2026-12-16: milestones 1 and 2 (the shop screen, night and day, and the product page)
are committed and pushed up to `7c00eaa`. The back gesture fix is committed as `3268d59` but not
pushed. Milestone 3 (the gift sack and the present's flight, the README for milestones 2 and 3) is
built and tested but not committed. Pick up at "Next steps".

## How the user works

- Plan first: show a short plan and wait for an OK before editing; fold new asks into a revised
  plan and show it again (global CLAUDE.md).
- Write files with the file tools, not a shell heredoc (Git Bash on Windows breaks them).
- **The app is for portrait phones only.** No web, desktop or landscape layout (the user corrected
  this twice). The Windows runner opens a 412x892 phone-sized window for quick looks.
- Workers (subagents) may make models. Blender is installed and may be used, with the Blender skills.
- Commit and push only when asked.
- At the end of each milestone, show the contact sheet.
- The user installed the "Dart and Flutter" plugin and the "Very Good AI Flutter Plugin"
  (2026-12-16). Their skills did not load in the session that installed them; use them from a new
  session (for example the navigation, testing and animations skills).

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
2. **Product (milestone 2, done):** each card has a "Look closer" button. Opening:
   the toy hops onto a turntable, the shelf sinks, the panel makes way, the sheet rises; the name and
   price fly from the card to the page's header (gerak flyers), the colour dots fly as a Flutter
   `Hero` wrapped in `Moved` so they spin. The sheet is a `CustomScrollView`: a pinned header that
   shrinks, colours (a paint fade), size (the price digits roll), features (a tap turns the toy to
   that part), "Inside" (scrolling pulls the toy apart and a 2D blueprint follows), and a 360 tour on
   a `Timeline` with the shop's own `TourBar`. Labels are pinned to the toy's `hotspot <label>`
   nodes and follow the turn and the scroll. Drag the toy to turn it. The back button, the back
   key, the back gesture or a swipe from the left edge closes the page and plays it all in reverse.
3. **Gift sack (milestone 3, built, not committed):** the cart is a gift sack. "Add to sack" wraps
   the toy as a present in its colour on the turntable; the present hops off, a 2D twin takes over
   at its screen point (`project3d`) and flies on an arc into the sack, which counts it as it lands
   and bumps (`kick` on an add lane). The sack's page is a full page (the user chose it over a
   sheet): the sack flies from its button to the page's header, the lines come in one after
   another, a removed line is thrown out (`throwOut` via `removeWith`) and the rest glide up
   (`relayout`), quantity steppers, the subtotal's digits roll, an empty state, a greyed-out
   Checkout. See "Gift sack (milestone 3)".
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
  `TopBar` (72 px: sign, look button, sack button) sits under the status bar; the bottom panel (rounded, cream)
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

## Product page (milestone 2)

- `ui/product_route.dart`: `ProductRoutePage` sits in the nested `Navigator` in `app.dart`
  (its pages come from `ShopState.open`). `ProductRoute` is a see-through `PageRoute` that draws
  no transition of its own: its animation drives the gerak value `route` (`ProductStage.routeTo`).
  A swipe on a 20 px strip at the left edge drags it back by hand (`EdgeSwipe` and the
  `HandSwipe` mixin in `ui/page_swipe.dart`, shared with the sack's page).
- `motion/product_stage.dart` (`ProductStage`): the product part of the one engine. `routeTo(t)`,
  `inside(t)` (the explode follows `inside * route`, so the toy comes back together as the page
  closes), `aim(...)` for the flyers, `busy`, `onLeaving` (the page re-aims the flyers at the
  header as it starts to close, as the header may be scrolled or shrunk), `gone()` (resets explode,
  header and turn). `_KeepWriter` keeps the tour's nodes when the timeline rebuilds.
- `motion/product_motion.dart`: `open`, `close`, `aim` (8 args: name and price from, to, and
  scales), the turn (drag; a `_hold` run stops it), the header `shrink`, input `reset`.
- `motion/product_parts.dart`: `labelsWith` (the spot x, y and lift share one spring, 700/53, so a
  pin stays on its spot), the explode and the tour.
- `ui/product_screen.dart`: the page. Labels: a chip of `_Label.room` (220x26) whose stem and pin
  are painted outside its box by a `foregroundPainter`. `_scrolled()` shrinks the header and turns
  the dots' `HeroMode` off once they scroll out of sight. `_aimBack()` re-aims the flyers.
- `ui/blueprint_painter.dart`: the 2D blueprint; part names are placed so they do not overlap.
- `ui/parts/colour_dots.dart`, `ui/parts/rolling_price.dart`.
- The GLBs carry a `hotspot <label>` node for each catalogue feature and the shelf a `turntable`
  node (`tool/blender/shelf.py`); `test/models/hotspots_test.dart` checks them.
- Motion checks: `dart run gerak_flutter:check lib/src/motion/product_parts.dart tool/product.json
  --name productChecked --text`, and `tool/product_calm.json` with `--name productCalmChecked`.
- Reduced motion: the page only fades; the shelf does not sink; no flyers.
- `ui/parts/tour_bar.dart` (`TourBar`): the tour's play button and track in the shop's look; it
  shows how far round the toy is in degrees. The card shows the chosen size's price, so the price
  flyer flies the right price.
- `ProductStage.pack`: a node between the turntable and the toy that the present's moves shrink
  and grow; `ProductStage.wrapped` hides the labels while the toy is wrapped.

## Gift sack (milestone 3)

- Domain: `SackOpened`, `SackClosed`, `QuantityChosen`, `LineRemoved`; effects `Bagged(id,
  rgb:, count:)`, `SackOpen(overProduct:)`, `SackClose`, `Recounted`, `Unbagged(index:)`;
  `ShopState.sack`. While the sack is open the product cannot open or close, and nothing is added.
  `ShopController`: `openSack`, `closeSack`, `chooseQuantity`, `removeLine`.
- The present: `assets/models/present.glb` from `tool/blender/present.py` (a box, a `lid` with
  the `bow` on it; the `paint` materials take the toy's colour, the ribbon stays gold).
  `models/present_model.dart` `loadPresent`; `loadShopModels` loads two, one for the turntable
  and a twin for the flight.
- `motion/present_flight.dart` (`presentWith`, input `drop(dx, dy, from, to)`): the present
  falls round the toy, the lid hovers tilted and drops, the bow pops, the present crouches and hops
  (`presentHopMs`); then the 2D `present flyer` arcs to the sack and the twin spins
  (`present spin`); `pack` shrinks the toy and grows it back after the hand-over. The hand-over
  is a 34 ms crossfade between the 3D present and the twin.
- `motion/present_stage.dart` (`PresentStage`): projects the hop point to the screen, paints
  both presents, starts `drop`, publishes `flight` (the flyer's place) while it flies, and calls
  `onLanded` (`SackStage.land`) at `presentInSackMs`. `ui/present_layer.dart` draws the twin in a
  180 px `SceneView` of its own scene (`twinCamera`), inside `Moved(present flyer)`. With
  reduced motion no present flies and the count changes at once.
- `motion/sack_stage.dart` (`SackStage`): `sackLayout` (sheet top, header and button places),
  `open`, `routeTo`, `count` and `land` (the badge's number shows only when the present lands:
  `shown`), `bumps`, `unbag`. `motion/sack_motion.dart`: `sackWith` (scrim, sheet, back, header
  sack on an arc from the button, title; calm: all fade), `lineEnter`, `lineShow` (reduced
  motion: a line that moved up fades in), `lineFade`, `lineThrow`.
- `ui/parts/sack_button.dart`: `SackPainter` (a red sack with a gold drawstring; its mouth flops
  when empty), `Sack` (the header's), `SackButton` (the bump on an add lane, the badge outside
  the `Moved` with a `RollingPrice` count). `ui/parts/back_button.dart` (`PageBackButton`) is
  shared by both pages.
- `ui/sack_route.dart` (`SackRoutePage`, `SackRoute` with `HandSwipe` and `BackGesture`) and
  `ui/sack_screen.dart`: the lines (`Image.asset('assets/thumbs/<id>-<colourway>.png')`, name,
  colour and size, stepper, price, ×), `_throw` (a ghost node thrown out from the line's pose,
  then `relayout` of the rest), `_Empty` ("Find a toy" closes the sack), `_Footer` (the
  subtotal at the row's right end, Checkout greyed out).
- `app.dart`: `didPopRoute` closes the sack first, then the product page; `_pagesBusy` covers
  both pages; `PresentLayer` sits over the page.
- Pictures: `tool/blender/thumbs.py` renders `assets/thumbs/<toy>-<0..2>.png` (15, one per
  colourway); `tool/build_models.dart` skips it. The worker asked whether the train should fill
  its picture more: it stands small on its track board.

## Back on Android

The page closes with its back button, a back key or button, the phone's back gesture, and, where
the phone keeps no edge for its own gesture (iOS, Android with 3-button navigation), a swipe on a
20 px strip at the page's left edge.

- **The bug it fixes:** on Android with gesture navigation one swipe from the left edge did two
  things. The page's own strip dragged the page closed while the finger moved, and Android sent its
  back when the finger lifted. If the page had finished closing by then, `didPopRoute` saw no page
  and nothing closing, so Flutter closed the app (`SystemNavigator.pop` ends in
  `activity.finish()`). It depended on timing, so it happened only some of the time.
- `android:enableOnBackInvokedCallback="true"` in `android/app/src/main/AndroidManifest.xml` turns
  on predictive back. Without it Android ignores Flutter's `setFrameworkHandlesBack` (logcat:
  "OnBackInvokedCallback is not enabled for the application"). With it, Flutter takes back only
  while its pages can go back; with no page open Android plays its own back-to-home animation.
- `BackGesture` (`ui/page_swipe.dart`) is a `WidgetsBindingObserver` around each page (the
  product's and the sack's). `handleStartBackGesture` takes a gesture with a finger (`touchOffset`
  not null), `handleUpdateBackGestureProgress` moves the route by the gesture's progress
  (`HandSwipe.swipeTo`), `handleCommitBackGesture` closes it from there and
  `handleCancelBackGesture` springs it open (`swipeSettle`). A back key or button has no finger:
  it goes to `didPopRoute` in `app.dart`, which closes the page.
- The strip is left out when `MediaQuery.systemGestureInsets.left > 0`, so one finger never does both.
- `_ScreenState._pagesChanged` (`app.dart`) listens to the inner `Navigator`'s
  `NavigationNotification` and reports `canHandlePop || product.busy`, so a quick second back
  while the page is still closing stays the app's and `didPopRoute` swallows it.
- Flutter 3.50 targets SDK 36. On Android 16 such apps get predictive back by default and no
  `onBackPressed` or `KEYCODE_BACK`, so this is the path Android 16 phones take anyway.
- On the emulator (API 35, gesture navigation): a full swipe closes the page and stays in the app
  (3 of 3); a slow swipe shows the page following the finger; a gesture taken out and brought back
  to the edge (`adb shell input motionevent DOWN/MOVE/UP`) springs the page open again; two quick
  back keys close the page and stay in the app; a back on the shop front leaves the app. Two swipes
  0.1 s apart leave the app: the first nearly closes the page by hand, so it has gone before the
  second comes, and that one is a back on the shop front.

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
- Add lanes multiply `scale`, `scaleX/Y/Z` and `opacity`, and add every other property
  (`_multiplied` in gerak's `compose.dart`). Replace lanes take over per property.
- `element.cut()` only marks the next change as a jump; it does not stop a run. To stop one, run
  something else on the same lane (`run(_hold, {'rotateY': 0.0})` in `product_motion.dart`).
- `place(node, origin:)` gives the layout box centre without the node's own pose; the ancestors'
  transforms count, the origin's own pose too. A flyer aimed at a scaled node must add the scale
  offset itself (`_aimBack` in `product_screen.dart`).
- A `Timeline` seek back rebuilds its engine, which writes nothing at time 0, so the timeline
  detaches the nodes the old build wrote (`writer.detach(node, keep: true)`). `_KeepWriter.detach`
  also writes `rotateY: 0`, so a tour stopped part way leaves no turn.
- An `engine.draw()` from the route animation's listener outside the `transientCallbacks` phase
  made the sheet jump 397 px at open; `ProductStage.routeTo` draws only in that phase.
- A `ModalRoute` ignores pointers while a user gesture runs and while it reverses: a script needs
  about 700 ms after a let-go before the next swipe, or it fails with "no widget to drag".
- `checkScene`'s "held over text" uses node boxes: a label's box must be the chip only (its stem is
  painted outside the box), or it is flagged. `allowOverlap` takes node base names
  (`productOverlap` in `test/support/shop_tests.dart`).
- A Flutter `Hero` whose source has scrolled out of sight flies from the screen top; turn it off
  with `HeroMode(enabled: false)` while it is out of sight.
- On Android with gesture navigation, a swipe from the left edge is also the phone's back gesture:
  an in-app edge strip and the system back both fire from one swipe (see "Back on Android").
- The emulator's `/data` has 5.8 GB and Android refuses installs near 5% free
  (`INSTALL_FAILED_INSUFFICIENT_STORAGE` with about 310 MB left). Two installs failed this way
  without our noticing: the device kept running an older build, and a debug `print` that "never
  showed" was simply not in it. Check that `adb install` prints `Success`, and
  `adb shell dumpsys package dev.gerak.shop | grep lastUpdateTime`. To make room on 2026-12-16 the
  old screenshots in `/sdcard` and the example builds `dev.gerak.arm` and `dev.gerak.lists` were
  removed (`flutter run` in their example folders puts them back); the Dicoding app was left alone.
- A `print` does reach logcat (`I flutter`) in a release build.

- A `RollingPrice` whose text changes width moves its other characters when it is centred or
  follows other text: stand it at a row's end (the subtotal follows a `Spacer`). A character that
  rolls in is unseen in its first frame, as its box may still move in that frame.
- With reduced motion a line taken out has no `relayout`, so the lines below would jump up: they
  hide for two frames and fade in where they now are (`lineShow`).
- `AnimatedOpacity` or `AnimatedSwitcher` inside a `Moved` shows up in `checkScene` as "drawn
  differs"; use a gerak move on a node of its own (the sack badge's `_fadeIn`).
- Dispose a `GerakNode` in its `onRemoved`, not in a widget's `dispose`, or its element may still
  write to it ("A GerakNode was used after being disposed").
- `SceneWriter` opacity fades only a node's own materials; at 0 it hides the node and everything
  under it (`visible = false`). Poses are relative to the node's rest transform.
- A second 3D view is a second `SceneView` with its own `Scene` and camera; set its exposure with
  the shelf's (`_applyLook` in `shop_stage.dart`).
- A spring that overshoots (an underdamped `smooth`) is still moving when the check ends; drive
  such a part from the route value instead (the sack's header).
- An element that rests where it can be seen before its first run jumps in opacity when that run
  starts; make it when it starts (the sack's lines).
- On the emulator `screencap` takes about a second and `screenrecord` manages about 8 frames a
  second with half-second gaps: too coarse for the 600 ms flight. Look at the flight frame by frame
  in the GPU contact sheets; use the emulator to see that it works.
- `uiautomator dump` can return the tree from before a route change; take a screenshot instead.

## Checks (2026-12-16, milestone 3, not committed)

- `dart analyze`: no issues.
- `flutter test -x gpu`: 71 pass (about 1.5 min). New: the group "the sack" in
  `test/domain/shop_machine_test.dart`; in `test/widget_test.dart` "the sack draws nothing out of
  place" on each phone (`sackWalk`, `sackOverlap` in `test/support/shop_tests.dart`), "with reduced
  motion the sack only fades", and "the sack: it counts, steps, throws a line out, empties, and back
  closes it first".
- `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu -j 2`: 13 pass (about 3.5
  min). New: `present_3d_test.dart` and `present_day_3d_test.dart` (`presentWalk`),
  `sack_3d_test.dart`, `present_flight_3d_test.dart` (the count waits for the landing; a second
  tap while the present flies adds nothing) and `present_model_3d_test.dart`. With
  `--dart-define=SHEETS=true`: `present-3d`, `present-day-3d` and `sack-3d` in `build/sheets/`.
- Motion checks: all the earlier ones plus `presentWith`, `sackWith`, `sackCalmChecked` and
  `sackLinesChecked`, all clean.
- Emulator (release x64 APK): "Add to sack" wraps the toy and the present flies (the sack counts 1,
  then 2), the labels hide while it is wrapped, the sack's page shows the pictures, one more makes
  3 ($102.00), × empties it, and back closes the sack, then the product page.

## Next steps

1. Commit milestone 3 and push it with `3268d59` when the user asks. Leave the stickman_scene
   generated files out of every commit.
2. Ask the user about the train's pictures in `assets/thumbs/` (it stands small on its track board).
3. Milestone 4: checkout (Delivery, Payment, Review; a field with an error shakes; the card flips in
   3D for the CVV; a gift-wrap switch) and the "Merry Christmas" order-placed screen.
4. Milestone 5: whole-trip checks, reel, README entries.
