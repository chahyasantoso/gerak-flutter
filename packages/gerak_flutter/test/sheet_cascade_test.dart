import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart' show SheetCascade;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

/// A page with a button that opens a bottom sheet of [rows] rows, whose motion is built once in
/// the page's state and bound to each opening's route.
class _SheetApp extends StatefulWidget {
  const _SheetApp();

  @override
  State<_SheetApp> createState() => _SheetAppState();
}

const _order = [0, 1, 2, 3];

class _SheetAppState extends State<_SheetApp> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  late final share = engine.value(0);
  late final rows = SheetCascade<GerakNode>(
    engine,
    (name) => GerakNode(name: name),
    'row',
  )..follow(share, _order);

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            key: const ValueKey('open'),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) => _Sheet(state: this),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
}

class _Sheet extends StatefulWidget {
  final _SheetAppState state;
  const _Sheet({required this.state});

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  RouteValue? _route;
  void Function()? _stopWaiting;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = widget.state;
    _route ??= routeValue(
      app.engine,
      ModalRoute.of(context)!,
      value: app.share,
    );
    _stopWaiting ??= app.rows.arrive(
      app.share,
      now: app.share.current,
      order: _order,
    );
  }

  @override
  void dispose() {
    _stopWaiting?.call();
    _route?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.state.rows;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final i in _order)
          Moved(
            node: rows.hold(i).gerakNode,
            child: Moved(
              node: rows.wayIn(i).gerakNode,
              child: SizedBox(height: 56, child: Center(child: Text('Row $i'))),
            ),
          ),
      ],
    );
  }
}

void main() {
  test('a cascade follows the engine\'s reduced motion unless told', () {
    final engine = createEngine<GerakNode>(
      clock: ManualClock(),
      writer: WidgetWriter(),
    );
    addTearDown(engine.dispose);
    SheetCascade<GerakNode> rows({bool? calm}) => SheetCascade(
      engine,
      (name) => GerakNode(name: name),
      'row',
      calm: calm,
    );
    final cascade = rows();
    expect(cascade.holdPose(0.8, 3, 4)['y'], greaterThan(0));
    engine.policy = MotionPolicy.reduced;
    expect(cascade.calm, isTrue);
    expect(cascade.holdPose(0.8, 3, 4)['y'], 0);
    expect(rows(calm: false).calm, isFalse);
  });

  testWidgets(
    'a sheet bound to motion built once opens, is pulled shut and opens again cleanly',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const _SheetApp(),
        SceneScript.parse('''
{"steps": [
  {"tap": {"key": "open"}}, {"wait": 900}, {"frame": "open"},
  {"drag": {"text": "Row 0"}, "by": [0, 300], "ms": 150}, {"wait": 800}, {"frame": "closed"},
  {"tap": {"key": "open"}}, {"wait": 900}, {"frame": "open again"}
]}
'''),
        size: const Size(400, 800),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.moved, greaterThanOrEqualTo(8), reason: '$report');
      expect(
        find.text('Row 3'),
        findsNothing,
        reason: 'the check unmounts the app',
      );
    },
  );
}
