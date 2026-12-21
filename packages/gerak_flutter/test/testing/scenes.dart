// Small apps for the scene check's and reel render's tests, each with one fault or none.
import 'package:flutter/widgets.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

/// A box at the top left and a button; a tap runs [move] on the box.
class BoxScene extends StatefulWidget {
  final void Function(GerakElement<GerakNode> box) onTap;
  final Widget Function(Widget box)? wrapBox;
  final bool textUnder;

  /// The text under the box's path.
  final String text;

  /// The origin of the box's turns and scales.
  final Alignment boxAlignment;

  /// Wraps the text under the box's path, as in an `Opacity` or a clip.
  final Widget Function(Widget text)? wrapText;

  /// Paints a solid panel over the text, below the box, as a page pushed over it.
  final bool coverText;

  /// Paints this over the text in the solid panel's place, below the box.
  final Widget? cover;

  /// Shows a second `Moved` whose node no element moves.
  final bool loose;

  /// The loose node's starting pose.
  final Pose looseRest;

  /// Gives the loose node an element on the tap, as a layer whose motion starts late.
  final bool looseOnTap;
  const BoxScene({
    super.key,
    required this.onTap,
    this.wrapBox,
    this.textUnder = false,
    this.text = 'Hello there, reader',
    this.boxAlignment = Alignment.topLeft,
    this.wrapText,
    this.coverText = false,
    this.cover,
    this.loose = false,
    this.looseRest = const {},
    this.looseOnTap = false,
  });

  @override
  State<BoxScene> createState() => _BoxSceneState();
}

class _BoxSceneState extends State<BoxScene> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  final node = GerakNode(name: 'box');
  late final looseNode = GerakNode(name: 'loose', rest: widget.looseRest);
  late final box = engine.element(node, const {'x': 0, 'y': 0});

  @override
  void dispose() {
    writer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final square = Container(
      width: 40,
      height: 40,
      color: const Color(0xFF3366CC),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          if (widget.loose)
            Positioned(
              right: 0,
              top: 0,
              child: Moved(
                node: looseNode,
                child: const SizedBox(width: 20, height: 20),
              ),
            ),
          if (widget.textUnder)
            Positioned(
              left: 280,
              top: 0,
              child:
                  widget.wrapText?.call(Text(widget.text)) ?? Text(widget.text),
            ),
          if (widget.coverText || widget.cover != null)
            Positioned(
              left: 260,
              top: 0,
              width: 300,
              height: 60,
              child: widget.cover ?? const ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          Positioned(
            left: 0,
            top: 0,
            child: Moved(
              node: node,
              alignment: widget.boxAlignment,
              child: widget.wrapBox?.call(square) ?? square,
            ),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            child: GestureDetector(
              key: const ValueKey('go'),
              onTap: () {
                widget.onTap(box);
                if (widget.looseOnTap) {
                  engine.element(looseNode, const {'opacity': 0});
                }
              },
              child: Container(
                width: 80,
                height: 40,
                color: const Color(0xFF999999),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void springRight(GerakElement<GerakNode> box) =>
    box.run(springTo, SpringToParams(to: {'x': 300.0}));

void easeThenJump(GerakElement<GerakNode> box) => box.run(
  Move<Object?>(
    (t, start, params, world) => {'x': t < 400 ? t / 4 : 600 + t / 4},
  ),
  null,
);

/// A box whose layout slot moves for exactly one frame, as a list item drawn at its new slot a
/// frame before its offset is written.
class BlinkScene extends StatefulWidget {
  const BlinkScene({super.key});

  @override
  State<BlinkScene> createState() => _BlinkSceneState();
}

class _BlinkSceneState extends State<BlinkScene>
    with SingleTickerProviderStateMixin {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  final node = GerakNode(name: 'item');
  late final item = engine.element(node, const {'y': 0});
  late final ticker = createTicker((_) => setState(() => frames += 1))..start();
  var frames = 0;

  @override
  void initState() {
    super.initState();
    ticker.isActive;
    item.run(easeTo, const EaseToParams(to: {'y': 200}, ms: 1000));
  }

  @override
  void dispose() {
    ticker.dispose();
    writer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    textDirection: TextDirection.ltr,
    children: [
      Positioned(
        left: 0,
        top: frames == 20 ? 120 : 0,
        child: Moved(
          node: node,
          child: Container(
            width: 40,
            height: 40,
            color: const Color(0xFF33AA66),
          ),
        ),
      ),
    ],
  );
}

/// A box that moves across the scene over one second, as a reel; [drift] adds a value that
/// changes between renders.
class ReelScene extends StatefulWidget {
  final double Function()? drift;
  const ReelScene({super.key, this.drift});

  @override
  State<ReelScene> createState() => _ReelSceneState();
}

class _ReelSceneState extends State<ReelScene> {
  final node = GerakNode(name: 'dot');
  late final Timeline timeline;

  @override
  void initState() {
    super.initState();
    final drift = widget.drift?.call() ?? 0;
    timeline = createTimeline<GerakNode>(
      clock: FrameClock(),
      writer: WidgetWriter(),
      ms: 1000,
      build: (engine) {
        engine
            .element(node, {'x': drift, 'y': 0})
            .run(
              easeTo,
              const EaseToParams(to: {'x': 300, 'y': 100}, ms: 1000),
            );
      },
    )..play();
  }

  @override
  void dispose() {
    timeline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFFFFFFFF),
    alignment: Alignment.topLeft,
    child: Moved(
      node: node,
      alignment: Alignment.topLeft,
      child: Container(width: 30, height: 30, color: const Color(0xFFCC3333)),
    ),
  );
}

/// Drives right from 0 at 0.25 px a ms, wrapping round every 1000 px to -100: the wrap happens off the
/// 800 px view, from past its right edge to before its left one.
void wrapOffScreen(GerakElement<GerakNode> box) => box.run(
  Move<Object?>((t, start, params, world) => {'x': (t / 4 + 100) % 1000 - 100}),
  null,
);

/// The same drive wrapping every 400 px from 0, so the wrap happens in plain view.
void wrapOnScreen(GerakElement<GerakNode> box) => box.run(
  Move<Object?>((t, start, params, world) => {'x': (t / 4) % 400}),
  null,
);
