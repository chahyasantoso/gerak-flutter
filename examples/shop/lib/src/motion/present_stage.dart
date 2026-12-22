import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../models/present_model.dart';
import 'present_flight.dart';

/// Where a point of the 3D scene shows on the screen, and how many px a scene unit there takes.
typedef ScreenPlace = ({Offset at, double unitPx});

/// How big the twin's own view is, and how wide the twin is drawn in it at its own size, in px.
const twinView = 180.0;
const twinPx = 100.0;

/// How wide the present is as it drops into a sack button, in px.
const presentInSackPx = 26.0;

/// "Add to sack": the toy on the product page's turntable is wrapped in a present of its colour,
/// and the present flies into the sack ([presentWith]). The present on the turntable is in the 3D
/// scene, behind the page; its twin flies in a 3D view of its own over the page.
final class PresentStage {
  final Engine<Object?> engine;
  final bool reduced;
  final ScreenPlace? Function(vm.Vector3 world) _place;

  /// The twin's view, which flies over the page.
  final GerakNode flyer = GerakNode(name: 'present flyer');

  /// Turns the twin in its view.
  final Node spin = Node(name: 'present spin');

  /// The present on the turntable, under the product page's anchor.
  final Node holder = Node(name: 'present');

  /// The twin's own scene, once the models are in.
  Scene? twinScene;

  /// Where the twin's view stands while a present flies, its middle in global px; null while none
  /// flies.
  final ValueNotifier<Offset?> flight = ValueNotifier(null);

  /// Called as the present drops into the sack.
  VoidCallback? onLanded;

  late final Signal _now = engine.time();
  MotionInputs? _present;
  PresentModel? _model, _twin;
  Node? _anchor;
  double? _landAt;
  void Function()? _cancelLand;

  PresentStage({
    required this.engine,
    required this.reduced,
    required this._place,
  });

  /// Puts the present on the turntable under [anchor], and the toy in [pack], and readies the
  /// twin in [scene], once the models are in.
  void attach({
    required Node anchor,
    required Node pack,
    required PresentModel model,
    required PresentModel twin,
    required Scene scene,
  }) {
    _model = model;
    _twin = twin;
    _anchor = anchor;
    anchor.add(holder..add(model.root));
    twinScene = scene..add(spin..add(twin.root));
    final nodes = <String, Object>{
      'present': holder,
      'lid': model.lid,
      'bow': model.bow,
      'pack': pack,
      'present flyer': flyer,
      'present spin': spin,
    };
    _present = presentWith<Object?>(
      motionScene<Object?>(
        engine,
        (name, _) =>
            nodes[name] ??
            (throw ArgumentError('present stage: no node named "$name"')),
      ),
    );
  }

  /// Whether a present is on its way to the sack.
  bool get flying => _landAt != null;

  /// Wraps the toy on the turntable in a present of colour [rgb] and flies it into the sack button
  /// [to]. False, with nothing shown, when it cannot: with reduced motion, without the 3D view,
  /// or with no sack button to fly to.
  bool drop({required int rgb, required GerakNode? to}) {
    final present = _present;
    final anchor = _anchor;
    final target = to == null ? null : place(to);
    if (reduced || present == null || anchor == null || target == null) {
      return false;
    }
    // Where the present is as it hops, and how wide it shows there.
    final hop = _place(
      anchor.globalTransform.transformed3(
        vm.Vector3(0, presentHop + presentMiddle, 0),
      ),
    );
    if (hop == null) return false;
    _model?.paintWith(rgb);
    _twin?.paintWith(rgb);
    // The sack's mouth is a little above the button's middle.
    final away = target - hop.at + const Offset(0, -6);
    present['drop']!(
      away.dx,
      away.dy,
      presentWidth * hop.unitPx / twinPx,
      presentInSackPx / twinPx,
    );
    flight.value = hop.at;
    _landAt = _now.current + presentInSackMs;
    _cancelLand?.call();
    _cancelLand = engine.after(presentInSackMs, _land);
    engine.draw();
    return true;
  }

  void _land() {
    _cancelLand = null;
    if (_landAt == null) return;
    _landAt = null;
    flight.value = null;
    onLanded?.call();
  }

  void dispose() {
    _cancelLand?.call();
    _cancelLand = null;
    flyer.dispose();
    flight.dispose();
  }
}
