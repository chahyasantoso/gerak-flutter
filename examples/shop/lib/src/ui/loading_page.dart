import 'package:flutter/widgets.dart';
import 'package:gerak/tools.dart' show MotionInputs;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../models/shop_models.dart' show shopModelCount;
import '../motion/loading_motion.dart';
import '../motion/shop_stage.dart';
import '../motion/sky.dart' show skyHeight, skyWidth;
import '../state/shop_controller.dart';
import 'launch.dart';
import 'look.dart';
import 'parts/sack_button.dart' show SackPainter;

/// The page the shop shows while its 3D models load, taking over from the phone's launch screen:
/// the same colour, the gift sack in the same place, and snow falling. Under the sack hangs a
/// string of bulbs, one for each model, which light one by one as the models come in. Once all
/// have, the bulbs twinkle, the sack hops, and the page lifts away up the screen as the shop opens
/// under it; [onGone] once it has.
///
/// With reduced motion the bulbs only come on, and the page fades. When the 3D view cannot start,
/// the page fades at once, and the shop says why.
class LoadingPage extends StatefulWidget {
  final VoidCallback onGone;

  const LoadingPage({super.key, required this.onGone});

  @override
  State<LoadingPage> createState() => _LoadingPageState();
}

class _LoadingPageState extends State<LoadingPage>
    with GerakOwner<LoadingPage> {
  late final ShopStage _stage;
  late final MotionInputs _motion;
  late final GerakNode _page = ownNode(name: 'loading');
  late final GerakNode _sack = ownNode(name: 'loading sack');
  late final List<GerakNode> _bulbs = [
    for (var i = 0; i < shopModelCount; i++) ownNode(name: 'loading bulb $i'),
  ];

  /// How many bulbs are lit, and the cancel handle for the wait before the next may light.
  int _lit = 0;
  void Function()? _cancelNext;

  /// Whether the page has started to go, and its cancel handle to open the shop or be gone.
  bool _going = false;
  void Function()? _cancelLeaving;
  double _height = 800;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>()..setLoadingCovered(true);
    final nodes = <String, GerakNode>{
      'loading': _page,
      'loading sack': _sack,
      for (final (i, bulb) in _bulbs.indexed) 'loading bulb $i': bulb,
    };
    _motion = loadingWith<Object>(
      ownScene(_stage.engine, (name, _) => nodes[name]!),
      bulbs: shopModelCount,
      calm: _stage.reduced,
    );
    _stage.loadedModels.addListener(_lightNext);
    _stage.addListener(_check);
    _lightNext();
  }

  @override
  void dispose() {
    _stage.loadedModels.removeListener(_lightNext);
    _stage.removeListener(_check);
    _cancelNext?.call();
    _cancelNext = null;
    _cancelLeaving?.call();
    _cancelLeaving = null;
    _stage.setLoadingCovered(false);
    super.dispose();
  }

  /// Lights the next bulb when another model is in, no sooner than [bulbGapMs] after the last.
  void _lightNext() {
    if (_cancelNext != null || _going) return;
    if (_lit >= _stage.loadedModels.value) return _check();
    _motion['light']!(_lit.toDouble());
    _lit++;
    _cancelNext = _stage.engine.after(bulbGapMs.toDouble(), () {
      _cancelNext = null;
      _lightNext();
    });
  }

  /// Goes once everything is in and every bulb has lit, or at once when the 3D view cannot start.
  void _check() {
    if (_going || !mounted) return;
    if (_stage.loadError != null) {
      _leave(fade: true);
    } else if (_stage.loaded && _lit >= shopModelCount && _cancelNext == null) {
      _leave(fade: _stage.reduced);
    }
  }

  /// The shop opens as the page lifts away, or as it fades.
  void _leave({required bool fade}) {
    _going = true;
    _cancelNext?.call();
    _cancelNext = null;
    _stage.setLoadingCovered(false);
    final shop = context.read<ShopController>();
    if (fade) {
      _motion['fade']!();
      shop.start();
      _cancelLeaving = _stage.engine.after(
        (loadingFadeMs + 40).toDouble(),
        () {
          _cancelLeaving = null;
          widget.onGone();
        },
      );
      return;
    }
    // Past the top of the screen, from the dip it starts with.
    _motion['done']!(_height + 40);
    _cancelLeaving = _stage.engine.after(twinkleMs.toDouble(), () {
      _cancelLeaving = null;
      shop.start();
      _cancelLeaving = _stage.engine.after((liftMs + 40).toDouble(), () {
        _cancelLeaving = null;
        widget.onGone();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final size = MediaQuery.sizeOf(context);
    _height = size.height;
    final middle = size.center(Offset.zero);
    final stringTop = middle.dy + launchSackSize / 2 + 26;
    final string = _BulbString(lights: _bulbs, night: look.night);
    return AbsorbPointer(
      child: Semantics(
        label: 'Toy Box is opening',
        child: Moved(
          node: _page,
          child: RepaintBoundary(
            child: ColoredBox(
              color: launchColourOf(look),
              child: Stack(
                children: [
                  // The shop's own snow, in its sky's space, as the stage fits it in.
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: skyWidth,
                            height: skyHeight,
                            child: GerakCanvas(writer: _stage.sky),
                          ),
                        ),
                      ),
                    ),
                  ),
                // Where the launch screen draws it, as big.
                Positioned(
                  left: middle.dx - launchSackSize / 2,
                  top: middle.dy - launchSackSize / 2,
                  child: Moved(
                    node: _sack,
                    alignment: Alignment.bottomCenter,
                    child: const CustomPaint(
                      size: Size.square(launchSackSize),
                      painter: SackPainter(),
                    ),
                  ),
                ),
                Positioned(
                  left: middle.dx - string.width / 2,
                  top: stringTop,
                  child: string,
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  top: stringTop + _BulbString.height + 14,
                  child: Text(
                    'Wrapping the toys…',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: serif,
                      fontStyle: FontStyle.italic,
                      fontSize: 17,
                      color: look.skyInk,
                    ),
                  ),
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The colours the bulbs light in, from the left.
const _bulbColours = [
  Color(0xFFE84A55),
  Color(0xFFF4C542),
  Color(0xFF46C27A),
  Color(0xFF4FA3F0),
  Color(0xFFE84A55),
  Color(0xFFF4C542),
  Color(0xFF46C27A),
];

/// A string of Christmas bulbs: a wire drooping between its ends, and on it a bulb of unlit glass
/// for each of [lights], over which its light, on its node, shows as it comes on.
class _BulbString extends StatelessWidget {
  final List<GerakNode> lights;
  final bool night;

  const _BulbString({required this.lights, required this.night});

  /// How far apart the bulbs hang, how far the string runs past the end ones, and how far its
  /// middle droops, in px.
  static const gap = 30.0;
  static const end = 14.0;
  static const sag = 14.0;

  /// From the wire's ends to the bottom of the lowest bulb.
  static const height = sag + 22;

  /// The size of a bulb's light, glow and all, round the middle of its glass.
  static const lightSize = Size(30, 34);

  double get width => 2 * end + (lights.length - 1) * gap;

  /// Where bulb [i] hangs from the wire.
  Offset hook(int i) {
    final x = end + i * gap;
    final across = (x - width / 2) / (width / 2);
    return Offset(x, sag * (1 - across * across));
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _WirePainter(
              hooks: [for (var i = 0; i < lights.length; i++) hook(i)],
              sag: sag,
              night: night,
            ),
          ),
        ),
        for (final (i, light) in lights.indexed)
          Positioned(
            left: hook(i).dx - lightSize.width / 2,
            top: hook(i).dy + _glassMiddle - lightSize.height / 2,
            child: Moved(
              node: light,
              child: CustomPaint(
                size: lightSize,
                painter: _LightPainter(_bulbColours[i % _bulbColours.length]),
              ),
            ),
          ),
      ],
    ),
  );
}

/// How far below its hook a bulb's glass has its middle, under its cap.
const _glassMiddle = 5.0 + 7.5;

/// A bulb's glass round [middle]: rounded at its cap, coming to a point below.
Path _glass(Offset middle) {
  final top = middle.dy - 7.5;
  final x = middle.dx;
  return Path()
    ..moveTo(x - 4, top)
    ..cubicTo(x - 7.5, top + 5, x - 4.5, top + 12, x, top + 15.5)
    ..cubicTo(x + 4.5, top + 12, x + 7.5, top + 5, x + 4, top)
    ..close();
}

/// The wire, and on it each bulb's cap and its glass unlit.
final class _WirePainter extends CustomPainter {
  final List<Offset> hooks;
  final double sag;
  final bool night;

  const _WirePainter({
    required this.hooks,
    required this.sag,
    required this.night,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final wire = Paint()
      ..color = night ? const Color(0xFF55618F) : const Color(0xFF3D6A97)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        // A parabola through every hook: its middle droops half as far as its control point.
        ..quadraticBezierTo(size.width / 2, 2 * sag, size.width, 0),
      wire,
    );
    final cap = Paint()
      ..color = night ? const Color(0xFF8A90B0) : const Color(0xFF5E7FA3);
    final glass = Paint()
      ..color = night ? const Color(0x33FFFFFF) : const Color(0x40FFFFFF);
    final rim = Paint()
      ..color = night ? const Color(0x59FFFFFF) : const Color(0x8CFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final hook in hooks) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(hook.dx - 3, hook.dy - 0.5, 6, 5.5),
          const Radius.circular(1.2),
        ),
        cap,
      );
      final shape = _glass(hook + const Offset(0, _glassMiddle));
      canvas
        ..drawPath(shape, glass)
        ..drawPath(shape, rim);
    }
  }

  @override
  bool shouldRepaint(_WirePainter old) =>
      old.night != night || old.hooks.length != hooks.length;
}

/// A bulb's light: a glow round it, the glass in its colour, and a glint.
final class _LightPainter extends CustomPainter {
  final Color colour;

  const _LightPainter(this.colour);

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero);
    canvas
      ..drawCircle(
        middle,
        size.width / 2,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  colour.withValues(alpha: 0.6),
                  colour.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromCircle(center: middle, radius: size.width / 2),
              ),
      )
      ..drawPath(_glass(middle), Paint()..color = colour)
      ..drawOval(
        Rect.fromCenter(
          center: middle + const Offset(-1.8, -2.5),
          width: 2.6,
          height: 5,
        ),
        Paint()..color = const Color(0x99FFFFFF),
      );
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.colour != colour;
}
