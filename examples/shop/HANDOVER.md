# Toy shop example: handover

Status on 2026-12-22: everything is built and merged into `main`, up to PR 30. The five milestones,
the editorial home, QRIS and the loading page came first; then the move to the new gerak (PR 29) and
the sack's bottom sheet with the checkout fixes (PR 30), a page again since 2026-12-23. What is left is in "Next steps".

"What it is" to "Back on Android" describe the shop as it is now. The dated sections after "Findings"
are a record of each round of work, as it was then: where one differs from the sections above it, the
sections above are right.

## How the user works

- Plan first: show a short plan and wait for an OK before editing; fold new asks into a revised
  plan and show it again (global CLAUDE.md).
- Write files with the file tools, not a shell heredoc (Git Bash on Windows breaks them).
- **The app is for portrait phones only.** No web, desktop or landscape layout (the user corrected
  this twice). The Windows runner opens a 412x892 phone-sized window for quick looks.
- Workers (subagents) may make models. Blender is installed and may be used, with the Blender skills.
- Commit and push only when asked.
- **Use Material.** The user wants Material widgets on every screen: this example exercises
  Material UI with gerak. Import `package:material_ui/material_ui.dart` (`package:flutter/material.dart`
  is deprecated in Flutter 3.50). The app is a `MaterialApp` with `shopTheme(look)`
  (`lib/src/ui/shop_theme.dart`).
- The user may run low on quota: when told so, write the handover and commit and push at once.
- At the end of each milestone, show the contact sheet.
- The user installed the "Dart and Flutter" plugin and the "Very Good AI Flutter Plugin"
  (2026-12-16). Their skills did not load in the session that installed them; use them from a new
  session (for example the navigation, testing and animations skills).

## What it is

A front-end-only Christmas toy shop, "Toy Box", that uses every part of gerak_flutter and
gerak_scene together: widgets, canvas and real 3D in one engine. Made-up prices in rupiah, hard-coded
catalogue; "Place order" only waits a moment and shows a made-up order number. The sack is not kept
when the app closes; the user said that is fine for a demo (2026-12-22).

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
   the star turns), presents between the five toys. The masthead "Toy Box" rises in letter by letter
   and a Santa hat lands on the "T". Below, a topic index (All, Vehicles, Classics, Wind-ups) and a
   sideways card carousel, with no panel behind them; swiping the cards turns the shelf
   (`scrollValue` on the `PageController`), dragging the shelf scrolls the cards. The carousel has
   no ends. Only the centre toy plays: a tap on it or its card plays its move (plus stars, flakes and
   a light cheer) and opens its page; a tap on a side toy or card slides it to the centre. A tap on the tree shakes it
   (a `kick`), chases the bulbs, spins the star, hops the presents and drops snow off its hems. The
   centre toy idles with a small loop on an `idle` add lane; a shooting star crosses every 36 s.
2. **Product (milestone 2, done):** a tap on the centre toy or its card opens its page. Opening:
   the toy hops onto a turntable, the shelf sinks, the panel makes way, the sheet rises; the name and
   price fly from the card to the page's header (`RouteFlight`), the colour dots fly as a Flutter
   `Hero` wrapped in `Moved` so they spin. The sheet is a `CustomScrollView`: a pinned header that
   shrinks, colours (a paint fade), size (the price digits roll), features (a tap turns the toy to
   that part), "Inside" (scrolling pulls the toy apart and a 2D blueprint follows), and a 360 tour on
   a `Timeline` with the shop's own `TourBar`. Labels are pinned to the toy's `hotspot <label>`
   nodes and follow the turn and the scroll. Drag the toy to turn it. The back button, the back
   key, the back gesture or a swipe from the left edge closes the page and plays it all in reverse.
3. **Gift sack (milestone 3, done):** the cart is a gift sack. "Add to sack" wraps
   the toy as a present in its colour on the turntable; the present hops off, a 2D twin takes over
   at its screen point (`project3d`) and flies on an arc into the sack, which counts it as it lands
   and bumps (`kick` on an add lane). "Add to sack" and the sack button are off
   until it has landed. The sack opens as a page as big as the checkout, sliding in from the right
   over a scrim (it was a bottom sheet from 2026-12-22 to 2026-12-23, when the user asked for the
   checkout's way). The sack flies from its button to the page's header, the lines come in one
   after another, a line is taken out by its × or a swipe to the left and Undo puts it back, the rest
   glide up, the subtotal's digits roll, and an empty sack has no subtotal or Checkout. See "Gift
   sack (milestone 3)".
4. **Checkout and order placed (milestone 4, done):** the sack's Checkout opens a checkout page
   over it; the total lifts out of the subtotal into its header. Delivery, Payment and Review are
   swipeable pages under a step bar whose highlight follows the swipe. Next checks the step, and a
   swipe stops at the first step that is not right yet; a field with a problem shakes and says what is
   wrong. Payment is by card or QRIS. Gift wrap brings a note in and the delivery choices
   glide down; the delivery highlight springs to the choice. The card preview turns over in 3D for
   the CVV. Review lists it all; Place order shows "Wrapping your toys…" for 1.2 s and makes the
   order number, and the order page comes over the sheet. See "Checkout (milestone 4)".
5. **Checks and docs (milestone 5, built):** `checkScene` over a whole shopping trip on the three
   phones, GPU tests and `renderReel` with `verify`, the example README, an entry in the root
   README. See "Milestone 5".

**Night and day (dark and light mode).** The shop opens in the phone's own setting and follows it;
the sun/moon button in the top bar switches it too. Night: the deep blue sky with the moon, white
flakes, a pale gold sleigh, the bulbs at full glow. Day: a pale blue sky with
a low winter sun, white flakes in a blue-grey rim, the sleigh a dark silhouette, the
3D shelf brighter (`dayExposure`) and its bulbs dimmer (`dayGlow`), no shooting star. The switch is
never instant: the old look melts off the screen from the top, as snow melts off a window, with a
rippling wet edge, drips running ahead of it and drops left behind (about 1.7 s; a 320 ms fade with
reduced motion). Opening the app plays no melt.

Reduced motion: snow hangs still, the lights and star stay still, no sleigh or shooting star, the
sign and hat are already in place; picks and moves cut instead of spring, and each toy plays a short
calm version of its move (`calm: true`).

## Layout (portrait)

- `ui/shop_page.dart`: a Stack. The 3D stage fills the screen, with the masthead ("Toy Box") behind
  the shelf; the `TopBar` (56 px: the look and sack buttons) sits under the status bar; the topic index
  and the carousel stand over the shelf's foot, above the bottom inset, with no panel behind them.
  Edge to edge, transparent system bars. `main.dart` locks portrait; Android and iOS manifests too.
- `ui/stage_view.dart`: `shelfCamera(size, topInset, bottomInset)`; the stand shows at `_standShown`
  (0.9) of its size. Layers: sky gradient, moon or sun, the sky canvas (sleigh, shooting stars),
  masthead, one `SceneView` that draws the shelf, the veil that dims it and the turntable in one pass,
  the falling snow, the spark canvas, an error note when 3D cannot start. `SkySpace` fits a canvas in
  the sky's own px over the view.
- `motion/sprites.dart` and `ui/sprite_painter.dart`: one `SpriteSheet`, drawn once as the stage is
  made, in both looks, has every small picture. The falling snow and the sparks are `SpriteWriter`s
  on canvases over the 3D view; `SnowWriter` makes the snow's one node a sprite for each flake. The
  specks are a `SceneSpriteWriter` in the 3D scene, so the toys and the tree hide what is behind
  them. Its texture is set in `load`, and `warmUp` gets its
  `warmUpNode()`: with no speck showing there is nothing to warm up, and the first shake of the tree
  then had a frame of about 60 ms on the phone.
  Making it waits on real work, which a test's fake time never finishes: `diskShelf` makes it with
  the models up front, and every walk over the 3D shelf ends by asking that the shelf shows.
- `ui/topic_index.dart`: the topics and the red line under the chosen one. The line is placed by
  measuring the words in the font they are drawn in (the `DefaultTextStyle` merged with the topic's
  own style); measured without it, the line stood off its word.
- `ui/toy_carousel.dart`: `PageView` with cards `cardShare` (0.84) of the width, `carouselHeight` 160.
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
  with provider over a `MaterialApp`.
- **The shop's engine** is in `motion/shop_stage.dart`, on a `GerakStage`, and its writer is
  `routeWriters<GerakNode, Object>(widgets, routeWriters<MeltSheet, Object>(sheets, routeWriters<Snow, Object>(snow,
  routeWriters<SkyThing, Object>(sky, routeWriters<Spark, Object>(sparks,
  routeWriters<Node, Speck>(SceneWriter(custom: {'glow': writeGlow}), specks))))))`.
- **The sack and the checkout have engines of their own.** Each route claims its stage
  (`ShopStage.claimSack`, `claimCheckout`: `SackSheetStage`, `CheckoutStage`) and disposes it when it
  unmounts. `SackBadge` (`ShopStage.sack`) is what outlives the sheet: the count the buttons show, the
  bumps and where presents land.
- **What the shop uses of the new gerak** (PR 29): `GerakStage` and `GerakStageScope`, `MotionPolicy`,
  `PauseWhenHidden`, pausable times, `PoseKey` and the short run calls, cues with
  `GerakHapticCueSink`, `GerakPageRoute`, `RouteFlight`, and since PR 30 `GerakPresence`,
  `SwipeAside`, `flingTo` and `MorphBox`. Left out on purpose (2026-12-22): `RouteMotion` and
  `CollapsingHeader` would flatten motion the pages already have, and `GerakReorder` has no use here,
  as the order of toys in a sack means nothing. The user turned down adding the new widgets to the
  `gerak_flutter` example for now.
- **Pacing** (`_updateScenePacing`): the 3D view stops while a sheet is over the shop, and the shelf's
  sway, lights and idles hold while a product page is open. `test/motion/scene_pacing_test.dart`.
- **60 frames a second:** `MainActivity.kt` asks Android for the screen's 60 Hz mode, but a Poco X6
  goes to 120 at each touch whatever an app asks (`preferredRefreshRate`, no touch boost and
  `Surface.setFrameRate` were tried), so gerak_flutter's `SteadyBinding` draws on every second refresh. At 120
  the graphics side fills up too: a frame took it 10 ms opening a toy, against 4 at 60. The heaviest
  part of a toy page move takes 11 to 12 ms on a Poco X6's fast cores, and 120 Hz leaves only 8.3.
  The user chose the steady 60 (2026-12-23). iOS is left as it is.
- **Slow cores after a tap** (solved 2027-01-02): a Poco X6 makes the main thread, where Flutter runs
  Dart, real-time for about a second after a touch, and Linux leaves a real-time thread on a slow
  core. The same frame took 17.5 ms there in place of 3.2. `SteadyBinding` gives the class back at
  each frame: in the release build's swipes 4 to 6% of the pictures come at uneven times, in place of
  44 to 53%. Found with a system trace; how, and all the numbers: "The cores" in the
  `gerak-smooth` skill's `references/what-costs.md`. Measure with taps and swipes (`adb shell input`
  shows it too): a run that plays by itself, or goes back with a key, hides this.
- **Where it stands** (2027-01-02, release build, 3 starts): on a phone at 31 °C 0 to 2% of the pictures
  come at uneven times, in swipes, opening and leaving a toy, and scrolling its page. At 37 to 41 °C
  opening a toy still has up to 20%; at 41 °C the phone held its fast cores at half speed.
- **Tried on top of that** (2027-01-02, 3 starts each), with no clear gain: toys of two materials,
  and `EnableHcpp` off, which had helped a lot without the fix.
- **Fewer 3D pieces:** `models/joined.dart` draws the shelf with its presents and tree, and each
  toy's pieces of one material, as one mesh while none of them has moved in its model; a moved piece
  splits its model again (`JoinWriter`, beside the `SceneWriter`). `test/gpu/joined_3d_test.dart`.
- **Fades as pictures:** gerak_flutter's `AsPicture` fades the masthead's words, the topic index and the
  toy cards as one picture each while a toy page opens or closes. By their own colours (`FadeScope`)
  every word was laid out anew in every frame. What must show through what covers it (the title
  under the hat, the button under its words) fades apart: `FadesApart`, or a picture of its own.
- **A paused 3D view still draws on any write:** `shelfTicking` off stops its ticker, but setting a
  node's transform or `visible` to something makes it draw again, for a transform even when it is the
  same. So what runs in every frame under a sheet (`_syncDimVeil`, `ProductStage._placeSpots`)
  writes only what changed, and the 360 tour holds under the sack and the checkout (`holdTour`).
- **Debug overlays:** `--dart-define=GERAK_PERF=true` (`GerakPerfOverlay`), `GERAK_INSPECTOR=true`
  (`GerakInspector`) and `PERF_HUD=true` (`ui/perf_hud.dart`).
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
  - `specks.dart`: snow, smoke and flake specks for the 3D scene. `throwSpeck` makes the node
    when the move starts and runs a `drift` with `removeWith(at:)`, so its timing does not depend on
    the frame rate. Where a speck starts is read from its 3D part in the first frame it shows.
    The tree hides what is inside it, so its snow starts at the edge of a tier and is thrown clear.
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
  no transition of its own (a `GerakPageRoute`): its animation drives the gerak value `route`
  (`ProductStage.routeTo`). A swipe on a 20 px strip at the left edge drags it back by hand
  (`EdgeSwipe` and the `HandSwipe` mixin, now in gerak_flutter, shared with the sack and checkout).
  The route also starts the name's and the price's flights: `RouteFlight.fly` between the
  `FlightSpot`s in `parts/toy_card.dart` and `product_screen.dart`, with arcs of 60 and 90 px. Each
  flies as an `AsPicture` in a `FittedBox`, drawn once: live text that changes size draws its
  letters anew in every frame. On a Poco X6 that brought the raster thread from about 4 to 5 ms a frame
  to 2.4 while a page opens, and late frames from 28-70% to 11-15% (a few runs each, 2026-12-27). This
  replaced the page's own flyers (`FlightLayer`, `flyFrom`, `aim`), removed on 2026-12-22.
- `motion/product_stage.dart` (`ProductStage`): the product part of the one engine. `routeTo(t)`,
  `inside(t)` (the explode follows `inside * route`, so the toy comes back together as the page
  closes), `busy`, `gone()` (resets explode, header and turn), `snapGone()` (closes the page at once,
  after an order). `_KeepWriter` keeps the tour's nodes when the timeline rebuilds.
- `motion/product_motion.dart`: `open`, `close`, the turn (`drag`, `release`, `face`), the header
  `shrink`, `reset` and `snap`. The header's own name and price come in as the flights land.
- `motion/product_parts.dart`: `labelsWith` (the spot x, y and lift share one spring, 700/53, so a
  pin stays on its spot), the explode and the tour.
- `ui/product_screen.dart`: the page. Labels: a chip of `_Label.room` (220x26) whose stem and pin
  are painted outside its box by a `foregroundPainter`. `_scrolled()` shrinks the header and turns
  the dots' `HeroMode` off once they scroll out of sight.
- `ui/blueprint_painter.dart`: the 2D blueprint; part names are placed so they do not overlap.
- `ui/parts/colour_dots.dart`, `ui/parts/rolling_price.dart`.
- The GLBs carry a `hotspot <label>` node for each catalogue feature and the shelf a `turntable`
  node (`tool/blender/shelf.py`); `test/models/hotspots_test.dart` checks them.
- Motion checks: `dart run gerak_flutter:check lib/src/motion/product_parts.dart tool/product.json
  --name productChecked --text`, and `tool/product_calm.json` with `--name productCalmChecked`.
- Reduced motion: the page only fades; the shelf does not sink; no flyers.
- `ui/parts/tour_bar.dart` (`TourBar`): the tour's play button and track in the shop's look; it
  shows how far round the toy is in degrees. The card shows the chosen size's price, so the right
  price flies.
- `ProductStage.pack`: a node between the turntable and the toy that the present's moves shrink
  and grow; `ProductStage.wrapped` hides the labels while the toy is wrapped.

## Gift sack (milestone 3)

- Domain: `SackOpened`, `SackClosed`, `QuantityChosen`, `LineRemoved`, `LineRestored`; effects
  `Bagged`, `SackOpen`, `SackClose`, `Recounted`, `Unbagged`, `Rebagged`; `ShopState.sack`. While the
  sack is open the product cannot open or close, and nothing is added. `ShopState.takenOut` is the
  line taken out last and where it stood, for Undo; opening or closing the sack, or opening the
  checkout, forgets it. `ShopController`: `openSack`, `closeSack`, `chooseQuantity`, `removeLine`,
  `restoreLine`.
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
  `onLanded` (`ShopStage._landInSack`, which calls `SackBadge.land`) at `presentInSackMs`. `ui/present_layer.dart` draws the twin in a
  180 px `SceneView` of its own scene (`twinCamera`), inside `Moved(present flyer)`. With
  reduced motion no present flies and the count changes at once.
- `motion/sack_stage.dart`: `sackLayout` (the sheet's top, as the checkout's, the header and button
  places); `SackBadge` (`count`, `land(flying:)`: the number shows a present only once it lands, less
  those still flying; `bumps`); `SackSheetStage`: `open`, `routeTo`, `gone`.
- `motion/sack_motion.dart`: `sackWith` (scrim, sheet, header sack on an arc from the button, title;
  inputs `route`, `open`; calm: all fade), `lineArrive` (as the page
  opens; it never fades, which would cost the slide a layer a line), `lineEnter` (Undo), `lineThrow` (the ×), `lineAside` (a
  swipe), and for reduced motion `lineShow` and `lineFade`.
- `ui/parts/sack_button.dart`: `SackPainter` (a red sack with a gold drawstring; its mouth flops
  when empty), `Sack` (the header's), `SackButton` (the bump on an add lane, the badge outside
  the `Moved` with a `RollingPrice` count). `ui/parts/back_button.dart` (`PageBackButton`) is
  shared by both pages.
- `ui/sack_route.dart` (`SackRoutePage`, `SackRoute` with `HandSwipe` and `BackGesture`) and
  `ui/sack_screen.dart`: the round back button (key `sack back`), the header, and the lines
  (`Image.asset('assets/thumbs/<id>-<colourway>.png')`, name, colour and size, stepper, price, ×) in
  a `GerakPresence`, which keeps a line until it has flown out and glides the rest into place.
  `_SwipeLine` (`SwipeAside`, left only, "Take out" under it), `_UndoBar` (key `undo`), `_Empty`
  ("Find a toy" closes the sack), `_Footer` (the subtotal and Checkout; none when the sack is empty).
  The −, + and × buttons and every page's back button take a tap on 48 px.
- While every line fits, the list does not clip, so a thrown line flies over the header; a list that
  scrolls clips it.
- Tests: `test/sack_page_test.dart`, `test/motion/sack_badge_test.dart`, and Undo in
  `test/domain/shop_machine_test.dart`.
- `app.dart`: `didPopRoute` closes the sack first, then the product page; `_pagesBusy` covers
  both pages; `PresentLayer` sits over the page.
- Pictures: `tool/blender/thumbs.py` renders `assets/thumbs/<toy>-<0..2>.png` (15, one per
  colourway); `tool/build_models.dart` skips it. The worker asked whether the train should fill
  its picture more: it stands small on its track board.

## Checkout (milestone 4)

The approved plan, all built (the user said "start milestone 4 with your recommendation", then "use material"):

1. The sack page's Checkout opens a checkout page over the sack, route-driven; the total flies from
   the sack's subtotal to the checkout's total. Back goes back a step at a time, then to the sack.
2. Delivery, Payment, Review as swipeable pages; a step bar follows the swipe (`scrollValue` on the
   `PageController`): a pill slides and stretches, finished steps show ticks. Next checks the step,
   and a swipe stops at the first step that is not right yet.
3. Delivery: Material fields (name, address, town, postcode); Sleigh express Rp59.000 or Reindeer post
   free, with a highlight that springs (`place`); a gift-wrap switch (+Rp25.000) that opens a note,
   the parts below glide (`relayout`).
4. Payment: a card preview that shows the number, name and expiry as typed and turns over in 3D for
   the CVV (`Perspective` + `DepthStack`). A real Luhn check; the hint is 4242 4242 4242 4242.
5. Errors shake (a `kick` on an add lane `shake`, 45 ms stagger).
6. Review: lines, delivery, wrap, card, totals, "Change" links; "Place order · <total>" shows
   "Wrapping your toys…" for about 1.2 s (`placingMs`).
7. The order-placed page (built 2026-12-16, see "Order page" below): snow and stars burst,
   "Merry Christmas!" comes in letter by letter (`splitText`) and swings, the order number rolls,
   the sky's sleigh swoops down and takes the sack, "Back to the shop" empties the sack and closes
   every page (`OrderFinished`).
8. Reduced motion: steps fade (`pagesTurn`), no shake (red edge and message only), the card
   crossfades, what moves under the gift note hides for two frames and fades in (`lineShow` on a
   `show` add lane); the order page has no burst or sleigh, and the letters, number and sack fade.
9. Tests, emulator run with the real keyboard, contact sheets, README "Checkout" section.

What is where:

- The swipe's stop: `furthestStep` in `domain/checkout.dart` gives the first step with something wrong
  in it, and `StepPhysics` (`ui/parts/step_physics.dart`) lets the pages go no further. A drag of 24 px
  against it shows the problems once (`_scrolled` in `checkout_screen.dart`). Going back is always
  free. Before 2026-12-22 a swipe could reach Review with an empty form: the way back was started
  inside the scroll's end notification, which then replaced it. Keep any page turn that answers a
  scroll notification in a post-frame callback. Test: `test/checkout_swipe_test.dart`.
- The step pill is a `MorphBox` that takes its width from the pose, so its ends stay round as it
  stretches (it was `scaleX`).
- Domain: `lib/src/domain/checkout.dart` (`CheckoutStep`, `Delivery` with `title`, `when`,
  `price`; `Field`; `CheckoutForm`; `problemOf`/`problemsOf` with the messages; `totalOf`,
  `luhn`, `cardGroups`, `orderNumberOf`; `Checkout` state). Events `CheckoutOpened`,
  `CheckoutBack`, `CheckoutClosed`, `StepChosen`, `FieldChanged`, `DeliveryChosen`,
  `GiftWrapChosen`, `OrderPlaced`, `OrderConfirmed`, `OrderFinished`; effects `CheckoutOpen`,
  `CheckoutClose`, `StepTo`, `Shaken`, `Retotalled`, `Placing`, `Placed`, `OrderClose`. The
  form is kept in `ShopState.form` after the checkout closes (the note is dropped after an order).
- Motion: `lib/src/motion/checkout_motion.dart` (`checkoutWith`, `checkoutCalmChecked`; checked
  with `tool/checkout.json` and `tool/checkout_calm.json`) and `checkout_stage.dart`
  (`CheckoutStage`, `checkoutLayout`), claimed from `ShopStage` by the checkout's route.
- UI: `ui/checkout_route.dart` (`CheckoutRoutePage`, `CheckoutRoute with HandSwipe`; the back
  gesture drags the page only on Delivery, via `BackGesture(takes:)`), `ui/checkout_screen.dart`
  (scrim, sheet, header, step bar, `PageView`, footer button, total layer, back button),
  `ui/checkout_steps.dart` (fields, `DeliveryStep`, `DeliveryChoice`, `PaymentStep`,
  `ReviewStep`, formatters), `ui/parts/step_bar.dart`, `ui/parts/card_preview.dart`. The sack's
  footer is now a `FilledButton` (key `checkout`) that measures the subtotal for the flight.
- `app.dart`: `MaterialApp`, pages add `CheckoutRoutePage`, `didPopRoute` steps back (or finishes
  the order), `onDidRemovePage` closes the checkout, `_pagesBusy` includes `checkout.busy`.
  `ShopApp(form:)` pre-fills the form for walks that cannot type.

### Order page

The plan the user approved ("Build it", 2026-12-16): the checkout sheet's last state, not a new
route, so Back, the back key and "Back to the shop" all end the order the same way.

- Motion: `lib/src/motion/order_motion.dart` (`orderWith`, `orderCalmChecked`, `orderLayout`,
  `OrderFlight` with the sleigh's two `pathOf` paths; moves `letterDrop`, `digitRoll`, `riseIn`,
  `fadeIn`, `sackRide`, `sleighSwoop`). Inputs `start(width, height, bottom)` and `clear`. The 18
  sparks throw themselves out (`removeWith(throwOut)`) and are not kept. The sleigh and the sack
  fade in and out over 150 ms off the screen, so the motion check sees no opacity jump. Checked
  with `tool/order.json` and `tool/order_calm.json` (two orders, the second on a 320 x 470 page).
- Stage: `lib/src/motion/order_stage.dart` (`OrderStage`, `OrderThing` = `OrderSpark`,
  `OrderSack`, `OrderSleigh`), owned by `CheckoutStage`. `CheckoutStage.placed` starts it on
  `Placed`, and it goes with the checkout's route. The old order number's nodes are disposed only at the
  next order or with the stage, because the engine lets go of them on its next frame (disposing at
  once threw "A GerakNode was used after being disposed").
- UI: `ui/order_panel.dart` (`OrderPanel`: title, label, number, note, the canvas, the sparks' own over it, the button,
  keyed `back to the shop`), `ui/order_painter.dart` (`drawOrder`: the sack, and the sky's
  sleigh through the new public `drawSleigh` in `sky_painter.dart`). `checkout_screen.dart` lays
  the panel over the sheet below the header (`checkoutHeaderHeight`), switches the back button to
  "Back to the shop", hides the edge swipe, and keeps the last cart while the page closes.
  `CheckoutLayout` gained `bottom` (the system bar).
- Tests: `orderWalk` and `orderOverlap` in `test/support/shop_tests.dart`; in `widget_test.dart`
  the walk on three phones, the calm walk, and a test that the letters land, the number rolls in,
  the sleigh is drawn and "Back to the shop" empties the sack with nothing left on the canvas.
  `test/gpu/order_night_3d_test.dart` (phone 0) and `order_day_3d_test.dart` (phone 2) run on the
  user's PC only. `testShelfWalk` and `shopWithShelf` take a `form`.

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
- `BackGesture` (now in gerak_flutter) is a `WidgetsBindingObserver` around each page (the
  product's, the sack's and the checkout's). `handleStartBackGesture` takes a gesture with a finger (`touchOffset`
  not null), `handleUpdateBackGestureProgress` moves the route by the gesture's progress
  (`HandSwipe.swipeTo`), `handleCommitBackGesture` closes it from there and
  `handleCancelBackGesture` springs it open. A back key or button has no finger:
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
  Each toy has two materials: its paint, and one palette for all its other colours
  (`palette_join`, also for a part that is a single mesh), so a toy that stands still is drawn in
  two pieces. `test/models/toy_materials_test.dart` holds that.
- The digger has a `snow` empty with a `snow heap` at front right (`SNOW_AT` in `digger.py`).
- Previews: `flutter test --enable-impeller --enable-flutter-gpu test/gpu/model_preview_test.dart`
  writes `build/previews/<id>-<view>.png` (front, three-quarter, side, exploded, hotspots, paint).

## Findings

- flutter_scene is pinned at 0.25.1, whose world is right-handed; 0.24's was its mirror.
- Run `test/widget_test.dart` as a whole file, or in parts with `--total-shards 4 --shard-index <n>`:
  a single test run by name can fail because the fonts are not loaded. A new test file calls
  `loadSdkFonts` itself.
- A `Move`'s number must be a double: `x ? a : 0` passes an int and throws. Write `0.0`.
- `dart format lib test` also rewrites files that were not formatted before; format only the files you
  change.
- To try it on a phone: `flutter build apk --release --target-platform android-arm64`, then
  `adb install -r build/app/outputs/flutter-apk/app-release.apk`. The manifest turns Flutter GPU on, so
  a release build shows the 3D shelf.
- Toolchain: Flutter 3.50.3, Dart 3.14.3. GPU tests run here with
  `flutter test --enable-impeller --enable-flutter-gpu`.
- `Scene.initializeStaticResources()` hangs inside a `testWidgets` body; call it in `setUpAll`.
  Importing a GLB also needs real async: load the models with `tester.runAsync` and hand the stage a
  loader returning a `SynchronousFuture` (see `test/widget_test.dart`, `test/support/toys.dart`
  `DiskBundle`).
- `checkScene` and `renderReel` take `padding:` for the notch and home bar (the shop's walks pass
  each phone's); `insets` in `test/support/shop_tests.dart` is only for plain widget tests now.
- `loop(move, ms:)` holds where a shorter move ended until the next round (the sleigh flies for
  `sleighFlightMs` of each `sleighEveryMs`; the shooting star holds its last streak).
- `oscillate` with a `phase` starts from rest and reaches its phase in a quarter period
  (`fromRest: false` for the old jump to the phase).
- The Pixel 9 emulator has little free storage: the multi-ABI debug APK (184 MB) does not install.
  Use `flutter build apk --release --target-platform android-x64` (20 MB) and `adb install`.
- On 2026-12-17 the example moved from `packages/gerak_flutter/examples/shop` to `examples/shop` at
  the top of the repo; its pubspec points at `../../packages/gerak_flutter` and `../../packages/gerak_scene`.
- Fake time: the engine walks a long gap between frames in short steps, but springs still need real
  frames. One `tester.pump(3500ms)` leaves the toys mid-landing; pump frame by frame.
- A node made inside a `cross` callback starts on the next frame, so it differs at half frame rate.
  Make specks up front and start them with `removeWith(at:)`; give them an unseen rest pose.
- After a filter change the carousel's cards are new: card nodes are keyed by filter and slot
  (`'<filter>:<slot>'`), or a card's drawn position jumps.
- `adb` from Git Bash rewrites `/sdcard/...` into a Windows path; set `MSYS_NO_PATHCONV=1`.
- `FrameClock()` reads a real stopwatch, so in a plain `testWidgets` the engine sees only the real
  ms the pumps take. Pass `ShopApp(clock: testClock(tester))` (`test/support/shop_tests.dart`);
  `checkScene` sets fake time itself.
- An element that is already leaving ignores a later `remove()`; `remove(now: true)` cuts its exit
  short. A second melt does that to the first (`meltWith` in `melt.dart`).
- `RenderRepaintBoundary.toImageSync` captures the 3D `SceneView` too. In a debug build it asserts
  if the boundary still needs paint; `_picture` returns null then and the look changes at once.
- Add lanes multiply `scale`, `scaleX/Y/Z` and `opacity`, and add every other property
  (`_multiplied` in gerak's `compose.dart`). Replace lanes take over per property.
- `element.cut()` only marks the next change as a jump; it does not stop a run. `element.stop(lane:)`
  stops runs where they are.
- `place(node, origin:)` gives the layout box centre without the node's own pose; the ancestors'
  transforms count, the origin's own pose too. `drawn: true` counts the node's own pose.
- A `Timeline` seek back rebuilds its engine, which writes nothing at time 0, so the timeline
  detaches the nodes the old build wrote (`writer.detach(node, keep: true)`). `_KeepWriter.detach`
  also writes `rotateY: 0`, so a tour stopped part way leaves no turn.
- gerak_flutter draws a run started while a frame builds in that frame, so the shop needs no
  `engine.draw()` calls for it. Hero builds the new page offstage for one frame with its route
  animation at 1; `GerakPageRoute` ignores the value while `offstage`, or the sheet would jump.
- `GerakOwner` (gerak_flutter) gives a widget its own node and disposes it after the engine lets it
  go: `SackButton` and the sack's `_SwipeLine` use it.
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
- Material in `checkScene`: M3's stretch overscroll is a transform and is flagged; `ShopScrollBehavior`
  uses the glow instead. Material's error line fades and slides in by itself ("drawn differs"), so a
  field's problem is shown as its helper line in red, with the error borders (`CheckoutField`).
- A `Moved` whose node has no element is `Offstage`, and finders skip it: every node a screen
  wraps needs an element, even one that only holds still (the delivery choices, the card).
- A widget with a constant transform (`Perspective`) that enters a `Moved`'s subtree as a
  `PageView` builds a page is flagged as "drawn differs"; give it a still node of its own.
- An enhanced enum's own field `name` hides `Enum.name` (`Delivery` uses `title`).
- `MaterialApp`'s default text style is red with a double underline (`_errorTextStyle`): the screen
  sets its own `DefaultTextStyle`. A button's `textStyle` replaces the text style around it, so
  the theme names the font in it (else tests draw the blocky test font).
- On Android a sideways drag that starts on a text field moves its cursor, not the `PageView`;
  tests swipe the pages from the card.
- Material fades of a field's error line take about 167 ms; a test that looks sooner still finds it.

## Checks (2026-12-16, after the payment-walk fixes and the order page)

- `flutter analyze`: no issues.
- `flutter test -x gpu`: 99 pass (with `--dart-define=SHEETS=true`), 5 of them the order page,
  4 of them the two small fixes.
  gerak_flutter: 71 pass, `flutter analyze lib test` no issues.
- Motion checks: `checkoutWith` (`tool/checkout.json`), `checkoutCalmChecked`
  (`tool/checkout_calm.json`), `orderWith` (`tool/order.json`) and `orderCalmChecked`
  (`tool/order_calm.json`) all clean.
- Order sheets `order-small`, `order-phone`, `order-large`, `order-calm` looked right. On its way
  down the sleigh passes over the order note for a moment; the closing frame shows the total flyer
  over the note (the same known flyer issue).
- GPU suite: not run. In the cloud machine every GPU test skips (no Impeller), so run
  `flutter test -t gpu` on the Windows PC.
- Contact sheets `checkout-phone`, `checkout-small`, `payment-phone`, `payment-calm` looked right.

The two small fixes (the user picked "Small fixes first", 2026-12-16):

1. No problem line is cut off. `FieldPair` in `checkout_steps.dart` puts town and postcode, and
   expiry and CVV, side by side, or one under the other below 340 px (`FieldPair.sideBySide`),
   where half the width cut "Enter your postcode" and the card's lines short. The CVV's message is
   now "Enter 3 digits" (it was cut on the phone too). Test: "no problem line is cut off" on all
   three phones; it uses `loadSdkFonts`, now exported from `package:gerak_flutter/testing.dart`,
   since the test font is wider than Roboto.
2. The total no longer flies back down over the fields as the checkout closes. Closing from fully
   open (`CheckoutStage.routeTo` calls the motion's `leave` input), it rides out with the sheet and
   fades over the last 40% of the route; `open` arcs it up from the subtotal as before. The motion
   check scripts call `leave` before their closing sweep. Test: "closing the checkout, its total
   rides out with the sheet instead of over the fields" (it fails without the fix).

The stacked fields made the delivery step taller on the small phone, which brought back the
`relayout` problem below: the gift note pushed the delivery choices out of the list's painted part
and they vanished instead of gliding. The delivery step is now a `SingleChildScrollView` over a
`Column`, which paints everything (clipped), so the choices glide out of view.

What fixed the 4 failing payment walks:

1. `scene_check.dart` (gerak_flutter): `_ownersInside` leaves out values at rest (an identity
   `Transform`, `Opacity`/`FadeTransition` at 1, `FractionalTranslation` at zero). The phone
   walks failed because the Delivery page left the `PageView` and took the gift-wrap `Switch`'s
   constant `Opacity(1)` with it. Test: "a transform or opacity at rest that comes or goes draws
   nothing different" in `test/testing/scene_check_test.dart`.
2. `shop_theme.dart`: `floatingLabelBehavior: FloatingLabelBehavior.always`. The calm walk failed
   on the CVV: Material fades a field's hint in on focus (an `AnimatedOpacity` in its decorator;
   `hintFadeDuration: Duration.zero` alone still flagged it). With the label always above the box
   the hint shows from the start. The user chose this over floating labels with a still node per
   field.
3. `checkout_motion.dart`: the `show` input `cut()`s the delivery pick before its fade, so the calm
   check reads the instant hide as deliberate.

Because the label now sits on the box's top edge, `CheckoutField` has a 6 px gap below it
(`_fieldGap` in `checkout_steps.dart`), so an error line no longer touches the next label. A
`ListView` paints only what is in view, so `relayout` cannot glide a node pushed out of view, and
the scene check flags the jump; that is why the delivery step is a `SingleChildScrollView` now.
Making `relayout` start shifts for unpainted nodes turned the jump into a one-frame blink, so that
was not kept.

## Milestone 5 (2026-12-16; the user said "commit and push, do milestone 5")

- `tripWalk` and `tripOverlap` in `test/support/shop_tests.dart`: one whole trip (train, digger
  closer look, two into the sack, the sack, one more, checkout, Place order, the sleigh, back to the
  shop, the stacking rings under Classics). Only the centre carousel card takes a tap, so the rings
  are reached by a drag of -260 and a tap on `card rings/1`.
- Tests in `widget_test.dart`: "a whole shopping trip draws nothing out of place" on each phone
  (sheets `trip-small`, `trip-phone`, `trip-large`), "with reduced motion a whole shopping trip only
  fades" (`trip-calm`), and "a whole shopping trip renders the same frames twice" (`expectTripReel`:
  10 fps into a temporary folder, or with `--dart-define=REEL=true` 30 fps into `build/reel/trip/`
  with `trip.mp4` and the sheet `trip.png`). `test/gpu/trip_3d_test.dart` walks it over the 3D
  shelf by night (not run here: no GPU).
- `renderReel` (gerak_flutter `reel.dart`) takes a `SceneScript` as `script` in place of `ms`: its
  taps and drags play at their frames, the length is the script plus its `settle`, and a missing
  target goes in `errors`. Tests in `test/testing/scene_check_test.dart`. Documented in the guide,
  the gerak-check skill and the timeline-reel reference.
- What the trip found, all fixed with tests that fail without the fix:
  1. After an order the sack button still counted the old toys. `ShopStage` now counts none on
     `OrderClose` (`sack.count(0)`); the order-page test checks the count and the "Sack, empty" label.
  2. `RollingPrice` showed two dollar signs while a price grew a digit ($76.00 to $110.00): the old
     "$" rolled out in a digit's place. The sign in front now has its own key (a new one when the
     length changes), digits are counted from the right after it, and a digit the price grows rolls
     in from below. `RollingPrice` is a `StatefulWidget` now, to know which digits are new.
  3. A changed price showed its new value at rest for one frame before rolling (seen in the reel).
     The roll now shows in the frame it starts (gerak_flutter draws runs started mid-frame). Test: `shownPrice` in the sack test reads "$76.00" on the frame of the tap.
- Checks: `flutter test -x gpu --dart-define=SHEETS=true` 104 pass; gerak_flutter 73 pass; analyze
  clean in both; the checkout motion checks clean. The 32 s reel at 30 fps rendered the same twice.
- README: the shop's "A whole trip, and a reel of it"; the root README lists the shop and its run
  line.

## Gerak improvements (2026-12-16; the user said "All six")

Six changes to gerak and gerak_flutter from what the shop work ran into, each with tests (see
Findings for where the shop now uses them in place of hand fixes):

1. A run started while Flutter builds a frame is drawn in that frame (`FrameAwareClock.midFrame`),
   so no hand `engine.draw()` calls are left.
2. `GerakOwner` mixin makes and disposes a widget's node (`own(engine, rest)`).
3. `element.stop(lane:)` and `remove(now: true)`.
4. Scene check: `padding:` gives the view a notch and home bar, a "drawn differs" finding names
   the Flutter widget behind it, and a Moved whose node is never written or shown is a warning.
5. `loop` holds where its move ended; `oscillate` with a phase starts from rest (`fromRest`).
6. `place(node, drawn: true)` counts the node's own pose.

Checks: gerak 360 pass, gerak_flutter 80, shop 104 (`-x gpu`), lists 50, helix 49, bang_motion 29,
reel 21, stickman_scroll 23, landscape 18, stickman_scene 30, arm 20; analyze clean. gerak_scene's
three scene writer tests fail here without Impeller (also before these changes), so they need a GPU run on the PC with the
GPU tests. Committed and pushed on the user's word (cad3c0f).

## Editorial home (2026-12-17; branch shop-editorial, the user said "build it in separate branch, and show me")

The home screen reads as a magazine cover. Merged into `main` since.

- Type: Fraunces (OFL, assets/fonts, from @fontsource/fraunces) for the masthead, toy names and prices; `serif` in look.dart.
- Masthead "Toy Box" (top_bar.dart `Masthead`) is drawn on the stage behind the 3D shelf, under the top bar (TopBar.height 56, which now holds only the look and sack buttons). The letters rise once with easeTo; the hat still lands and wobbles.
- The stage fills the whole screen and the shelf's front toy sits in its middle (shelfCamera with no top inset). The topic index and toy pages stand over its foot with no panel behind them: the sky shows through (user's ask, "remove the background in lower panel, so it is a see through").
- Topic index (topic_index.dart) replaces filter_chips.dart; keys stay 'chip all' / 'chip <name>'. Its underline springs to the picked topic (`stage.underline`), made in the same frame from build; with reduced motion it fades out, moves and fades in. It moves on a tap, not along with the swipe.
- Toy pages (toy_card.dart): no card box, a serif headline, two-line blurb, a hairline, the price as text, colour dots and the red "Look closer" button (the user asked to keep it a button). The number row ("01 / 05", rule, kicker) and the issue line were taken out on the user's ask. carouselHeight 160.
- Page turn (motion/page_turn.dart): when the centre page changes, its headline cuts below its mask (faded, so the scene check's jump test excuses the cut) and rises in; it drifts against the swipe in an add lane; side pages fade to 0.2. None of it runs with reduced motion.
- Colours: night is navy with warm off-white ink; day is cream with dark ink; red is the one accent.
- gerak_flutter capture.dart now loads the app's own fonts from FontManifest.json, so contact sheets and reels draw Fraunces.
- Checks: 104 shop tests and 80 package tests pass. Browse reels were rendered for the user (not kept as a test).
- On a real phone, check that the toy pages read well over the shelf's foot; a soft fade behind them is the fallback if not.

## After-order fix (2026-12-17; the user reported a hang after a purchase, "fix it on editorial")

- Bug: "Back to the shop" takes the toy page, the sack page and the checkout away at once. The
  Navigator plays only the top route (checkout) back; the routes under it are removed with no
  animation, so their stages never heard "gone". From the toy page's sack: the toy stayed lifted
  and the shop front stayed hidden. From the shelf's sack button: the sack stage stayed busy, so
  the sack button didn't open again.
- Fix (shop_stage.dart, OrderClose): the toy page closes and the sack page follow the checkout's
  route as it plays back (CheckoutStage.onRoute), and are gone with it at 0, so the front comes
  back with the sheet and nothing jumps.
- test/after_order_test.dart covers both paths, with and without reduced motion; it loads the
  app's fonts, since the test font's wide boxes overflow the masthead when the file runs alone.
- Checks: 108 shop tests pass (`-x gpu`), analyze clean. GPU tests not run here.

## Cover polish, QRIS and the loading page (2026-12-17, branch shop-editorial, merged)

- Engine: a write that dirties a widget while it builds no longer throws (gerak engine.dart redraws
  up to `_redrawLimit` passes; tests in packages/gerak test/core/mid_frame_test.dart).
- shelf.glb rebuilt so the turntable keeps its own materials (the red ribbon over a toy's name
  went missing after a product page closed).
- Masthead: its capitals' tops level with the top bar's buttons (`TopBar.buttonsTop`); at most
  56 px and 24 px clear of the buttons (user: "room to breathe"). TopBar is only its buttons now,
  placed at the right.
- Shop front: the stand shows 10% smaller (`_standShown` in stage_view.dart moves the camera back
  along its line, measured at the stand's middle). The product page's turntable is placed from the
  camera, so it is unchanged. The topic index stays clear of the stand's foot (`shelfCamera`
  bottomInset).
- Product page: a veil dims the shelf and the turntable shows in a 3D view of its own over it
  (`standScene`); the other toys sink into the shelf as the chips' filter does, on the route.
- Money is rupiah: whole rupiah ints, `formatPrice` writes "Rp349.000".
- QRIS: a Card | QRIS choice on the payment step (its outline springs across). Placing a QRIS order
  raises a white ticket with a real-format QRIS payload (domain/qris.dart: EMV tags and CRC-16),
  its code printing in, a 15:00 countdown, Cancel, and "Paid. Thank you!" after a pretend bank
  (`qrisPaidMs`). "QRIS" is plain text, not the official mark. Uses the `qr` package.
- Launch: the native launch screens are the sky's colour (night navy, day blue, by the phone's
  dark mode) with the gift sack in the middle (Android before 12, Android 12+ splash, iOS
  storyboard with a named colour). The app icon is the sack in the snow at night, with an adaptive
  icon on Android. `flutter test tool/launch_art_test.dart` draws all of them from SackPainter;
  sizes in lib/src/ui/launch.dart.
- Loading page (ui/loading_page.dart, motion/loading_motion.dart): the launch screen's colour and
  sack, the shop's snow, and a string of 7 bulbs, one per model (`shopModelCount`), lit as
  `ShopStage.loadedModels` counts them. Then the bulbs twinkle, the sack hops, and the page lifts
  away as the shop opens under it: `ShopApp.loading` holds `ShopController.start()` until then,
  and the carousel builds its cards only once started, so they spring in. Reduced motion: the
  bulbs only light and the page fades. When the 3D view fails it fades at once. Tests leave it
  off unless they pass `loading: true` (or `eachModel` to `shopWithShelf`).
- Type (user: make the sack page onwards match the home page): ui/type.dart holds the rule.
  Fraunces 600 for page titles, toy names and money (`titleStyle`, `nameStyle`, `moneyStyle`,
  `totalStyle` for the sack's subtotal and the checkout's total that flies from it); Fraunces
  italic for the line under a title (`lineStyle`); small spaced capitals for labels and section
  headings (`Label`, the topic index's style). Roboto stays for buttons, fields, choices, the step
  bar and body text. "Merry Christmas!" is set like the masthead. Section headings show in
  capitals, so walks that find them by text use the capitals ("WHERE IT GOES").
- GPU tests draw the 3D view only at the frames a walk names (`drawScenes`, `atFrame`), which
  took a product walk from minutes to seconds.

## The new gerak (2026-12-18 to 2026-12-22, PR 29 and before)

- Smooth on a Poco X6 (2026-12-18): frames go through SurfaceControl (`EnableHcpp` in the Android
  manifest), the 3D view's pixel ratio is capped at 1.75, labels and the masthead fade their own
  colours instead of a layer, the snow is one element, and toys sunk into the shelf are not drawn.
- The sack and checkout stages moved to their routes, the name and price to `RouteFlight`, and the
  swipe and back gesture code to gerak_flutter.
- flutter_scene 0.25.1 (PR 28).
- `GerakStage`, `MotionPolicy`, `PauseWhenHidden`, cues with haptics, typed poses and the two debug
  overlays (PR 29). Tests: `test/modernization_test.dart`, `test/flight_retarget_test.dart`.

## Sack sheet and checkout fixes (2026-12-22, PR 30)

- The user asked what the shop should use of the new gerak and what else to improve, then said "do
  everything else in new branch". Two of the ideas were turned down: moving the tree's star off the
  tagline ("that is fine") and saving the sack ("it just a demo so it is fine").
- Built: the sack's sheet, swipe to take out, Undo, the empty state, 48 px buttons, every "Add to
  sack" tap counted, the topic line, the round step pill, the old flight code removed; and the bug
  the user found, that a swipe went past an empty checkout form.
- Checks: `flutter analyze` clean; 148 tests pass without the 3D view (`-x gpu`); the motion checks of
  the changed files clean. GPU tests: the sack, the present, the product page (night and reduced
  motion) and the whole trip pass; the others were not run.
- Installed as a release build on the user's phone (Android 16). The user tried it: "all ok".

## Sack page and buttons that wait (2026-12-23)

- The user asked for "Add to sack" to be off until its animation ends, for the other buttons that
  should wait too, and for the sack to show like the checkout: full size, a scrim, from the right.
- Off while something runs: "Add to sack" (dimmed) and the sack buttons while a present flies
  (`PresentStage.flight`); the checkout's Next and Place order while the steps slide
  (`_CheckoutScreenState._turning`), as a double tap was taken for the next step's button; the look
  button while the old look melts (`ShopStage.lookMelting`). The phone's own dark setting still
  changes the look at once.
- Left alone on purpose: back, the steppers, colours, sizes, features and filters.
- PR 36, whose test wanted every "Add to sack" tap to count, was closed unmerged.
- The toy page stays a full page.

## Next steps

Nothing is in progress. Open ends, none asked for:

1. Run the GPU tests that PR 30 left out:
   `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu -j 2`.
2. Ask the user about the train's pictures in `assets/thumbs/` (it stands small on its track board).

## Toy names, one tap to a toy, and one place for the sack (2026-12-27)

- The user asked for no "Look closer" button: a tap on the centre toy or its card now plays its move and opens its page at once (`openToy`, `ProductOpened`). On the page a tap on the toy plays it again, as before.
- The headline no longer rises from behind a mask on a swipe ("right now it looks cut"). It fades with the rest of its card's text (`fadeBeside`) and drifts against the scroll. Two letter by letter versions were tried on the web and turned down by the user: thin to bold, and gray to black.
- The sack button was at the bottom left of a toy's page and at the top right of the shop front, which the user found inconsistent. It is at the top right on both. `ProductScreen` has its own `SackButton` where the front's stands, from its first frame, and `front sack` hides the front's while the route is above 0. "Add to sack" has the bar at the foot to itself. The present flies up to the sack, on a flatter arc (36 px, was 150) that keeps it on the screen.
- A toy the filter hides shrinks into its own plate (`sunk`, motion/shop_front.dart). It used to sink 1.25 down through a shelf 0.34 deep, so it was seen under it on a wide screen, and its spring bounced `visible` back over 0, so it blinked. `_hideSpring` does not bounce, and `visible` ends a little below 0. A hidden toy is not drawn, which is why it is hidden and not faded.
- `FadesApart` was for the button and the shop does not use it now; it is part of gerak_flutter's `AsPicture`.

## Pictures and the steady 60 come from gerak (2026-12-27)

- The shop's `PictureFade` and `TextPicture` are now one widget in gerak_flutter, `AsPicture`: with a `node` it is a picture while it fades, without one it is a picture all the time, for something around it to scale. `SteadyFrames` moved there too. The numbers above were measured with the shop's own versions.
- Measured on the Poco X6, 3 alternating runs of each build (main at 4b5672a, then 709fcab), in the first 800 ms of a page opening: no clear difference. In the order of the runs, for the digger: late frames 22, 29, 13% before and 22, 10, 28% after; raster 1.8, 1.9, 1.8 ms a frame, then 1.7, 1.8, 1.9; UI 8.7, 10.6, 6.0 ms, then 12.2, 6.3, 11.6. For the train: late 40, 55, 14%, then 57, 13, 54%; raster 2.6, 2.6, 2.3 ms, then 2.6, 2.4, 2.6; UI 15.1, 15.4, 8.5 ms, then 15.8, 8.8, 15.4.
- Each build's one quick run was the one that spent the most time on the phone's fast cores (89 and 93%), so a small difference could hide in that swing. At least 93% of the gaps between frames are two refreshes at 120 Hz, and none is one. The flying name and price and the fading words look as they did, checked on the digger's page in the day look only. All 21 3D tests pass.

## Smoother sack, checkout and product transitions (2026-12-29)

- Measured and optimised Sack open, Checkout open, and Product open & close in tests (`test/sack_checkout_perf_test.dart` and `test/product_perf_test.dart`), then folded the general primitives and lessons back into `gerak_flutter`, `gerak` skills, and `doc/guide.md`.
- **Sack and Checkout:** replaced builder-based scrims with `Scrim` (zero rebuilds, zero `OpacityLayer`, isolated `RepaintBoundary`, 8-bit alpha quantisation), used `AsPicture(node:)` for scaling icons and the flying checkout total (live-text sizes 28 → 1), isolated moving headers/step bar/pages with `Moved(repaintBoundary: true)` and the Checkout button with `RepaintBoundary` (covered Sack sheet repaints 35/35 → 0), switched stacked routes and `EdgeSwipe` to granular `MediaQuery.*Of` (hidden keyboard rebuilds 10/10 → 0), made `OrderStage`, `RollingCount` roll-out, and `SwapText(enter: false)` lazy, precached resized thumbnails when adding to sack, and ensured background engines sleep (`time: ambient` on idle loops; no scene-pacing work on every `onRoute` tick).
- **Product open and close:** eliminated remaining `OpacityLayer`s (`LookButton` via `AsPicture(node:)`, `ProductScreen` header name/subtitle via `AsPicture` inside `FlightSpot`), used directional `bleedInsets` on `ToyTile` (−59% bitmap area on 3 cards), isolated `ShopPage` panel, `StageView` masthead, `Hero` `ColourDots` shuttle inside `FittedBox`, and the `SliverPersistentHeader` (0 route, sheet shadow, Hero shuttle, and scrolled `Viewport` repaints), scoped deferred section staging with `ValueNotifier<bool>` staggered past F2–F3 snapshot frames (0 `ProductScreen` rebuilds), and quantised `SantaHatPainter`'s opacity listener (0 idle wobble repaints).
- **Shared library and test helpers:** `Scrim`, `Moved(repaintBoundary: true)` parent + child isolation with outside-bounds hit-testing, `AsPicture(node:)` scaling + `bleedInsets` + `checkScene` opacity tracking, `SliverGerakPresence(selfFade:)`, `EdgeSwipe` granular `MediaQuery`, and `RepaintTracker` / `fractionalOpacityLayerCount` in `package:gerak_flutter/testing.dart`.
