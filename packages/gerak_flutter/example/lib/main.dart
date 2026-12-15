import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

void main() => runApp(const JarApp());

const _ink = Color(0xFF3B2A1A);
const _flavours = {
  'chocolate': Color(0xFFC8874B),
  'oat': Color(0xFFD9B77E),
  'ginger': Color(0xFFB3672B),
  'matcha': Color(0xFF9CB46A),
};
const _max = 6;
const _gap = 58.0;

/// The scene's size and the point every cookie and crumb is laid out on: the middle of the jar's floor.
const _scene = Size(260, 420);
const _base = Offset(130, 390);

class JarApp extends StatelessWidget {
  /// The engine's clock; a [FrameClock] on a stopwatch when null.
  final Clock? clock;

  const JarApp({super.key, this.clock});

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: DefaultTextStyle(
      style: const TextStyle(fontSize: 16, color: _ink),
      child: ColoredBox(
        color: Color(0xFFF6EFE4),
        child: JarPage(clock: clock),
      ),
    ),
  );
}

final class _Cookie {
  final GerakNode node;
  final GerakElement<Object> el;
  final Color colour;
  _Cookie(this.node, this.el, this.colour);
}

/// A crumb drawn on the canvas.
final class _Crumb {}

class JarPage extends StatefulWidget {
  final Clock? clock;

  const JarPage({super.key, this.clock});

  @override
  State<JarPage> createState() => _JarPageState();
}

class _JarPageState extends State<JarPage> {
  final _widgets = WidgetWriter();
  final _crumbs = CanvasWriter<_Crumb>(draw: _drawCrumb);
  late final Engine<Object> _engine = createEngine(
    clock: widget.clock ?? FrameClock(),
    writer: routeWriters(_widgets, _crumbs),
  );
  final _random = seeded(2026);
  final _lidNode = GerakNode(name: 'lid');
  late final _lid = _engine.element(_lidNode, const {'rotate': -100});

  /// The cookies in the jar, bottom row first.
  final List<_Cookie> _jar = [];

  /// Every cookie still drawn, including those on their way out.
  final List<_Cookie> _shown = [];
  bool _sealed = false;
  int _serial = 0;

  static void _drawCrumb(Canvas canvas, _Crumb _, Pose _) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 8, height: 8),
        const Radius.circular(2),
      ),
      Paint()..color = _flavours['ginger']!,
    );
  }

  @override
  void initState() {
    super.initState();
    _lid; // Places the lid open from the first frame.
  }

  @override
  void dispose() {
    _widgets.dispose();
    _crumbs.dispose();
    super.dispose();
  }

  /// Where cookie [index] of [count] sits: rows of three from the floor up, each row centred.
  static Pose _slot(int index, int count) {
    final row = index ~/ 3;
    final inRow = math.min(3, count - row * 3);
    final column = index % 3;
    return {'x': (column - (inRow - 1) / 2) * _gap, 'y': -row * _gap};
  }

  void _settle([_Cookie? except]) {
    for (final (index, cookie) in _jar.indexed) {
      if (cookie == except) continue;
      cookie.el.run(springTo, SpringToParams(to: _slot(index, _jar.length)));
    }
  }

  double _pick(int count) => (_random() * count).floorToDouble();

  void _add() {
    if (_sealed || _jar.length >= _max) return;
    _serial += 1;
    final colour = _flavours.values.elementAt(_pick(_flavours.length).toInt());
    late final _Cookie cookie;
    final node = GerakNode(
      name: 'cookie $_serial',
      onRemoved: (_) => setState(() => _shown.remove(cookie)),
    );
    final el = _engine.element(node, const {'x': 0, 'y': -330, 'rotate': -50});
    cookie = _Cookie(node, el, colour);
    setState(() {
      _jar.add(cookie);
      _shown.add(cookie);
    });
    final target = _slot(_jar.length - 1, _jar.length);
    el.run(arc, ArcParams(to: {...target, 'rotate': 0}, ms: 650, height: 70));
    _settle(cookie);
  }

  void _burst(Pose at) {
    final x = at['x'] ?? 0;
    final y = at['y'] ?? 0;
    for (var i = 0; i < 7; i += 1) {
      final angle = _random() * math.pi * 2;
      final speed = 120 + _random() * 220;
      _engine
          .element(_Crumb(), {
            'x': x,
            'y': y,
            'rotate': _random() * 90,
            'opacity': 1,
          })
          .removeWith(
            throwOut,
            ThrowOutParams(
              vx: math.cos(angle) * speed,
              vy: math.sin(angle) * speed - 200,
              gravity: 900,
              spin: (_random() - 0.5) * 720,
              ms: 550,
            ),
          );
    }
  }

  void _remove() {
    if (_sealed || _jar.isEmpty) return;
    final cookie = _jar.removeLast();
    _burst(cookie.node.pose);
    final side = _random() < 0.5 ? -1.0 : 1.0;
    cookie.el.removeWith(
      throwOut,
      ThrowOutParams(
        vx: side * 260,
        vy: -760,
        gravity: 1900,
        spin: side * 420,
        ms: 750,
      ),
    );
    _settle();
  }

  void _seal() {
    _sealed = !_sealed;
    _lid.run(
      springTo,
      SpringToParams(
        to: {'rotate': _sealed ? 0 : -100},
        stiffness: 260,
        damping: 14,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            _Button(label: 'Add', onTap: _add),
            _Button(label: 'Remove', onTap: _remove),
            _Button(label: 'Seal', onTap: _seal),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox.fromSize(
          size: _scene,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 20,
                bottom: 0,
                width: 220,
                height: 230,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Positioned.fill(child: _Glass()),
                    Positioned(
                      left: -10,
                      top: -18,
                      width: 240,
                      height: 18,
                      child: Moved(
                        node: _lidNode,
                        alignment: Alignment.bottomLeft,
                        child: const _Lid(),
                      ),
                    ),
                  ],
                ),
              ),
              for (final cookie in _shown)
                Positioned(
                  key: ObjectKey(cookie),
                  left: _base.dx - 24,
                  top: _base.dy - 24,
                  width: 48,
                  height: 48,
                  child: Moved(
                    node: cookie.node,
                    child: _CookieFace(colour: cookie.colour),
                  ),
                ),
              Positioned.fill(
                child: GerakCanvas(
                  writer: _crumbs,
                  origin: Alignment(
                    _base.dx / _scene.width * 2 - 1,
                    _base.dy / _scene.height * 2 - 1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Button extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _Button({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: const TextStyle(color: Color(0xFFFFFFFF))),
    ),
  );
}

class _Glass extends StatelessWidget {
  const _Glass();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: Color(0x59C8E4F0),
      border: Border(
        left: BorderSide(color: Color(0xFF8FB6C9), width: 4),
        right: BorderSide(color: Color(0xFF8FB6C9), width: 4),
        bottom: BorderSide(color: Color(0xFF8FB6C9), width: 4),
      ),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
    ),
  );
}

class _Lid extends StatelessWidget {
  const _Lid();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFFB5651D),
      borderRadius: BorderRadius.circular(6),
    ),
  );
}

class _CookieFace extends StatelessWidget {
  final Color colour;
  const _CookieFace({required this.colour});

  static const _chip = Color(0x8C3C1E0A);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
    child: const Stack(
      children: [
        Positioned(left: 14, top: 12, width: 12, height: 10, child: _Chip()),
        Positioned(left: 26, top: 22, width: 9, height: 8, child: _Chip()),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: _CookieFace._chip, shape: BoxShape.circle),
  );
}
