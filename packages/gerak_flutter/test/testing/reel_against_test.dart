// Tests for renderReel(against:): what differs from the approved pictures, and the sheet that shows it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';

/// A dot of one pixel on white.
Widget _dot(Color color) => Directionality(
  textDirection: TextDirection.ltr,
  child: ColoredBox(
    color: const Color(0xFFFFFFFF),
    child: Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 10, top: 12),
        child: ColoredBox(
          color: color,
          child: const SizedBox.square(dimension: 1),
        ),
      ),
    ),
  ),
);

void main() {
  const black = Color(0xFF000000);
  const nearlyBlack = Color(0xFF010000);
  late Directory temp;
  late Directory approved;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('gerak_reel_against_');
    approved = Directory('${temp.path}/approved');
  });
  tearDown(() => temp.deleteSync(recursive: true));

  /// A reel of [frames] frames, 50 ms from each other.
  Future<ReelReport> reel(
    WidgetTester tester, {
    Color color = black,
    int frames = 2,
    Size size = const Size(40, 40),
  }) => renderReel(
    tester,
    () => _dot(color),
    ms: (frames - 1) * 50,
    fps: 20,
    out: '${temp.path}/out',
    against: approved.path,
    size: size,
    loadFonts: false,
  );

  Future<ReelReport> approve(WidgetTester tester, {int frames = 2}) async {
    final was = autoUpdateGoldenFiles;
    autoUpdateGoldenFiles = true;
    try {
      return await reel(tester, frames: frames);
    } finally {
      autoUpdateGoldenFiles = was;
    }
  }

  List<String> files(Directory folder) =>
      [for (final file in folder.listSync()) file.uri.pathSegments.last]
        ..sort();

  testWidgets('approves the frames, in place of the old ones only', (
    tester,
  ) async {
    approved.createSync();
    File('${approved.path}/notes.txt').writeAsStringSync('keep');
    File('${approved.path}/frame-00099.png').writeAsBytesSync([1, 2, 3]);
    final report = await approve(tester);
    expect(report.clean, isTrue);
    expect(report.pictureDifferences, isEmpty);
    expect(files(approved), [
      'frame-00000.png',
      'frame-00001.png',
      'notes.txt',
    ]);
  });

  testWidgets('finds nothing where nothing changed', (tester) async {
    await approve(tester);
    final report = await reel(tester);
    expect(report.clean, isTrue);
    expect(report.pictureDifferences, isEmpty);
    expect(report.diffSheet, isNull);
    expect(files(Directory(report.out)), [
      'frame-00000.png',
      'frame-00001.png',
    ]);
  });

  testWidgets('finds one pixel in the faintest other colour, and marks it', (
    tester,
  ) async {
    await approve(tester, frames: 1);
    final report = await reel(tester, color: nearlyBlack, frames: 1);
    expect(report.clean, isFalse);
    final changed = report.pictureDifferences.single as ChangedPicture;
    expect((changed.frame, changed.ms, changed.pixels), (0, 0, 1));
    expect(changed.bounds, const Rect.fromLTWH(10, 12, 1, 1));
    expect('$changed', contains('1 pixel differs in (10, 12)..(11, 13)'));
    expect('$report', contains('$changed'));
    expect(report.toJson()['pictureDifferences'], [changed.toJson()]);

    // The third picture on the sheet: 40 wide, shown 8 times as large, after two others.
    final pixels = await tester.runAsync(() async {
      final bytes = File(report.diffSheet!).readAsBytesSync();
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      final data = await image.toByteData();
      return (data!, image.width);
    });
    Color at(double x, double y) {
      const pad = 12, cell = 320;
      final left = pad + 2 * (cell + pad);
      final (data, width) = pixels!;
      final i = ((pad + y * 8).round() * width + (left + x * 8).round()) * 4;
      return Color.fromARGB(
        data.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    }

    final marked = at(10.5, 12.5), beside = at(30, 30);
    expect(marked.r, greaterThan(.9));
    expect(marked.g, lessThan(.3));
    expect(beside, const Color(0xFFFFFFFF));
  });

  testWidgets('a clean run leaves no sheet of the run before', (tester) async {
    await approve(tester);
    final sheet = (await reel(tester, color: nearlyBlack)).diffSheet!;
    expect(File(sheet).existsSync(), isTrue);
    await reel(tester);
    expect(File(sheet).existsSync(), isFalse);
  });

  testWidgets('tells a frame of another size, a new one and a missing one', (
    tester,
  ) async {
    await approve(tester);
    final resized = await reel(tester, size: const Size(50, 40), frames: 1);
    expect(resized.clean, isFalse);
    expect(resized.pictureDifferences.map((it) => '$it'), [
      'frame-00000 (0 ms): was 40x40, is 50x40',
      'frame-00001 (50 ms): is approved, and no longer drawn',
    ]);
    expect(resized.diffSheet, isNull);

    final longer = await reel(tester, frames: 3);
    expect(longer.clean, isFalse);
    expect(
      '${longer.pictureDifferences.single}',
      'frame-00002 (100 ms): has no approved picture',
    );
    expect(longer.pictureDifferences.single, isA<NewPicture>());
  });

  testWidgets('has all that changed in the list, and the first 20 in words', (
    tester,
  ) async {
    await approve(tester, frames: 25);
    final report = await reel(tester, color: nearlyBlack, frames: 25);
    expect(report.pictureDifferences, hasLength(25));
    expect('$report', contains('and 5 more frames'));
    expect('$report', isNot(contains('frame-00020')));
  });

  testWidgets('does not take its own folder for the approved one', (
    tester,
  ) async {
    await approve(tester);
    await expectLater(
      renderReel(
        tester,
        () => _dot(black),
        ms: 0,
        out: approved.path,
        against: '${approved.path}/../approved',
        loadFonts: false,
      ),
      throwsArgumentError,
    );
    expect(files(approved), hasLength(2));
  });
}
