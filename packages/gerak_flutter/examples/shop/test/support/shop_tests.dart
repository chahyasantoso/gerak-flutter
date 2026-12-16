import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock;
import 'package:gerak_flutter/testing.dart';
import 'package:shop/app.dart';
import 'package:shop/src/models/shop_models.dart';

import 'toys.dart';

/// A walk round the shop front: it opens, the carousel is swiped back past its first card (it has
/// no ends), the shelf is dragged, the middle card plays its toy, a chip filters, another toy plays
/// and the filter is cleared. A card's key is its toy and its page, counted from the first.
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
  {"tap": {"key": "card train/1"}},
  {"wait": 1200},
  {"frame": "train plays"},
  {"tap": {"key": "chip classics"}},
  {"wait": 1100},
  {"frame": "classics"},
  {"drag": {"key": "toy carousel"}, "by": [-260, 0], "ms": 400},
  {"wait": 700},
  {"tap": {"key": "card rings/3"}},
  {"wait": 1200},
  {"frame": "rings plays"},
  {"tap": {"key": "chip all"}},
  {"wait": 1200},
  {"frame": "all again"}
]}''');

/// The product page: "Look closer" on the digger opens it, its name and price flying to the
/// header; a colour, a size and a feature are chosen, the sheet scrolls down to the inside and on
/// to the turn round, which plays, and back up; a drag turns the toy, it goes in the bag, and back
/// closes the page. Then it opens again, as it was at first, scrolls to the inside, and an edge
/// swipe that lets go half way stays; a second one closes it from there.
final productWalk = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "look closer digger"}},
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
  {"tap": {"key": "gerak scrubber button"}},
  {"wait": 1500},
  {"frame": "a turn round"},
  {"drag": {"key": "product sheet"}, "by": [0, 900], "ms": 500},
  {"wait": 900},
  {"drag": {"key": "toy window"}, "by": [-180, 0], "ms": 250},
  {"wait": 1200},
  {"frame": "turned by hand"},
  {"tap": {"key": "add to bag"}},
  {"wait": 500},
  {"frame": "in the bag"},
  {"tap": {"key": "product back"}},
  {"wait": 300},
  {"frame": "closing"},
  {"wait": 700},
  {"frame": "closed"},
  {"tap": {"key": "look closer digger"}},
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
/// or, without the 3D view, the note that says so.
const productOverlap = {
  'sheet',
  'back',
  'header name',
  'header price',
  'header subtitle',
  'roll in',
  'roll out',
};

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

/// A scene that draws every frame: a test's fake time never lets the GPU report a frame done.
Scene unpacedScene() => Scene()..maxGpuFramesInFlight = 0;

/// The shop's models, read from disk. Importing a model waits on real work, which a test's fake
/// time never finishes, so it runs outside it.
Future<ShopModels> diskModels(WidgetTester tester) async =>
    (await tester.runAsync(() => loadShopModels(bundle: DiskBundle())))!;

/// The shop with its 3D shelf on [models], ready at once.
ShopApp shopWithShelf(
  ShopModels models, {
  bool? night,
  bool reduced = false,
  FrameClock? clock,
}) => ShopApp(
  initialize: () async {},
  newScene: unpacedScene,
  models: () => SynchronousFuture(models),
  night: night,
  reduced: reduced,
  clock: clock,
);

/// One walk of [script] round the shop with its 3D shelf, on [phone], checked like the walks
/// without it. Call it from the `main` of a file of its own: a test process slows down with each
/// 3D test it runs (about ten times by the second), and each file gets a process of its own.
void testShelfWalk(
  String name, {
  required ({String name, Size size, double top, double bottom}) phone,
  required bool night,
  bool reduced = false,
  required SceneScript script,
  required String sheet,
  Set<String> allowOverlap = const {},
}) {
  final noGpu = setUpGpu();
  testWidgets('$name, ${phone.name}', (tester) async {
    if (noGpu() case final missing?) {
      return markTestSkipped('needs Flutter GPU: $missing');
    }
    insets(tester, phone.top, phone.bottom);
    final models = await diskModels(tester);
    final report = await checkScene(
      tester,
      () => shopWithShelf(models, night: night, reduced: reduced),
      script,
      size: phone.size,
      // The Santa hat is meant to sit on the sign's "T".
      allowOverlap: {'hat', ...allowOverlap},
      sheet: sheetPath(sheet),
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
    expect(
      find.textContaining('could not start'),
      findsNothing,
      reason: 'the 3D shelf and its motion load',
    );
  });
}
