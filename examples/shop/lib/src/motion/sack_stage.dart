import 'package:flutter/widgets.dart';
import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import 'sack_motion.dart';

/// Where the sack's page puts things on a screen: its sheet's top, the middle of the header's big
/// sack, and the middle of the top bar's sack button, which the page grows from when nothing says
/// otherwise; and the screen's height. All in global px.
typedef SackLayout = ({
  double sheetTop,
  Offset header,
  Offset button,
  double height,
});

/// How big the header's sack is drawn, and how big a sack button's, in px.
const sackHeaderSize = 72.0;
const sackButtonSize = 30.0;

/// The sack's page's layout on a portrait screen of [size] with [padding] for the system's bars.
SackLayout sackLayout(Size size, EdgeInsets padding) {
  final sheetTop = padding.top + 64;
  return (
    sheetTop: sheetTop,
    header: Offset(20 + sackHeaderSize / 2, sheetTop + 18 + sackHeaderSize / 2),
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

  /// Something dropped into the sack: the buttons show its count, and bump unless motion is
  /// reduced.
  void land() {
    shown.value = _count;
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

  /// The page's line [key], which stood at [index], was taken out: the page throws it out.
  void Function(String key, int index)? onUnbag;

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
    final away = at - current.header;
    _sack['open']!(
      current.height - current.sheetTop,
      away.dx,
      away.dy,
      sackButtonSize / sackHeaderSize,
    );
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

  /// Line [key], which stood at [index], was taken out: tell the page to throw it out.
  void unbag(String key, int index) => onUnbag?.call(key, index);

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _open = false;
    _route = 0;
    onUnbag = null;
    gerakStage.dispose();
    for (final node in [scrim, sheet, back, header, title]) {
      node.dispose();
    }
  }
}
