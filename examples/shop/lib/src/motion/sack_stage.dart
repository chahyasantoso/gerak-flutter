import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import 'sack_motion.dart';

/// Where the sack's page puts things on a screen: the highest its sheet's top goes, the middle of
/// the header's big sack across, and the middle of the top bar's sack button, which the page grows
/// from when nothing says otherwise; and the screen's height. All in global px.
typedef SackLayout = ({
  double sheetTop,
  double header,
  Offset button,
  double height,
});

/// How fast a flick closes the sheet, in px a second.
const sackPullFling = 700.0;

/// How big the header's sack is drawn, and how big a sack button's, in px.
const sackHeaderSize = 72.0;
const sackButtonSize = 30.0;

/// The sack's page's layout on a portrait screen of [size] with [padding] for the system's bars.
SackLayout sackLayout(Size size, EdgeInsets padding) {
  final sheetTop = padding.top + 64;
  return (
    sheetTop: sheetTop,
    header: 20 + sackHeaderSize / 2,
    button: Offset(size.width - 14 - 24, padding.top + 8 + 24),
    height: size.height,
  );
}

/// App-wide state shared by the sack buttons on the shop front and product page: the displayed
/// count, the bump trigger when a present lands, the landing target node, and the tapped button's
/// global position for the next sack sheet to grow from.
final class SackBadge {
  final bool reduced;

  /// How many toys the sack buttons show: the sack's count, except that a toy flying into it as a
  /// present counts once it lands.
  final ValueNotifier<int> shown = ValueNotifier(0);

  /// Ticks once each time something drops into the sack: every sack button bumps.
  final ValueNotifier<int> bumps = ValueNotifier(0);

  /// The sack button presents fly to, the product page's; null when there is none.
  GerakNode? landing;

  /// Where the sack button that was tapped is, in global px: the next sheet grows from it.
  Offset? from;

  int _count = 0;

  SackBadge({required this.reduced});

  /// Returns and clears [from] for an opening sheet.
  Offset? takeFrom() {
    final at = from;
    from = null;
    return at;
  }

  /// The sack now holds [count] toys. With [shown] false the buttons keep their count until
  /// [land] says the present flying in has landed.
  void count(int count, {bool shown = true}) {
    _count = count;
    if (shown) this.shown.value = count;
  }

  /// Something dropped into the sack: the buttons show its count, less the [flying] that have not
  /// landed yet, and bump unless motion is reduced.
  void land({int flying = 0}) {
    shown.value = _count - flying;
    if (!reduced) bumps.value++;
  }

  void dispose() {
    shown.dispose();
    bumps.dispose();
  }
}

/// Route-scoped stage for the sack sheet (`sackWith`), owning a local [Engine] that is disposed
/// automatically when the sack route unmounts.
final class SackSheetStage {
  final bool reduced;
  final WidgetWriter _widgets = WidgetWriter();
  late final GerakStage gerakStage;

  /// The route-scoped gerak engine owned by [gerakStage].
  Engine<Object?> get engine => gerakStage.engine;

  /// The page's nodes, as `sackWith` names them.
  final GerakNode scrim = GerakNode(name: 'sack scrim');
  final GerakNode sheet = GerakNode(name: 'sack sheet');
  final GerakNode back = GerakNode(name: 'sack back');
  final GerakNode header = GerakNode(name: 'sack header');
  final GerakNode title = GerakNode(name: 'sack title');

  late final MotionInputs _sack;

  /// The page's layout on the screen as it is now.
  SackLayout? layout;

  /// How tall the sheet is asked to be, and how tall it is as it springs there.
  late final Value _fit;
  late final Signal _size;

  /// How far a finger has pulled the sheet down, in px.
  late final Value _pull;

  /// How tall the sheet is now, in px; 0 until it is first asked for.
  final ValueNotifier<double> height = ValueNotifier(0);
  bool _fitted = false;

  /// The sheet was let go to close it: the page closes the sack.
  VoidCallback? onPulledShut;

  /// Called when the page opens, changes route progress, or finishes closing.
  VoidCallback? onSceneState;

  bool _open = false;
  double _route = 0;
  bool _disposed = false;

  SackSheetStage({
    required FrameClock clock,
    required this.reduced,
    this.onSceneState,
  }) {
    gerakStage = GerakStage(
      clock: clock,
      writer: _widgets,
      policy: reduced ? MotionPolicy.reduced : MotionPolicy.full,
    );
    _fit = engine.value(0, min: 0);
    _size = engine.smooth(_fit, spring: sackSizeSpring);
    _pull = engine.value(0, min: 0);
    engine.watch(_size, (px) => height.value = px);
    final nodes = {
      for (final node in [scrim, sheet, back, header, title]) node.name: node,
    };
    _sack = sackWith<Object?>(
      motionScene<Object?>(
        engine,
        (name, _) =>
            nodes[name] ??
            (throw ArgumentError('sack stage: no node named "$name"')),
      ),
      calm: reduced,
      size: _size,
      pulled: _pull,
    );
  }

  /// Whether the page is open or still closing.
  bool get busy => _open;

  /// The route's number: 0 shut, 1 open.
  double get route => _route;

  /// Whether this stage and its local engine have been disposed.
  bool get disposed => _disposed;

  /// The page opens: its sheet below the screen, its header's sack on the button it grows from.
  void open({SackLayout? layout, Offset? from}) {
    if (layout != null) this.layout = layout;
    _open = true;
    final current = this.layout;
    final at = from ?? current?.button;
    if (current == null || at == null) return;
    if (!_fitted) _sizeTo(current.height - current.sheetTop, jump: true);
    _sack['open']!(
      current.height,
      at.dx - current.header,
      at.dy,
      sackButtonSize / sackHeaderSize,
    );
  }

  /// What the sheet holds is [content] px tall: the sheet is as tall, up to its highest. The first
  /// time it is so at once, and then it springs there as lines come and go.
  void fit(double content) {
    final layout = this.layout;
    if (_disposed || layout == null) return;
    _sizeTo(
      math.min(content, layout.height - layout.sheetTop),
      jump: reduced || !_fitted,
    );
    _fitted = true;
  }

  void _sizeTo(double px, {required bool jump}) {
    _fit.set(px, jump: jump);
    if (!jump || height.value == px) return;
    height.value = px;
    _sack['cut']!();
  }

  /// How far the sheet is pulled down now, in px.
  double get pulled => _pull.current;

  /// A finger moves the sheet [dy] px, down when positive. What it cannot use is given back: a
  /// sheet at its top goes no further up.
  double pull(double dy) {
    if (_disposed || !_open) return 0;
    final now = _pull.current;
    final next = math.max(0.0, now + dy);
    if (next != now) _pull.set(next);
    return now + dy - next;
  }

  /// The finger let the sheet go at [speed] px a second, down when positive: past a good part of
  /// its height, or flicked down, it closes; else it springs back up.
  void letGo(double speed) {
    if (_disposed || !_open || _pull.current <= 0) return;
    final shut =
        speed > -sackPullFling &&
        swipedAside(
          _pull.current,
          speed,
          distance: height.value * 0.4,
          fling: sackPullFling,
          left: false,
        );
    if (shut) {
      // With reduced motion it fades where it is.
      if (!reduced) {
        _pull.flingTo(
          points: [math.max(height.value, _pull.current)],
          speed: speed,
        );
      }
      onPulledShut?.call();
    } else {
      _pull.flingTo(points: const [0], speed: speed);
    }
  }

  /// The route is gone.
  void gone() {
    _open = false;
    _route = 0;
    onSceneState?.call();
  }

  /// The route's number, as the page route's animation plays or a finger swipes it.
  void routeTo(double t) {
    if (_disposed) return;
    _route = t;
    // As on the product page: the frame the route's ticker runs in shows it.
    _sack['route']!(t);
    onSceneState?.call();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _open = false;
    _route = 0;
    onPulledShut = null;
    gerakStage.dispose();
    height.dispose();
    for (final node in [scrim, sheet, back, header, title]) {
      node.dispose();
    }
  }
}
