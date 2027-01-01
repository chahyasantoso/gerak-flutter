# Painting and building only what looks different

Read this when the profile shows painting or building in frames where hardly anything moves. It is what took most of the
work off the UI thread in the third app: a page on which something always moves, so that "something has moved" is true on
every frame.

## Four rules

1. **Each thing that moves by itself is a picture of its own:** a `RepaintBoundary` round it. Not round every widget: a
   layer costs too, and a thing that never moves alone belongs with its neighbours.
2. **A painter hears only of the numbers it has read.** Nobody writes a list of them, so nobody can forget one.
3. **What only goes to another place is put there** by a `Transform` round a child that was made before.
4. **Nobody is told that time has gone by.** What shows a clock reads the clock while it is painted.

And one for reading: read a number only where you need it. One glance at "now" means every frame.

## A painter that knows what it read

`super(repaint: node)` paints at every write of the node, also when the painter shows none of what was written. This
remembers each number as it is read, and compares before it asks for a paint. It isn't in gerak; copy it.

```dart
/// The numbers a painter read the last time it painted. It tells when one of them has changed.
class ReadNumbers extends ChangeNotifier {
  ReadNumbers(this.moves) {
    moves.addListener(_compare);
  }

  /// Tells when anything may have moved: a node, or `Listenable.merge` of several.
  final Listenable moves;

  final List<(double Function() read, double value)> _last = [];

  /// Forgets the last painting. Call it first in `paint`.
  void begin() => _last.clear();

  /// Reads a number, and remembers what it was.
  double call(double Function() read) {
    final value = read();
    _last.add((read, value));
    return value;
  }

  void _compare() {
    if (_last.any((it) => it.$1() != it.$2)) notifyListeners();
  }

  @override
  void dispose() {
    moves.removeListener(_compare);
    super.dispose();
  }
}

class DialPainter extends CustomPainter {
  DialPainter(this.numbers, this.hand, this.label) : super(repaint: numbers);

  final ReadNumbers numbers; // made and disposed by the State, one for each painter
  final GerakNode hand;
  final String label;

  @override
  void paint(Canvas canvas, Size size) {
    numbers.begin();
    final turn = numbers(() => hand.pose['turn'] ?? 0);
    // draw the dial with [turn] and [label]
  }

  @override
  bool shouldRepaint(DialPainter old) => old.numbers != numbers || old.hand != hand || old.label != label;
}
```

**What it can't see is what is no number.** When the label changes and nothing has moved yet, a painter that hears only
of its numbers would go on showing the old one. So hand such things to the painter, and compare them in `shouldRepaint`.

The end of a spring goes on changing a number for half a second that nobody can see. Round it as you read it, such as
`numbers(() => (node.opacity * 255).roundToDouble())`.

## Keeping a widget

Flutter doesn't build a child again that is the same object. So make what stays the same once, and hand it in as
`child`:

```dart
class _OrderListState extends State<OrderList> {
  late Widget _rows = _makeRows();

  Widget _makeRows() => Column(children: [for (final order in widget.orders) OrderRow(order)]);

  @override
  void didUpdateWidget(OrderList old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.orders, widget.orders)) _rows = _makeRows();
  }

  @override
  void reassemble() {
    super.reassemble();
    _rows = _makeRows(); // for hot reload, and for the second test below
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.top,
    builder: (_, top, rows) => Transform.translate(offset: Offset(0, top), child: rows),
    child: _rows,
  );
}
```

`didUpdateWidget` has to compare everything the rows are made from: what is forgotten there is what the page will show
wrongly. If the rows are built again all the same, look for something above them that is made anew in every frame: an
`InheritedWidget` whose data has no `==`, or a new list with the same things in it.

## The two tests

**Counting.** `debugOnProfilePaint` tells of every paint, and `debugOnRebuildDirtyWidget` of every build. Set them back
to null at the end, or the next test fails.

```dart
final painted = <Type>[];
debugOnProfilePaint = (object) {
  if (object is! RenderCustomPaint) return;
  if (object.painter case final painter?) painted.add(painter.runtimeType);
};
for (var frame = 0; frame < 30; frame++) {
  await tester.pump(const Duration(milliseconds: 16));
}
debugOnProfilePaint = null;
expect(painted, isEmpty, reason: 'at rest');
```

In the third app the first run named eleven kinds of painters at rest, on a page where only a figure breathed.

**The same page, made anew.** This is what makes the change safe:

```dart
final shown = await pixels(tester); // your helper: the bytes of toImage() of the RepaintBoundary with pageKey
tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
tester.renderObject(find.byKey(pageKey)).reassemble();
await tester.pump(); // no time goes by
expect(await pixels(tester), shown);
```

Do it every 60 ms all the way through the app: each state, each change, something being dragged, something being typed.
Leave the rounding out for it. Two traps: it sees only what a widget test can draw, so no 3D; and it is blind to a
widget that is kept, unless that is made anew in `reassemble`, as above.

It found a note that stayed on a page it did not belong to. Pictures of all pages had shown it too, but there it looked
like something that had always been there.
