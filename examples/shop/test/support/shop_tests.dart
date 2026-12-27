import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock, Moved;
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/domain/checkout.dart';
import 'package:shop/src/models/shop_models.dart';
import 'package:shop/src/motion/order_motion.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/ui/shop_page.dart';
import 'package:shop/src/ui/sprite_painter.dart';

import 'toys.dart';

/// A walk round the shop front: it opens, the carousel is swiped back past its first card (it has
/// no ends), the shelf is dragged, a chip filters, the carousel is swiped again and the filter is
/// cleared. A card's key is its toy and its page, counted from the first.
final browseWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"frame": "opened"},
  {"drag": {"key": "toy carousel"}, "by": [260, 0], "ms": 400},
  {"wait": 1000},
  {"frame": "back past the first"},
  {"drag": {"key": "shelf"}, "by": [-180, 0], "ms": 400},
  {"wait": 1000},
  {"frame": "shelf dragged"},
  {"drag": {"key": "toy carousel"}, "by": [-260, 0], "ms": 400},
  {"wait": 700},
  {"tap": {"key": "chip classics"}},
  {"wait": 1100},
  {"frame": "classics"},
  {"drag": {"key": "toy carousel"}, "by": [-260, 0], "ms": 400},
  {"wait": 700},
  {"tap": {"key": "chip all"}},
  {"wait": 1200},
  {"frame": "all again"}
]}''');

/// The product page: a tap on the digger's card opens it, its name and price flying to the
/// header; a colour, a size and a feature are chosen, the sheet scrolls down to the inside and on
/// to the turn round, which plays, and back up; a drag turns the toy, it goes in the sack, and back
/// closes the page. Then it opens again, as it was at first, scrolls to the inside, and an edge
/// swipe that lets go half way stays; a second one closes it from there.
final productWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "card digger/0"}},
  {"wait": 350},
  {"frame": "opening"},
  {"wait": 650},
  {"frame": "open"},
  {"tap": {"key": "colour 1"}},
  {"wait": 600},
  {"tap": {"key": "size 1"}},
  {"wait": 700},
  {"frame": "large tomato"},
  {"drag": {"key": "product sheet"}, "by": [0, -160], "ms": 300},
  {"wait": 500},
  {"tap": {"key": "feature 1"}},
  {"wait": 800},
  {"drag": {"key": "product sheet"}, "by": [0, -420], "ms": 500},
  {"wait": 900},
  {"frame": "inside"},
  {"drag": {"key": "product sheet"}, "by": [0, -320], "ms": 400},
  {"wait": 700},
  {"tap": {"key": "tour play"}},
  {"wait": 1500},
  {"frame": "a turn round"},
  {"drag": {"key": "product sheet"}, "by": [0, 900], "ms": 500},
  {"wait": 900},
  {"drag": {"key": "toy window"}, "by": [-180, 0], "ms": 250},
  {"wait": 1200},
  {"frame": "turned by hand"},
  {"tap": {"key": "add to sack"}},
  {"wait": 500},
  {"frame": "in the sack"},
  {"tap": {"key": "product back"}},
  {"wait": 300},
  {"frame": "closing"},
  {"wait": 700},
  {"frame": "closed"},
  {"tap": {"key": "card digger/0"}},
  {"wait": 1000},
  {"frame": "open again"},
  {"drag": {"key": "product sheet"}, "by": [0, -580], "ms": 500},
  {"wait": 900},
  {"frame": "inside again"},
  {"drag": {"key": "back edge"}, "by": [120, 0], "ms": 300},
  {"wait": 60},
  {"frame": "let go half way"},
  {"wait": 700},
  {"drag": {"key": "back edge"}, "by": [260, 0], "ms": 300},
  {"wait": 120},
  {"frame": "swiping back"},
  {"wait": 780},
  {"frame": "swiped back"}
]}''');

/// What the product page may rest over: its sheet, the header in it and its back button cover the
/// shop's own text, which has made way under them (faded out, which the overlap check does not see)
/// or, without the 3D view, the note that says so. The veil that dims the stage and the snow over
/// it cover the masthead in the same way. The sack button sits in the bar at the bottom, which
/// covers the sheet's text as it scrolls under it.
const productOverlap = {
  'dim',
  'snow',
  'sheet',
  'back',
  'header name',
  'header price',
  'header subtitle',
  'roll in',
  'roll out',
  'sack button',
  'sack count',
};

/// The sack: two diggers go in from the product page, a small one and a large one, each as a
/// present flying into the sack. The sack opens from the top bar, growing into its page's header;
/// one more small digger, then the small ones are taken out and thrown off the page as the large
/// one slides up; one fewer large one empties the sack, which hangs limp, and "Find a toy" closes
/// it. Then it opens over the product page, and a swipe from the edge closes it.
final sackWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "card digger/0"}},
  {"wait": 1000},
  {"tap": {"key": "add to sack"}},
  {"wait": 2000},
  {"tap": {"key": "size 1"}},
  {"wait": 600},
  {"tap": {"key": "add to sack"}},
  {"wait": 2000},
  {"frame": "two in the sack"},
  {"tap": {"key": "product back"}},
  {"wait": 1000},
  {"tap": {"key": "sack button"}},
  {"wait": 250},
  {"frame": "sack opening"},
  {"wait": 700},
  {"frame": "sack open"},
  {"tap": {"key": "more digger/0/0"}},
  {"wait": 700},
  {"frame": "one more"},
  {"tap": {"key": "remove digger/0/0"}},
  {"wait": 150},
  {"frame": "thrown out"},
  {"wait": 750},
  {"frame": "slid up"},
  {"tap": {"key": "fewer digger/0/1"}},
  {"wait": 900},
  {"frame": "empty"},
  {"tap": {"key": "find a toy"}},
  {"wait": 250},
  {"frame": "closing"},
  {"wait": 700},
  {"frame": "closed"},
  {"tap": {"key": "card digger/0"}},
  {"wait": 1000},
  {"tap": {"key": "product sack"}},
  {"wait": 900},
  {"frame": "sack over the page"},
  {"drag": {"key": "sack edge"}, "by": [260, 0], "ms": 300},
  {"wait": 100},
  {"frame": "swiping the sack"},
  {"wait": 800},
  {"frame": "back on the page"}
]}''');

/// What the sack's page may rest over: it covers the page below it, which dims under its scrim.
const sackOverlap = {
  ...productOverlap,
  'sack scrim',
  'sack sheet',
  'sack back',
  'sack header',
  'sack title',
  // On its way back to its button it crosses the note that stands in for the 3D shelf.
  'sack fill',
};

/// "Add to sack" on the 3D turntable: the present drops round the toy, closes, hops and flies
/// into the sack, and the toy grows back.
final presentWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "card digger/0"}},
  {"wait": 1000},
  {"tap": {"key": "colour 2"}},
  {"wait": 600},
  {"tap": {"key": "add to sack"}},
  {"wait": 200},
  {"frame": "the present drops"},
  {"wait": 450},
  {"frame": "the lid comes down"},
  {"wait": 250},
  {"frame": "the bow pops"},
  {"wait": 300},
  {"frame": "it crouches"},
  {"wait": 250},
  {"frame": "it flies"},
  {"wait": 250},
  {"frame": "flying on"},
  {"wait": 450},
  {"frame": "in the sack"},
  {"wait": 600},
  {"frame": "the toy is back"}
]}''');

/// The look changes from night to day and back: each time the old look melts off the screen.
final lookWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"frame": "night"},
  {"tap": {"key": "look button"}},
  {"wait": 250},
  {"frame": "night melting"},
  {"wait": 450},
  {"frame": "melting on"},
  {"wait": 1300},
  {"frame": "snowy day"},
  {"tap": {"key": "look button"}},
  {"wait": 700},
  {"frame": "day melting"},
  {"wait": 1300},
  {"frame": "night again"}
]}''');

/// The checkout with an empty form: it slides in over the sack's page as the subtotal lifts into
/// its header; Next shakes the fields that are missing and says what is missing; gift wrap brings
/// its note in and the choices below glide down; the reindeer are chosen and the highlight springs
/// to them; back closes it.
final checkoutWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "card digger/0"}},
  {"wait": 1000},
  {"tap": {"key": "add to sack"}},
  {"wait": 2000},
  {"tap": {"key": "product sack"}},
  {"wait": 900},
  {"tap": {"key": "checkout"}},
  {"wait": 200},
  {"frame": "checkout opening"},
  {"wait": 700},
  {"frame": "checkout open"},
  {"tap": {"key": "next"}},
  {"wait": 120},
  {"frame": "fields shake"},
  {"wait": 700},
  {"frame": "what is missing"},
  {"tap": {"key": "gift wrap"}},
  {"wait": 150},
  {"frame": "the note comes in"},
  {"wait": 600},
  {"frame": "gift wrapped"},
  {"drag": {"semantics": "Where it goes"}, "by": [0, -400], "ms": 300},
  {"wait": 900},
  {"tap": {"key": "delivery reindeer"}},
  {"wait": 120},
  {"frame": "the highlight springs"},
  {"wait": 700},
  {"frame": "reindeer post"},
  {"tap": {"key": "checkout back"}},
  {"wait": 200},
  {"frame": "closing"},
  {"wait": 800},
  {"frame": "back on the sack"}
]}''');

/// A form filled in as far as the card's CVV, for [checkoutPayWalk].
const filledForm = CheckoutForm(
  values: {
    Field.name: 'Ada Snow',
    Field.address: '1 Snowdrift Lane',
    Field.town: 'Frostbury',
    Field.postcode: 'FB1 2XM',
    Field.cardNumber: '4242 4242 4242 4242',
    Field.cardName: 'ADA SNOW',
    Field.expiry: '12/40',
  },
  giftWrap: true,
);

/// The checkout with the form filled in but for the CVV: Next slides to the payment, where the
/// step bar's highlight stretches along; Next shakes the CVV; the CVV field turns the card over,
/// and Next turns it back; the step bar goes to the review, and the order is placed.
final checkoutPayWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "card digger/0"}},
  {"wait": 1000},
  {"tap": {"key": "add to sack"}},
  {"wait": 2000},
  {"tap": {"key": "product sack"}},
  {"wait": 900},
  {"tap": {"key": "checkout"}},
  {"wait": 900},
  {"frame": "filled in"},
  {"tap": {"key": "next"}},
  {"wait": 190},
  {"frame": "to the payment"},
  {"wait": 700},
  {"frame": "payment"},
  {"tap": {"key": "next"}},
  {"wait": 700},
  {"frame": "the CVV is missing"},
  {"tap": {"key": "field cvv"}},
  {"wait": 250},
  {"frame": "the card turns"},
  {"wait": 700},
  {"frame": "its back"},
  {"tap": {"key": "step delivery"}},
  {"wait": 900},
  {"frame": "back to the delivery"},
  {"tap": {"key": "step payment"}},
  {"wait": 900},
  {"frame": "the card turned back"}
]}''');

/// During a reduced-motion or error fade-out, the loading cover and lit bulbs sit partially
/// transparent over text underneath; opaque full-viewport frames and the sack need no exemption.
final loadingOverlap = {
  'loading',
  for (var i = 0; i < shopModelCount; i++) 'loading bulb $i',
};

/// The shop opening on its loading page, its models coming in 160 ms apart: a bulb lights for
/// each; once all have, the bulbs twinkle and the sack hops, and the page dips and lifts away as
/// the shop opens under it.
final loadingWalk = SceneScript.parse('''{"steps": [
  {"frame": "the launch"},
  {"wait": 420},
  {"frame": "two lit"},
  {"wait": 500},
  {"frame": "five lit"},
  {"wait": 380},
  {"frame": "all lit"},
  {"wait": 300},
  {"frame": "the sack hops"},
  {"wait": 400},
  {"frame": "the page dips"},
  {"wait": 250},
  {"frame": "it lifts"},
  {"wait": 200},
  {"frame": "the shop opens"},
  {"wait": 1800},
  {"frame": "opened"}
]}''');

/// [loadingWalk] with reduced motion: the bulbs only come on, and the page fades.
final loadingCalmWalk = SceneScript.parse('''{"steps": [
  {"frame": "the launch"},
  {"wait": 920},
  {"frame": "five lit"},
  {"wait": 380},
  {"frame": "fading"},
  {"wait": 1200},
  {"frame": "opened"}
]}''');

/// The loading page when the 3D view cannot start, after the first models are in: it fades, and
/// the shop says why.
final loadingFailedWalk = SceneScript.parse('''{"steps": [
  {"frame": "the launch"},
  {"wait": 400},
  {"frame": "two lit"},
  {"wait": 200},
  {"frame": "fading"},
  {"wait": 2600},
  {"frame": "the shop says why"}
]}''');

/// A form with the address filled in and no card, for [qrisWalk].
const qrisForm = CheckoutForm(
  values: {
    Field.name: 'Ada Snow',
    Field.address: '1 Snowdrift Lane',
    Field.town: 'Frostbury',
    Field.postcode: 'FB1 2XM',
  },
);

/// Paying with QRIS: on the payment step QRIS is chosen and the highlight springs to it as the
/// card's form gives way to its note; Next goes to the review with no card asked for. The order's
/// ticket rises with its code printing in; Cancel drops it away, and back on the review it is
/// placed again; the pretend bank pays it, the tick pops in, and the order page comes.
final qrisWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "card digger/0"}},
  {"wait": 1000},
  {"tap": {"key": "add to sack"}},
  {"wait": 2000},
  {"tap": {"key": "product sack"}},
  {"wait": 900},
  {"tap": {"key": "checkout"}},
  {"wait": 900},
  {"tap": {"key": "next"}},
  {"wait": 900},
  {"frame": "payment by card"},
  {"tap": {"key": "pay qris"}},
  {"wait": 140},
  {"frame": "to QRIS"},
  {"wait": 700},
  {"frame": "QRIS chosen"},
  {"tap": {"key": "next"}},
  {"wait": 900},
  {"frame": "the review"},
  {"tap": {"key": "place order"}},
  {"wait": 260},
  {"frame": "the ticket rises"},
  {"wait": 600},
  {"frame": "the code prints in"},
  {"wait": 900},
  {"frame": "waiting to be paid"},
  {"tap": {"key": "qris cancel"}},
  {"wait": 250},
  {"frame": "cancelled"},
  {"wait": 800},
  {"frame": "back on the review"},
  {"tap": {"key": "place order"}},
  {"wait": 1800},
  {"frame": "the code again"},
  {"wait": 1900},
  {"frame": "paid"},
  {"wait": 1400},
  {"frame": "the order"}
]}''');

/// A form filled in all the way, for [orderWalk].
const orderForm = CheckoutForm(
  values: {
    Field.name: 'Ada Snow',
    Field.address: '1 Snowdrift Lane',
    Field.town: 'Frostbury',
    Field.postcode: 'FB1 2XM',
    Field.cardNumber: '4242 4242 4242 4242',
    Field.cardName: 'ADA SNOW',
    Field.expiry: '12/40',
    Field.cvv: '123',
  },
  giftWrap: true,
);

/// The checkout filled in all the way: Next twice to the review, Place order shows it wrapping the
/// toys; then the order page: sparks fly up, "Merry Christmas!" drops in letter by letter and
/// swings, the number rolls in, the sleigh swoops down, the sack hops in and they fly away;
/// "Back to the shop" closes every page with the sack empty.
final orderWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "card digger/0"}},
  {"wait": 1000},
  {"tap": {"key": "add to sack"}},
  {"wait": 2000},
  {"tap": {"key": "product sack"}},
  {"wait": 900},
  {"tap": {"key": "checkout"}},
  {"wait": 900},
  {"tap": {"key": "next"}},
  {"wait": 900},
  {"tap": {"key": "next"}},
  {"wait": 900},
  {"frame": "the review"},
  {"tap": {"key": "place order"}},
  {"wait": 400},
  {"frame": "wrapping the toys"},
  {"wait": 1100},
  {"frame": "sparks fly"},
  {"wait": 500},
  {"frame": "merry christmas"},
  {"wait": 900},
  {"frame": "the number rolls in"},
  {"wait": 700},
  {"frame": "the sleigh swoops down"},
  {"wait": 500},
  {"frame": "the sack hops in"},
  {"wait": 700},
  {"frame": "away they fly"},
  {"wait": 1500},
  {"frame": "order placed"},
  {"tap": {"key": "back to the shop"}},
  {"wait": 200},
  {"frame": "closing"},
  {"wait": 1200},
  {"frame": "back at the shop"}
]}''');

/// What the order page may rest over: it covers the checkout's steps, its letters and number sit
/// in their lines, and its sack and sleigh are drawn on a canvas over it.
final orderOverlap = {
  ...checkoutOverlap,
  'order panel',
  'order label',
  'order note',
  'order home',
  for (var i = 0; i < orderTitleLetters; i++) 'order letter $i',
  for (var i = 0; i < orderNumberLength; i++) 'order digit $i',
};

/// What the checkout may rest over: its sheet covers the sack's page, which dims under its scrim,
/// so each of its parts rests over the sack's text below; the step bar's names are drawn under and
/// over its highlight, the delivery's highlight rests on its choice, and the card's faces lie on
/// each other. The way to pay's highlight rests on its choice; the QRIS ticket and its veil stand
/// over the review, and the code's shutter, tick and waiting words over the ticket.
const checkoutOverlap = {
  ...sackOverlap,
  'checkout scrim',
  'checkout sheet',
  'checkout back',
  'checkout title',
  'checkout total *',
  // The footer's label rests where the sack's Checkout button is, under the checkout's sheet.
  'checkout label *',
  'checkout steps',
  'checkout pages',
  'step pill',
  'step pill 0',
  'step pill 1',
  'step pill 2',
  'step on 0',
  'step on 1',
  'step on 2',
  'card',
  'card front',
  'card back',
  'delivery',
  'delivery 0',
  'delivery 1',
  'delivery pick',
  'gift note',
  'pay',
  'pay 0',
  'pay 1',
  'pay pick',
  'pay body',
  'qris veil',
  'qris ticket',
  'qris shutter',
  'qris paid',
  'qris waiting',
  'field 0',
  'field 1',
  'field 2',
  'field 3',
  'field 4',
  'field 5',
  'field 6',
  'field 7',
  'field 8',
};

/// A whole shopping trip, as one person would make it: the shop opens, the carousel is swiped on
/// and the train is opened and closed; the digger is opened, a colour and a size are picked and it
/// goes in the sack, then a small one too; back to the shop, where the sack opens from the top bar and
/// one more is added; Checkout, Next twice over a form filled in, Place order, and the order page
/// plays out; "Back to the shop" closes every page with the sack empty, and the rings are opened.
final tripWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"frame": "the shop"},
  {"drag": {"key": "toy carousel"}, "by": [-260, 0], "ms": 400},
  {"wait": 700},
  {"tap": {"key": "card train/1"}},
  {"wait": 1600},
  {"frame": "the train plays"},
  {"tap": {"key": "product back"}},
  {"wait": 1000},
  {"drag": {"key": "toy carousel"}, "by": [260, 0], "ms": 400},
  {"wait": 900},
  {"tap": {"key": "card digger/0"}},
  {"wait": 1000},
  {"frame": "a closer look"},
  {"tap": {"key": "colour 1"}},
  {"wait": 600},
  {"tap": {"key": "size 1"}},
  {"wait": 700},
  {"tap": {"key": "add to sack"}},
  {"wait": 2000},
  {"frame": "into the sack"},
  {"tap": {"key": "size 0"}},
  {"wait": 600},
  {"tap": {"key": "add to sack"}},
  {"wait": 2000},
  {"tap": {"key": "product back"}},
  {"wait": 1000},
  {"frame": "back at the shelf"},
  {"tap": {"key": "sack button"}},
  {"wait": 1000},
  {"frame": "the sack"},
  {"tap": {"key": "more digger/1/0"}},
  {"wait": 800},
  {"tap": {"key": "checkout"}},
  {"wait": 900},
  {"frame": "checkout"},
  {"tap": {"key": "next"}},
  {"wait": 900},
  {"tap": {"key": "next"}},
  {"wait": 900},
  {"frame": "the review"},
  {"tap": {"key": "place order"}},
  {"wait": 1500},
  {"frame": "order placed"},
  {"wait": 1400},
  {"frame": "the sleigh comes"},
  {"wait": 2600},
  {"frame": "away they fly"},
  {"tap": {"key": "back to the shop"}},
  {"wait": 1400},
  {"frame": "home again"},
  {"tap": {"key": "chip classics"}},
  {"wait": 1100},
  {"drag": {"key": "toy carousel"}, "by": [-260, 0], "ms": 400},
  {"wait": 700},
  {"tap": {"key": "card rings/1"}},
  {"wait": 1600},
  {"frame": "the rings play"}
]}''');

/// What a whole trip may rest over: everything each of its pages may, and the top label on the
/// rings. The trip ends on their page, where that label comes to rest where the masthead was: it
/// has faded out by then, which the overlap check does not see.
final tripOverlap = {'hat', 'label 0', ...productOverlap, ...orderOverlap};

/// Contact sheets are written only when asked for, with `--dart-define=SHEETS=true`: on the 3D
/// view each picture waits on the GPU, which is most of a walk's time.
const sheetsAsked = bool.fromEnvironment('SHEETS');

/// [name]'s sheet path in build/sheets, or null when no sheets were asked for.
String? sheetPath(String name) => sheetsAsked ? 'build/sheets/$name.png' : null;

/// Phones to check on, in logical px, with the status bar's and the home bar's room.
const phones = [
  (name: 'small', size: Size(360, 800), top: 24.0, bottom: 16.0),
  (name: 'phone', size: Size(390, 844), top: 47.0, bottom: 34.0),
  (name: 'large', size: Size(430, 932), top: 59.0, bottom: 34.0),
];

/// Lets [ms] pass a frame at a time, at 60 frames a second.
Future<void> frames(WidgetTester tester, double ms) async {
  for (var t = 0.0; t < ms; t += 1000 / 60) {
    await tester.pump(const Duration(microseconds: 16667));
  }
}

/// A clock on the test's fake time, so the motion moves as the test pumps frames. The app's own
/// clock reads a real stopwatch.
FrameClock testClock(WidgetTester tester) => FrameClock(
  now: () => tester.binding.clock.now().microsecondsSinceEpoch / 1000,
);

/// Gives the test's view a phone's status bar and home bar.
void insets(WidgetTester tester, double top, double bottom) {
  final padding = FakeViewPadding(top: top, bottom: bottom);
  tester.view
    ..padding = padding
    ..viewPadding = padding;
  addTearDown(tester.view.reset);
}

/// Readies Flutter GPU once for a file of 3D tests, in its `setUpAll`. The function it returns
/// gives the reason there is no GPU, or null, so each test can skip: run them with
/// `flutter test -t gpu --enable-impeller --enable-flutter-gpu`.
Object? Function() setUpGpu() {
  Object? missing;
  setUpAll(() async {
    try {
      await Scene.initializeStaticResources();
    } catch (error) {
      missing = error;
    }
  });
  return () => missing;
}

/// Whether the scenes the shop's tests make draw: [testShelfWalk] turns it off between the frames
/// its script names, as drawing the 3D view is most of a walk's time.
var drawScenes = true;

/// A scene that draws every frame while [drawScenes] lets it: a test's fake time never lets the GPU
/// report a frame done.
final class TestScene extends Scene {
  TestScene() {
    maxGpuFramesInFlight = 0;
  }

  // Every draw to a canvas comes through here, as `renderViews` and `renderViewGroups` are
  // extensions on top of it.
  @override
  void presentViewGroups(
    List<RenderViewGroup> groups,
    ViewPresenter presenter, {
    Rect2D? region,
    double? pixelRatio,
  }) {
    if (!drawScenes) return;
    super.presentViewGroups(
      groups,
      presenter,
      region: region,
      pixelRatio: pixelRatio,
    );
  }
}

/// A scene for the shop in a test: see [TestScene].
Scene unpacedScene() => TestScene();

/// What the 3D shelf waits for as it loads: its models, and the texture of its small pictures.
typedef ShelfParts = ({ShopModels models, TextureSource sprites});

/// The shelf's parts, its models read from disk. Making them waits on real work, which a test's
/// fake time never finishes, so it runs outside it.
Future<ShelfParts> diskShelf(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final models = await loadShopModels(bundle: DiskBundle());
      final sheet = drawSpriteSheet();
      try {
        return (
          models: models,
          sprites: await Texture2D.fromImage(sheet.image),
        );
      } finally {
        sheet.dispose();
      }
    }))!;

/// Whether the 3D shelf has loaded and shows. Without it the shop still runs, so a 3D test that
/// doesn't ask could pass with no shelf at all.
bool shelfShows(WidgetTester tester) {
  final stage = tester
      .element(find.byType(ShopPage, skipOffstage: false))
      .read<ShopStage>();
  return stage.loaded && stage.loadError == null;
}

/// The shop with its 3D shelf on [shelf], ready at once. With [eachModel] the loading page shows,
/// and the models come in one by one that far apart, as from the app's assets.
ShopApp shopWithShelf(
  ShelfParts shelf, {
  bool? night,
  bool reduced = false,
  FrameClock? clock,
  CheckoutForm? form,
  Duration? eachModel,
}) => ShopApp(
  initialize: () async {},
  newScene: unpacedScene,
  models: eachModel == null
      ? (_) => SynchronousFuture(shelf.models)
      : (loadedOne) async {
          for (var i = 0; i < shopModelCount; i++) {
            await Future<void>.delayed(eachModel);
            loadedOne();
          }
          return shelf.models;
        },
  sprites: (_) => SynchronousFuture(shelf.sprites),
  loading: eachModel != null,
  night: night,
  reduced: reduced,
  clock: clock,
  form: form,
);

/// One walk of [script] round the shop with its 3D shelf, on [phone], checked like the walks
/// without it. The 3D view draws only at the frames the script names, where it pumps one more
/// frame: the checks read the widgets and gerak's poses, not the pixels. Call it from the `main` of
/// a file of its own: a test process slows down with each 3D test it runs (about ten times by the
/// second), and each file gets a process of its own.
void testShelfWalk(
  String name, {
  required ({String name, Size size, double top, double bottom}) phone,
  required bool night,
  bool reduced = false,
  required SceneScript script,
  required String sheet,
  Set<String> allowOverlap = const {},
  CheckoutForm? form,
  Duration? eachModel,
}) {
  final noGpu = setUpGpu();
  testWidgets('$name, ${phone.name}', (tester) async {
    if (noGpu() case final missing?) {
      return markTestSkipped('needs Flutter GPU: $missing');
    }
    final shelf = await diskShelf(tester);
    var shows = false;
    drawScenes = false;
    addTearDown(() => drawScenes = true);
    final report = await checkScene(
      tester,
      () => shopWithShelf(
        shelf,
        night: night,
        reduced: reduced,
        form: form,
        eachModel: eachModel,
      ),
      script,
      size: phone.size,
      padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
      // The Santa hat is meant to sit on the sign's "T".
      allowOverlap: {'hat', ...allowOverlap},
      // The hat wobbles for as long as the shop shows.
      idle: const {'hat'},
      sheet: sheetPath(sheet),
      atFrame: (_) async {
        drawScenes = true;
        await tester.pump();
        drawScenes = false;
        shows = shelfShows(tester);
      },
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
    expect(shows, isTrue, reason: 'the 3D shelf and its motion load');
  });
}

/// The reel is written to build/reel, as an MP4 too, only when asked for, with
/// `--dart-define=REEL=true`; otherwise it renders to a folder that is thrown away, and is only
/// checked to draw the same frames twice.
const reelAsked = bool.fromEnvironment('REEL');

/// Renders [tripWalk] as a reel at [fps] on [phone], twice, and expects both renders to draw the
/// same frames. With `REEL=true` it writes its frames to build/reel/[name], an MP4 and a contact
/// sheet beside them.
Future<void> expectTripReel(
  WidgetTester tester,
  Widget Function() app, {
  required String name,
  required ({String name, Size size, double top, double bottom}) phone,
  double fps = 10,
}) async {
  final temp = reelAsked ? null : Directory.systemTemp.createTempSync('reel');
  final out = temp?.path ?? 'build/reel/$name';
  try {
    final report = await renderReel(
      tester,
      app,
      script: tripWalk,
      fps: fps,
      out: out,
      verify: true,
      size: phone.size,
      padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
      mp4: reelAsked ? 'build/reel/$name.mp4' : null,
      sheet: reelAsked ? 'build/reel/$name.png' : null,
      sheetFrames: 16,
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.same, isTrue, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
  } finally {
    temp?.deleteSync(recursive: true);
  }
}

/// The price a [RollingPrice] under [price] shows this frame: in each place the character that can
/// be seen, the old one while it is still there, the new one once it has risen in.
String shownPrice(WidgetTester tester, Finder price) {
  final shown = StringBuffer();
  for (final moved in tester.widgetList<Moved>(
    find.descendant(of: price, matching: find.byType(Moved)),
  )) {
    final pose = moved.node.pose;
    if ((pose['opacity'] ?? 1) <= 0.01 || (pose['y'] ?? 0).abs() > 2) continue;
    final text = tester.widget<Text>(
      find.descendant(of: find.byWidget(moved), matching: find.byType(Text)),
    );
    shown.write(text.data);
  }
  return '$shown';
}
