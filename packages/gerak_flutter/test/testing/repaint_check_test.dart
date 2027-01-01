// What is painted less often can show something old: `checkRepaints` holds the page against the same
// page with everything on it built and painted anew.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

/// A bar that is painted by [bar]; a tap fills it and moves it to the right.
class _Page extends StatefulWidget {
  final Widget Function(GerakNode node) bar;
  final Pose goTo;
  const _Page(this.bar, this.goTo);

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> with GerakOwner<_Page> {
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: WidgetWriter(),
  );
  late final bar = own(engine, const {'fill': 0, 'x': 0}, name: 'bar');

  @override
  void dispose() {
    super.dispose();
    engine.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: GestureDetector(
      key: const ValueKey('go'),
      behavior: HitTestBehavior.opaque,
      onTap: () => bar.easeTo(widget.goTo, ms: 300),
      child: Center(
        child: Moved(
          node: bar.gerakNode,
          repaintBoundary: true,
          child: SizedBox(
            width: 200,
            height: 20,
            child: widget.bar(bar.gerakNode),
          ),
        ),
      ),
    ),
  );
}

void _fill(Canvas canvas, Size size, double share) => canvas.drawRect(
  Offset.zero & Size(size.width * share, size.height),
  Paint()..color = const Color(0xFF804000),
);

/// Reads the node but never says when to paint again.
final class _Forgetful extends CustomPainter {
  final GerakNode node;
  const _Forgetful(this.node);

  @override
  void paint(Canvas canvas, Size size) =>
      _fill(canvas, size, node.read('fill'));

  @override
  bool shouldRepaint(_Forgetful old) => false;
}

final _script = SceneScript.parse('''
{"steps": [{"wait": 100}, {"tap": {"key": "go"}}, {"wait": 500}]}
''');

void main() {
  Future<SceneReport> check(
    WidgetTester tester,
    Widget Function(GerakNode node) bar, {
    bool checkRepaints = true,
    Pose goTo = const {'fill': 1, 'x': 50},
  }) => checkScene(
    tester,
    () => _Page(bar, goTo),
    _script,
    checkRepaints: checkRepaints,
  );

  Widget forgetful(GerakNode node) => CustomPaint(painter: _Forgetful(node));

  testWidgets('a painter that is never told is found', (tester) async {
    final report = await check(tester, forgetful);
    final finding = report.structuredFindings.single as OldPictureFinding;
    expect(finding.label, 'bar');
    // The bar is 200 x 20 px and 350 px from the left by then. Its edge doesn't count, as what lies
    // within a pixel of the same colour may be a picture drawn between two pixels.
    expect(finding.where, const Rect.fromLTRB(351, 291, 549, 309));
    expect(finding.at, closeTo(617, 1));
    expect(finding.message, startsWith('old picture: bar shows'));
    expect(finding.toJson()['where'], [351, 291, 198, 18]);
  });

  testWidgets('it is only looked for when asked', (tester) async {
    final report = await check(tester, forgetful, checkRepaints: false);
    expect(report.clean, isTrue, reason: '$report');
  });

  testWidgets('a Painted that reads what it is not told of is found', (
    tester,
  ) async {
    final report = await check(
      tester,
      (node) => Painted(
        node: node,
        paint: (canvas, size, numbers) =>
            _fill(canvas, size, node.read('x') / 50),
      ),
      goTo: const {'x': 50},
    );
    expect(report.structuredFindings.single, isA<OldPictureFinding>());
  });

  testWidgets('a Painted that reads its numbers is fine', (tester) async {
    final report = await check(
      tester,
      (node) => Painted(
        node: node,
        paint: (canvas, size, numbers) =>
            _fill(canvas, size, numbers['fill'] ?? 0),
      ),
    );
    expect(report.clean, isTrue, reason: '$report');
  });

  testWidgets('a picture drawn between two pixels is fine', (tester) async {
    final report = await check(
      tester,
      (node) => const FittedBox(
        child: AsPicture(
          child: Text('Picture', style: TextStyle(fontFamily: 'Roboto')),
        ),
      ),
      goTo: const {'x': 10.4, 'y': 7.3},
    );
    expect(report.clean, isTrue, reason: '$report');
  });

  testWidgets('it looks once more when all has come to rest', (tester) async {
    final report = await checkScene(
      tester,
      () => _Page(forgetful, const {'fill': 1}),
      SceneScript.parse('{"steps": [{"tap": {"key": "go"}}]}'),
      checkRepaints: true,
    );
    final finding = report.structuredFindings.single as OldPictureFinding;
    expect(finding.at, greaterThan(300));
  });

  testWidgets('a picture of a thing, which comes a frame later, is fine', (
    tester,
  ) async {
    final image = SnapshotImage();
    addTearDown(image.dispose);
    final report = await check(
      tester,
      (node) => Stack(
        children: [
          Snapshot(
            image: image,
            child: RepaintBoundary(
              child: Painted(
                node: node,
                size: const Size(200, 20),
                paint: (canvas, size, numbers) =>
                    _fill(canvas, size, numbers['fill'] ?? 0),
              ),
            ),
          ),
          Positioned.fill(
            child: ListenableBuilder(
              listenable: image,
              builder: (context, _) => RawImage(image: image.image),
            ),
          ),
        ],
      ),
    );
    expect(report.clean, isTrue, reason: '$report');
  });
}
