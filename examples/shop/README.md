# Toy Box: a Christmas toy shop that moves

An example for gerak_flutter: a front-end-only toy shop for portrait phones, with widgets, canvases
and a real 3D shelf (flutter_scene) all moved by one gerak engine. The five toys and the shelf are
made in Blender (`tool/blender/`). Prices and the catalogue are made up.

## Run it

```
flutter run --enable-flutter-gpu
```

The 3D shelf needs Impeller with Flutter GPU. Without it the shop still runs, with a note where the
shelf would be.

## What moves

- The sign's letters drop in and swing like ornaments; a Santa hat lands on the "T".
- The cards and the shelf turn together: a swipe on either one turns the other (`scrollValue`).
- A toy's name fades in with the rest of its card's text as the card comes in, and out as it leaves
  (`fadeBeside` in `lib/src/motion/page_turn.dart`).
- Each toy has its own move: the digger digs snow with a two-bone IK arm, the train runs its
  figure eight puffing smoke, the top spins and precesses, the rings fly round the post and stack
  back, the wind-up robot marches, jumps and reaches. Only the toy at the front plays: a tap on it
  also opens its page, where it goes on with its move, and a tap on one either side brings it to the
  front.
- A tap on the tree shakes it, chases its lights and drops snow from its branches; a tap on the snow
  beside the digger digs there.

## Night and day

The shop has two looks, a Christmas night (dark mode) and a snowy winter day (light mode). It opens
in the phone's own setting and follows it; the sun/moon button switches it too.

The change is never instant. The app takes one picture of the screen as it is
(`RepaintBoundary.toImageSync`), changes the whole look under it at once, and the picture melts off
the screen from the top, as snow melts off a window: a rippling wet edge comes down, drips run ahead
of it, and a few drops are left behind. The picture is a node of the one gerak engine, and the melt
is a gerak move (`lib/src/motion/melt.dart`) over its edge and each drip, checked like every other
motion:

```
dart run gerak_flutter:check lib/src/motion/melt.dart tool/melt.json --name melting --text
```

With reduced motion the old look only fades out.

## Screen transitions and scroll

A tap on the toy at the front, or on its card, opens its product page. The page is a route
(`lib/src/ui/product_route.dart`) that draws no transition of its own: its animation sets one gerak
value, `route`, from 0 to 1, and everything on the screen moves by it
(`lib/src/motion/product_motion.dart`):

- The toy hops from the shelf onto a turntable, the shelf sinks, the panel makes way and the sheet
  rises.
- The name and the price fly from the card to the page's header. `RouteFlight` carries
  each from one `FlightSpot` to the other, so a flight that is cut short turns round from where it
  is.
- The colour dots fly as a Flutter `Hero` whose flight is wrapped in `Moved`, so they spin on
  the way.

The page's sheet is a `CustomScrollView`:

- Its header is a pinned `SliverPersistentHeader`; it shrinks as the sheet scrolls.
- A colour fades the toy's paint; a size rolls the price's digits.
- Drag the toy to turn it. A tap on a feature turns it to show that part. Labels are pinned to the
  toy's hotspots (`project3d` through the 3D camera's lens), so they follow the turn and the scroll.
- Scrolling through "Inside" pulls the toy apart (`scrollValue`), and a 2D blueprint follows the
  same poses.
- "Take a turn" turns the toy on a looping `Timeline`; the shop's own bar plays, pauses and seeks
  it (`play`, `pause`, `seek`, `onTime`) and shows how far round it is.

Back plays it all in reverse: the page's back button, a back key, or Android's back gesture, which
drags the page with the finger (predictive back, `android:enableOnBackInvokedCallback` in the
manifest). Where the phone keeps no screen edge for a gesture of its own, as on iOS, a swipe from
the left edge drags the page instead. With reduced motion the page only fades.

The page's motion is checked like the rest:

```
dart run gerak_flutter:check lib/src/motion/product_parts.dart tool/product.json --name productChecked --text
dart run gerak_flutter:check lib/src/motion/product_parts.dart tool/product_calm.json --name productCalmChecked --text
```

## The gift sack

The cart is a gift sack: its button sits at the top right of the shop and of the product page.

- "Add to sack" wraps the toy as a present in the toy's colour (`assets/models/present.glb`,
  painted when it is added). The box drops round the toy on the turntable as the toy shrinks into
  it, the lid comes down tilted and squashes, the bow pops, and the present crouches and hops off.
  As it leaves the 3D shelf, a twin in a small 3D view of its own takes over at the same screen
  point (`project3d`) and flies on an arc into the sack, spinning, and the toy grows back on the
  turntable. The sack counts the toy only when the present lands, and bumps (a `kick` on an add
  lane). The moves are in `lib/src/motion/present_flight.dart`.
- "Add to sack" and the sack button are off while a present flies: one toy goes in at a time, and
  the sack's page does not open under it.
- The sack button stands at the top right on the shop front and on a toy's page, and stays there as
  the page opens and closes: the page has its own in the same place, and the shop front's is hidden
  while the page is there (`front sack` in `lib/src/motion/product_motion.dart`).
- The sack button opens the sack's page (`lib/src/ui/sack_route.dart`), which slides in from the
  right over the dimmed page below, as big as the checkout that opens over it. Like the product
  page, its route sets one gerak value: the sack flies from the button to the page's header on an
  arc and grows, and the lines come in one after another.
- The lines are a `GerakPresence`. A line's stepper rolls its price and the subtotal. The × (or −
  at one) throws the line out (`throwOut`), or a swipe to the left takes it out (`SwipeAside`). The
  lines below glide up into its place, and "Undo" puts the line back where it stood. When the last
  line goes, the page says "Your sack is empty" with a button to find a toy, and the sack's mouth
  flops.
- Back closes the sack first, then the product page: its back button, a back key, the back gesture
  or the edge swipe. So does a tap on the dimmed page below.
- With reduced motion no present flies, and the count, the page and the lines only fade.

The checks:

```
dart run gerak_flutter:check lib/src/motion/present_flight.dart tool/present_flight.json --name presentWith --text
dart run gerak_flutter:check lib/src/motion/sack_motion.dart tool/sack.json --name sackWith --text
dart run gerak_flutter:check lib/src/motion/sack_motion.dart tool/sack_calm.json --name sackCalmChecked --text
dart run gerak_flutter:check lib/src/motion/sack_motion.dart tool/sack_lines.json --name sackLinesChecked --text
```

## Checkout

The sack's Checkout opens the checkout over the sack (`lib/src/ui/checkout_route.dart`). The total
flies up from the sack's subtotal into the checkout's header.

- Three steps, Delivery, Payment and Review, are pages you can swipe. The step bar follows the
  swipe (`scrollValue` on the `PageController`): its pill slides and stretches with its ends round
  (`MorphBox`), and finished steps get ticks. Next checks the step, and a field with a problem
  shakes. A swipe stops at a step that is not right yet, and shows its problems too
  (`lib/src/ui/parts/step_physics.dart`).
- Delivery: name, address, town and postcode; Sleigh express or Reindeer post, with a highlight
  that springs to the pick (`place`); gift wrap opens a note, and what is below glides down
  (`relayout`).
- Payment: a card that shows the number, name and expiry as you type, and turns over in 3D for the
  CVV. The card number has a real Luhn check; 4242 4242 4242 4242 works.
- Review: the toys, delivery, wrap, card and totals, with Change links. Place order shows
  "Wrapping your toys…" for a moment.
- The order page then opens in the same sheet. Snow and stars burst from the button,
  "Merry Christmas!" drops in letter by letter and swings (`splitText`), the order number rolls in,
  and the sky's sleigh swoops down along a path (`pathOf`), the sack hops in, and they fly away.
  "Back to the shop", the back button or the back key empty the sack and close every page.
- Back goes back a step at a time, then to the sack. Closing, the total rides out with the sheet.
- On a narrow phone, town and postcode, and expiry and CVV, sit one under the other, so no problem
  line is cut short.
- With reduced motion the steps fade, nothing shakes or flies, and the order page's letters,
  number and sack only fade in.

The checks:

```
dart run gerak_flutter:check lib/src/motion/checkout_motion.dart tool/checkout.json --name checkoutWith --text
dart run gerak_flutter:check lib/src/motion/checkout_motion.dart tool/checkout_calm.json --name checkoutCalmChecked --text
dart run gerak_flutter:check lib/src/motion/order_motion.dart tool/order.json --name orderWith --text
dart run gerak_flutter:check lib/src/motion/order_motion.dart tool/order_calm.json --name orderCalmChecked --text
```

## Tests

```
flutter test -x gpu
flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu -j 2
flutter test -t preview --enable-impeller --enable-flutter-gpu
```

The tags are in `dart_test.yaml`. The first command runs everything without the 3D view, in about
a minute and a half, including the smoothness regression suites (`test/sack_checkout_perf_test.dart`
and `test/product_perf_test.dart`) that verify zero offscreen opacity layers, boundary repaint
isolation, scoped staging, and `checkScene(checkCost: true)` across Sack, Checkout, and Product
transitions. The second draws the 3D shelf (`gpu`): the shop, the taps, the melt, the product
page, the present's flight, the sack and the order page, by night and by day and with reduced motion. Two files at a time (`-j 2`), as more at once
can time out. Add `--dart-define=SHEETS=true` to write contact sheets to `build/sheets/`. The
third writes pictures of each model and each toy's move to `build/previews/` (`preview`).

Each motion file has its own `tool/<file>.json` for `gerak_flutter:check`.

## A whole trip, and a reel of it

`tripWalk` in `test/support/shop_tests.dart` is one shopping trip from start to finish: open the
train, look closer at the digger, add two to the sack, open the sack, add one more, check out, place
the order, watch the sleigh, go back to the shop and open the stacking rings. Three checks use it:

- **On three phones:** `checkScene` walks it on the small, standard and large phone, and with reduced
  motion, and finds nothing out of place. Its contact sheets are `trip-small.png`, `trip-phone.png`,
  `trip-large.png` and `trip-calm.png`.
- **As a reel:** `renderReel` plays the same steps (its `script`) frame by frame, twice, and checks
  both renders draw the same frames. Add `--dart-define=REEL=true` to keep it: 30 frames a second in
  `build/reel/trip/`, joined into `build/reel/trip.mp4` (ffmpeg must be on the path), with a contact
  sheet at `build/reel/trip.png`.
- **Over the 3D shelf:** `test/gpu/trip_3d_test.dart` walks it by night through Flutter GPU.

```
flutter test -x gpu test/widget_test.dart --plain-name "whole shopping trip" --dart-define=SHEETS=true
flutter test -x gpu test/widget_test.dart --plain-name "renders the same frames twice" --dart-define=REEL=true
flutter test -t gpu --enable-impeller --enable-flutter-gpu test/gpu/trip_3d_test.dart
```

## Measure on a phone

Build and install a profile build with `FRAMES=true`, then run the phone command from `examples/shop`.
The phone must be unlocked with Do Not Disturb on, and the command leaves it alone as soon as another
app comes in front.

```
flutter build apk --profile --target-platform android-arm64 --dart-define=FRAMES=true
adb install -r build/app/outputs/flutter-apk/app-profile.apk
dart run gerak_flutter:phone phone.json
```
