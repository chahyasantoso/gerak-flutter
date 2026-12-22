import 'dart:math' as math;
import 'dart:ui' show Color, Offset, Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter_scene/scene.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../domain/catalogue.dart';
import '../models/shelf_model.dart';
import '../models/toy_model.dart';
import 'product_motion.dart';
import 'product_parts.dart';

/// Where the shelf's camera is and how big its view is, as the stage view gives them.
typedef ProductView = ({Camera camera, Size size});

/// Where the product page shows its toy (its window, in screen px) and where its sheet starts, on
/// a screen [height] px tall.
typedef ProductLayout = ({Rect window, double sheetTop, double height});

/// The product page's layout on a portrait screen of [size] with [padding] for the system's bars:
/// the toy's window under the back button, and the sheet from a little over halfway down. The
/// page lays itself out by it, and the stage places the turntable by it before the page is built.
ProductLayout productLayout(Size size, EdgeInsets padding) {
  final top = padding.top + 60;
  final sheetTop = math.max(top + 200, size.height * 0.52);
  return (
    window: Rect.fromLTRB(0, top, size.width, sheetTop - 4),
    sheetTop: sheetTop,
    height: size.height,
  );
}

/// What flies from a card to the product page's header: the toy, and the centres of the card's
/// name and price in global px.
typedef Flight = ({Toy toy, Offset nameAt, Offset priceAt});

/// The card's name and price sizes, and the header's: a flyer starts at the card's.
const cardNameSize = 28.0;
const cardPriceSize = 18.0;
const headerNameSize = 24.0;
const headerPriceSize = 22.0;

/// A label's chip: its height, and how far above the spot its middle is with no lift.
const labelChipHeight = 26.0;
const labelChipAbove = 28.0;

/// About how wide a label's chip is for [text], in px.
double chipWidth(String text) => 20 + 7.2 * text.length;

/// How long a toy's paint takes to fade to a new colourway, in ms.
const repaintMs = 520.0;

/// How long the 360 tour takes to go round once, in ms.
const tourMs = 8000.0;

/// Degrees the toy turns per px the finger drags it.
const turnPerPx = 0.45;

/// The product page's side of the stage: the 3D nodes the toy hops to, the widgets' nodes that
/// make way and rise, the flight of the name and price, the labels, the 360 tour, the parts
/// pulling apart, and the toy's paint and size. The shop stage hands it its effects.
final class ProductStage {
  final Engine<Object?> engine;
  final SceneWriter _models;
  final Clock _clock;
  final bool reduced;
  final ToyModel? Function(String id) _toyOf;

  /// Toy [id]'s own place on the shelf, which its model stands in: this page sinks it while
  /// another toy's page is open.
  final Node Function(String id) _slotOf;
  final Offset? Function(vm.Vector3 world) _project;
  final ProductView? Function() _view;

  /// Above the turning shelf: it sinks back while a page is open.
  final Node sink = Node(name: 'shelf sink');

  /// Where the turntable stands, in front of the shelf; placed when a page opens.
  final Node anchor = Node(name: 'product anchor');
  final Node _turn = Node(name: 'turn');
  final Node _tour = Node(name: 'tour');
  final Node _turntableTurn = Node(name: 'turntable turn');
  final Node _turntableTour = Node(name: 'turntable tour');
  final Node _turntable = Node(name: 'turntable');
  final Node _carrier = Node(name: 'carrier');
  final Node _grow = Node(name: 'grow');

  /// Holds the open toy on the turntable: it shrinks into a present as it goes into the sack.
  final Node pack = Node(name: 'pack');

  /// The widgets' nodes, as `productWith` names them.
  final GerakNode panel = GerakNode(name: 'panel');
  final GerakNode topBar = GerakNode(name: 'top bar');
  final GerakNode masthead = GerakNode(name: 'masthead');
  final GerakNode sheet = GerakNode(name: 'sheet');
  final GerakNode back = GerakNode(name: 'back');
  final GerakNode headerName = GerakNode(name: 'header name');
  final GerakNode headerPrice = GerakNode(name: 'header price');
  final GerakNode headerSubtitle = GerakNode(name: 'header subtitle');
  final GerakNode flyerName = GerakNode(name: 'flyer name');
  final GerakNode flyerPrice = GerakNode(name: 'flyer price');
  final GerakNode dotsFlight = GerakNode(name: 'dots flight');

  /// The veil that dims the shelf and the sky behind the toy, and the snow over them, which thins.
  final GerakNode dim = GerakNode(name: 'dim');
  final GerakNode snow = GerakNode(name: 'snow');

  /// Whether the toy stands on the page's turntable, which shows in a 3D view of its own over
  /// [dim]: from the page opening until it has gone.
  final ValueNotifier<bool> showing = ValueNotifier(false);
  final List<GerakNode> labels = [
    for (var i = 0; i < labelCount; i++) GerakNode(name: 'label $i'),
  ];
  final List<GerakNode> _spots = [
    for (var i = 0; i < labelCount; i++) GerakNode(name: 'spot $i'),
  ];

  /// Tells the blueprint to draw again when the open toy's parts move.
  final BlueprintWriter blueprint;

  late final MotionInputs _product;
  late final MotionInputs _labels;
  final Map<String, MotionInputs> _explodes = {};

  /// The 360 tour: the toy goes once round on the turntable, on a clock of its own, to play,
  /// pause and scrub.
  late final Timeline tour;

  /// The flight from the card that opened the page, while one is on.
  final ValueNotifier<Flight?> flight = ValueNotifier(null);

  GerakNode? _cardName, _cardPrice;
  Toy? _open;
  bool _closing = false;
  double _route = 0;
  double _flightValue = 0;
  double _dragFrom = 0, _dragPx = 0;
  void Function()? _stopSpots;
  Toy? _spotsToy;
  ToyModel? _spotsModel;
  List<({int i, Hotspot spot, Node part, double width})> _resolvedSpots =
      const [];
  final List<({double dx, double dy, double shown, double lift})?> _lastSpots =
      List.filled(labelCount, null);
  bool _spotsHidden = false;
  double _lastExplode = 0;
  final Map<String, Node> _paint = {};
  final Map<String, ({Color from, Color to})> _tints = {};
  final Map<String, Color> _shownPaint = {};

  ProductStage({
    required this.engine,
    required this._models,
    required this._clock,
    required this.blueprint,
    required this.reduced,
    required this._toyOf,
    required this._slotOf,
    required this._project,
    required this._view,
  }) {
    // Keep _carrier directly under anchor so the hop trajectory (dx, dy, dz) stays in anchor's
    // unrotated space even while _turn unwinds from a user spin. The turntable mirrors _turn and
    // _tour so the disc spins in lockstep with the toy.
    anchor
      ..add(_turntableTurn..add(_turntableTour..add(_turntable)))
      ..add(_carrier..add(_turn..add(_tour..add(_grow..add(pack)))));
    final nodes = <String, Object>{
      'shelf sink': sink,
      'turntable': _turntable,
      'carrier': _carrier,
      'turn': _turn,
      'grow': _grow,
      for (final node in [
        panel,
        topBar,
        masthead,
        sheet,
        back,
        headerName,
        headerPrice,
        headerSubtitle,
        flyerName,
        flyerPrice,
        dotsFlight,
        dim,
        snow,
        ...labels,
        ..._spots,
      ])
        node.name: node,
      for (final toy in catalogue) 'shelved ${toy.id}': _slotOf(toy.id),
    };
    final scene = motionScene<Object?>(engine, (name, _) {
      if (name == 'card name') return _cardName!;
      if (name == 'card price') return _cardPrice!;
      return nodes[name] ??
          (throw ArgumentError('product stage: no node named "$name"'));
    });
    _product = productWith<Object?>(
      scene,
      calm: reduced,
      shelved: [for (final toy in catalogue) 'shelved ${toy.id}'],
      onFlight: _onFlight,
    );
    _labels = labelsWith<Object?>(scene);
    tour = createTimeline<Node>(
      clock: _clock,
      writer: _KeepWriter(_models, mirror: _turntableTour),
      ms: tourMs,
      loop: true,
      build: (engine) => engine
          .element(_tour, const {})
          .run(
            easeTo,
            EaseToParams(
              to: const {'rotateY': -360},
              ms: tourMs,
              ease: Eases.sineInOut,
            ),
          ),
    );
  }

  /// The toy whose page is open, or closing.
  Toy? get open => _open;

  /// Whether a page is open or still closing: no other may open until it has gone.
  bool get busy => _open != null;

  /// The route's number: 0 on the shop front, 1 with the page open.
  double get route => _route;

  /// The product page's layout on the screen as it is now; the screen sets it as it builds.
  ProductLayout? layout;

  /// Hangs the shelf's turntable and each toy's parts for pulling apart, once the models load.
  void attach(ShelfModel shelf, Map<String, ToyModel> toys) {
    final model = shelf.turntable;
    if (model != null) {
      // Out of the shelf's file and into the turntable's node, keeping the turn the glTF file's
      // root gives it.
      final within =
          shelf.root.localTransform *
          vm.Matrix4.inverted(shelf.root.globalTransform) *
          model.globalTransform;
      // Only its turn: where it waited in the shelf does not matter.
      within.setTranslationRaw(0.0, 0.0, 0.0);
      model.parent?.remove(model);
      model.localTransform = within;
      _turntable.add(model);
    }
    for (final MapEntry(key: id, value: toy) in toys.entries) {
      final wrappers = <String, Node>{};
      for (final part in toy.exploded.keys) {
        final node = toy.parts[part]!;
        final parent = node.parent!;
        parent.remove(node);
        final wrapper = Node(name: 'explode $id $part')..add(node);
        parent.add(wrapper);
        wrappers['explode $part'] = wrapper;
      }
      _explodes[id] = explodeWith<Object?>(
        motionScene<Object?>(engine, (name, _) => wrappers[name]!),
        exploded: toy.exploded,
      );
      _paint[id] = Node(name: 'paint $id');
    }
  }

  /// The card the next page opens from: its name and price fly to the page's header.
  void flyFrom({
    required Toy toy,
    required GerakNode name,
    required GerakNode price,
  }) {
    final nameAt = place(name);
    final priceAt = place(price);
    if (reduced || nameAt == null || priceAt == null) return;
    _cardName = name;
    _cardPrice = price;
    flight.value = (toy: toy, nameAt: nameAt, priceAt: priceAt);
  }

  /// Toy [toy]'s page opens: it is hung on the carrier, from where it stands on the shelf, and the
  /// route brings it to the turntable.
  void openFor(Toy toy, {required int size}) {
    _open = toy;
    _closing = false;
    showing.value = true;
    tour
      ..pause()
      ..seek(0);
    _placeAnchor();
    final slot = _slotOf(toy.id);
    final model = _toyOf(toy.id);
    var offset = (x: 0.0, y: 0.0, z: 0.0, turn: 0.0);
    if (model != null) {
      final within =
          vm.Matrix4.inverted(anchor.globalTransform) * slot.globalTransform;
      final at = within.getTranslation();
      // The shelf turns its slots about y only: the turn is the angle of the slot's own x axis.
      final across = within.transform3(vm.Vector3(1, 0, 0)) - at;
      offset = (
        x: at.x,
        y: at.y,
        z: at.z,
        turn: -math.atan2(across.z, across.x) * 180 / math.pi,
      );
      model.root.parent?.remove(model.root);
      pack.add(model.root);
      blueprint.watch(model);
    }
    final layout = this.layout;
    final size0 = sizeScales[size.clamp(0, sizeScales.length - 1)];
    _product['open']!(
      offset.x,
      offset.y,
      offset.z,
      offset.turn,
      size0,
      layout == null ? 900.0 : layout.height - layout.sheetTop + 24,
    );
    _product['others']!(catalogue.indexWhere((t) => t.id == toy.id).toDouble());
    if (flight.value != null) _product['fly']!();
    _labels['pick']!(-1.0);
    _spotsToy = null;
    _spotsModel = null;
    _resolvedSpots = const [];
    _lastSpots.fillRange(0, _lastSpots.length, null);
    _spotsHidden = false;
    _lastExplode = 0;
    _turntableTurn.localTransform = vm.Matrix4.identity();
    _turntableTour.localTransform = vm.Matrix4.identity();
    _stopSpots ??= engine.watch(engine.time(), (_) => _placeSpots());
    onSceneState?.call();
  }

  /// Once the page is laid out: the name and price aim at where the header shows them, given as
  /// the centres of its name and price in global px.
  /// [nameScale] and [priceScale] are the header's own scale of them, less than 1 once shrunk.
  void aim({
    required Offset name,
    required Offset price,
    double nameScale = 1,
    double priceScale = 1,
  }) {
    final from = flight.value;
    if (from == null) return;
    final toName = name - from.nameAt;
    final toPrice = price - from.priceAt;
    _product['aim']!(
      toName.dx,
      toName.dy,
      toPrice.dx,
      toPrice.dy,
      cardNameSize / headerNameSize,
      cardPriceSize / headerPriceSize,
      nameScale,
      priceScale,
    );
  }

  /// The page closes: the tour stops and hands its turn on, and the turn and size unwind with
  /// the route.
  void close() {
    if (_open == null || _closing) return;
    _closing = true;
    final toured = _models.poseOf(_tour)?['rotateY'] ?? 0;
    tour
      ..pause()
      ..seek(0);
    _product['absorb']!(toured);
    _product['close']!();
    engine.draw();
  }

  /// Closes and resets the product page at once (e.g. under a closing checkout after an order),
  /// returning the toy to its shelf slot and clearing any title/price flight immediately.
  void snapGone() {
    if (_open == null) return;
    _closing = true;
    tour
      ..pause()
      ..seek(0);
    _route = 0;
    _flightValue = 0;
    _product['snap']!();
    _clearFlight();
    gone();
    engine.draw();
  }

  /// The route is gone: the toy goes back to its place on the shelf, where the carrier has just
  /// brought it.
  void gone() {
    final toy = _open;
    if (toy == null || !_closing) return;
    _stopSpots?.call();
    _stopSpots = null;
    _spotsToy = null;
    _spotsModel = null;
    _resolvedSpots = const [];
    _lastSpots.fillRange(0, _lastSpots.length, null);
    _spotsHidden = false;
    final model = _toyOf(toy.id);
    if (model != null && identical(model.root.parent, pack)) {
      pack.remove(model.root);
      _slotOf(toy.id).add(model.root);
    }
    blueprint.watch(null);
    _inside = 0;
    if (_lastExplode != 0) {
      _lastExplode = 0;
      _explodes[toy.id]?['inside']!(0.0);
    }
    _product['reset']!();
    _open = null;
    _closing = false;
    showing.value = false;
    // The name and price flight trails the route on a spring: keep FlightLayer alive after route
    // dismissal until the spring actually lands at the card (f <= 0.001), so the flyers never
    // vanish mid-air while the card's own text is still hidden.
    if (_flightValue <= 0.001 || _route > 0.001) {
      _clearFlight();
    }
    onSceneState?.call();
  }

  void _onFlight(double f) {
    _flightValue = f;
    if (_open == null && flight.value != null && f <= 0.001) {
      _clearFlight();
    }
  }

  void _clearFlight() {
    _cardName = _cardPrice = null;
    flight.value = null;
  }

  /// The route's number, as the page route's animation plays or a finger swipes it.
  void routeTo(double t) {
    if (_route >= 1 && t < 1) onLeaving?.call();
    _route = t;
    _product['route']!(t);
    _explode();
    onSceneState?.call();
    // The route's ticker may run after the engine's tick in a frame; the engine draws a change
    // made part way through a frame at once, so this frame shows it.
  }

  /// How far the sheet's header has shrunk, 0 to 1.
  void shrinkHeader(double s) => _product['shrink']!(s.clamp(0.0, 1.0));

  /// How far the Inside section has passed through the sheet, 0 to 1.
  void inside(double t) {
    _inside = t;
    _explode();
  }

  // How far the sheet has scrolled into the inside, 0 to 1.
  double _inside = 0;

  /// The toy comes apart as far as the sheet has scrolled into the inside, and back together with
  /// the route as the page closes, so it is whole again on the shelf.
  void _explode() {
    final id = _open?.id;
    if (id == null) return;
    final next = _inside * _route.clamp(0.0, 1.0);
    if (next == _lastExplode) return;
    _lastExplode = next;
    _explodes[id]?['inside']!(next);
  }

  /// Whether the open toy is wrapped as a present now: its labels hide meanwhile.
  bool Function()? wrapped;

  /// Called as the route starts to leave the open page, by a back button, the system's back or a
  /// swipe: the page aims the name and price at its header as it shows then.
  void Function()? onLeaving;

  /// Called when the page opens, changes route progress, or finishes closing.
  VoidCallback? onSceneState;

  void turnStart() {
    tour.pause();
    _dragFrom = _models.poseOf(_turn)?['rotateY'] ?? 0;
    _dragPx = 0;
  }

  void turnBy(double px) {
    _dragPx += px;
    _product['drag']!(_dragFrom - _dragPx * turnPerPx);
  }

  void turnEnd(double pxPerSecond) =>
      _product['release']!(-pxPerSecond * turnPerPx);

  /// Toy [id] turns to show its feature [index], and that feature's label stands out.
  void showFeature(String id, int index) {
    final toy = _open;
    final model = _toyOf(id);
    if (toy == null || toy.id != id || model == null) return;
    final spot = _spotOf(model, toy.features[index].label);
    if (spot == null) return;
    tour.pause();
    // In the toy's own space, before any turn: the spot faces the camera, along +z, once the toy
    // turns by the spot's angle from its front, the negative way about y.
    final local = vm.Matrix4.inverted(model.root.globalTransform)
        .transformed3(_worldOf(model, spot));
    final angle = -math.atan2(local.x, local.z) * 180 / math.pi;
    final turned = _models.poseOf(_turn)?['rotateY'] ?? 0;
    final toured = _models.poseOf(_tour)?['rotateY'] ?? 0;
    final now = turned + toured;
    // The nearest turn that shows it: the angle less the toy's current turn, the short way.
    final wanted = angle + now;
    var to = wanted - toured;
    to = turned + ((to - turned + 180) % 360 + 360) % 360 - 180;
    _product['face']!(to);
    _labels['pick']!(index.toDouble());
  }

  /// Toy [id] stands bigger on the turntable for a larger size.
  void resize(String id, int size) {
    if (_open?.id != id) return;
    _product['size']!(sizeScales[size.clamp(0, sizeScales.length - 1)]);
  }

  /// Toy [id]'s paint fades from what it shows to [rgb].
  void repaint(String id, int rgb) {
    final model = _toyOf(id);
    final node = _paint[id];
    if (model == null || node == null) return;
    final from = _shownPaint[id] ?? _colour(model);
    final to = Color(0xFF000000 | rgb);
    _tints[id] = (from: from, to: to);
    if (reduced) {
      _writeTint(node, 1);
      return;
    }
    _paintElements.putIfAbsent(
        id,
        () => engine.element(node, const {'tint': 1}),
      )
      ..cut()
      ..run(_fadeTint, repaintMs);
  }

  final Map<String, GerakElement<Object?>> _paintElements = {};

  /// The scene writer's `tint` key: mixes a toy's paint from its last colour to its new one.
  void writeTint(Node node, double v) => _writeTint(node, v);

  void _writeTint(Node node, double v) {
    final id = node.name.substring('paint '.length);
    final tint = _tints[id];
    final model = _toyOf(id);
    if (tint == null || model == null) return;
    final colour = Color.lerp(tint.from, tint.to, v.clamp(0.0, 1.0))!;
    _shownPaint[id] = colour;
    model.paintWith(colour.toARGB32() & 0xFFFFFF);
  }

  Color _colour(ToyModel model) {
    final paint = model.paint.isEmpty
        ? null
        : model.paint.first.baseColorFactor;
    if (paint == null) return const Color(0xFFFFFFFF);
    return Color.fromARGB(
      255,
      (_toSrgb(paint.r) * 255).round(),
      (_toSrgb(paint.g) * 255).round(),
      (_toSrgb(paint.b) * 255).round(),
    );
  }

  /// Puts the turntable where the page shows its toy: in its window, as far from the camera as
  /// makes a toy and its turntable fill about three quarters of the window's height.
  void _placeAnchor() {
    final view = _view();
    final window = layout?.window;
    if (view == null || window == null || view.size.isEmpty) return;
    final lens = lensOf(view.camera);
    final stage = Stage3d(view.size.width, view.size.height);
    final perPxAt1 = viewSize3d(lens, stage, 1).unitsPerPx;
    final depth = (1.55 / (0.74 * window.height) / perPxAt1).clamp(2.5, 8.0);
    final perPx = perPxAt1 * depth;
    // The toy's base sits about half a toy's height below the window's middle.
    final base = unproject3d(
      (x: window.center.dx, y: window.center.dy + 0.62 / perPx),
      lens,
      stage,
      depth,
    );
    anchor.localTransform = vm.Matrix4.translationValues(
      base.x,
      base.y,
      base.z,
    );
  }

  void _ensureSpots(Toy toy, ToyModel model) {
    if (identical(_spotsToy, toy) && identical(_spotsModel, model)) return;
    _spotsToy = toy;
    _spotsModel = model;
    final resolved = <({int i, Hotspot spot, Node part, double width})>[];
    for (var i = 0; i < labelCount && i < toy.features.length; i++) {
      final label = toy.features[i].label;
      final spot = _spotOf(model, label);
      if (spot == null) continue;
      final part = model.parts[spot.part];
      if (part == null) continue;
      resolved.add((i: i, spot: spot, part: part, width: chipWidth(label)));
    }
    _resolvedSpots = resolved;
  }

  /// Moves each label's spot to where its feature shows, and how much it faces the camera. A label
  /// whose chip would cover one lower down stands on a longer stem.
  void _placeSpots() {
    _turntableTurn.localTransform = _turn.localTransform.clone();
    final toy = _open;
    final view = _view();
    if (toy == null || view == null) return;
    final model = _toyOf(toy.id);
    if (model == null) return;
    // While the toy is wrapped as a present and flown into the sack, or below route 0.82 during
    // open/close, all feature labels are hidden: zero them once and skip 3D projection after.
    final shownByRoute = wrapped?.call() == true
        ? 0.0
        : _smooth(((_route - 0.82) / 0.18).clamp(0.0, 1.0));
    if (shownByRoute <= 0) {
      if (_spotsHidden) return;
      _ensureSpots(toy, model);
      for (final entry in _resolvedSpots) {
        final last = _lastSpots[entry.i];
        if (last != null && last.shown == 0) continue;
        final dx = last?.dx ?? 0;
        final dy = last?.dy ?? 0;
        final lift = last?.lift ?? 0;
        _lastSpots[entry.i] = (dx: dx, dy: dy, shown: 0, lift: lift);
        _labels['spot']!(dx, dy, 0.0, entry.i.toDouble(), lift);
      }
      _spotsHidden = true;
      return;
    }
    _spotsHidden = false;
    _ensureSpots(toy, model);
    final eye = view.camera.position;
    final centre = model.root.globalTransform.transformed3(
      vm.Vector3(0, 0.5, 0),
    );
    final placed = <({int i, Offset at, double shown, double width})>[];
    for (final entry in _resolvedSpots) {
      final world = entry.part.globalTransform.transformed3(entry.spot.at);
      final at = _project(world);
      if (at == null) continue;
      final out = (world - centre)..y = 0;
      final toEye = (eye - centre)..y = 0;
      final facing = out.length < 1e-6
          ? 1.0
          : out.normalized().dot(toEye.normalized());
      final shown = ((facing + 0.3) / 0.5).clamp(0.0, 1.0) * shownByRoute;
      placed.add((i: entry.i, at: at, shown: shown, width: entry.width));
    }
    // From the lowest up, each chip clears the chips below it that show.
    placed.sort((a, b) => b.at.dy.compareTo(a.at.dy));
    final chips = <Rect>[];
    for (final p in placed) {
      var lift = 0.0;
      Rect chipAt(double lift) => Rect.fromCenter(
        center: p.at.translate(0, -labelChipAbove - lift),
        width: p.width + 6,
        height: labelChipHeight + 6,
      );
      for (final other in chips) {
        final chip = chipAt(lift);
        if (chip.overlaps(other)) lift += chip.bottom - other.top;
      }
      if (p.shown > 0.05) chips.add(chipAt(lift));
      final dx = p.at.dx;
      final dy = p.at.dy - lift;
      final last = _lastSpots[p.i];
      if (last != null &&
          (dx - last.dx).abs() < 0.1 &&
          (dy - last.dy).abs() < 0.1 &&
          (p.shown - last.shown).abs() < 0.01 &&
          (lift - last.lift).abs() < 0.1) {
        continue;
      }
      _lastSpots[p.i] = (dx: dx, dy: dy, shown: p.shown, lift: lift);
      _labels['spot']!(dx, dy, p.shown, p.i.toDouble(), lift);
    }
  }

  Hotspot? _spotOf(ToyModel model, String label) {
    for (final hotspot in model.hotspots) {
      if (hotspot.label == label) return hotspot;
    }
    return null;
  }

  vm.Vector3 _worldOf(ToyModel model, Hotspot spot) =>
      model.parts[spot.part]!.globalTransform.transformed3(spot.at);

  void dispose() {
    _stopSpots?.call();
    _stopSpots = null;
    tour.dispose();
    flight.dispose();
    showing.dispose();
    for (final node in [
      panel,
      topBar,
      masthead,
      sheet,
      back,
      headerName,
      headerPrice,
      headerSubtitle,
      flyerName,
      flyerPrice,
      dotsFlight,
      dim,
      snow,
      ...labels,
      ..._spots,
    ]) {
      node.dispose();
    }
  }
}

double _smooth(double u) => u * u * (3 - 2 * u);

double _toSrgb(double linear) => linear <= 0.0031308
    ? linear * 12.92
    : 1.055 * math.pow(linear, 1 / 2.4) - 0.055;

/// Fades a paint's `tint` from 0 to 1 over [ms] ms.
final _fadeTint = Move<double>((t, _, ms, _) {
  if (t >= ms + 1) return null;
  final u = (t / ms).clamp(0.0, 1.0);
  return {'tint': u * u * (3 - 2 * u)};
}, name: 'fade tint');

/// Writes to [_models] but never takes a node out of the scene: the tour's timeline builds its
/// engine again when it seeks back, and its node holds the toy. A node it lets go of goes back to
/// the tour's start instead.
final class _KeepWriter extends Writer<Node> {
  final SceneWriter _models;
  final Node? mirror;
  _KeepWriter(this._models, {this.mirror});

  @override
  void write(Node node, Pose pose) {
    _models.write(node, pose);
    if (mirror case final other?) _models.write(other, pose);
  }

  @override
  void cut(Node node) {
    _models.cut(node);
    if (mirror case final other?) _models.cut(other);
  }

  // A seek back builds the tour again, which writes nothing at its start: the timeline lets go of
  // the node it wrote. The node stays in the scene, and goes back to where the tour starts, so a
  // tour that stopped part way leaves no turn behind it.
  @override
  void detach(Node node, {bool keep = false}) {
    _models.write(node, const {'rotateY': 0.0});
    if (mirror case final other?) _models.write(other, const {'rotateY': 0.0});
  }

  @override
  void flush() => _models.flush();
}

/// A second writer for the scene's nodes, beside its `SceneWriter`: it tells its listeners when
/// a part of the toy it watches was written, so the Inside section's blueprint draws the very
/// poses the 3D toy shows.
final class BlueprintWriter extends Writer<Node> with ChangeNotifier {
  ToyModel? _toy;
  final Set<Node> _parts = {};
  bool _dirty = false;
  bool _disposed = false;

  @override
  bool get disposed => _disposed;

  /// The toy whose parts it watches, or null.
  ToyModel? get toy => _toy;

  void watch(ToyModel? toy) {
    if (_disposed) return;
    _toy = toy;
    _parts
      ..clear()
      ..addAll(toy?.parts.values ?? const []);
    // Their wrappers, which the parts pull apart by.
    for (final part in [..._parts]) {
      final parent = part.parent;
      if (parent != null && parent.name.startsWith('explode ')) {
        _parts.add(parent);
      }
    }
    _dirty = true;
    flush();
  }

  @override
  void write(Node node, Pose pose) {
    if (_disposed) return;
    if (_parts.contains(node)) _dirty = true;
  }

  @override
  void detach(Node node, {bool keep = false}) {}

  @override
  void flush() {
    if (_disposed || !_dirty) return;
    _dirty = false;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _toy = null;
    _parts.clear();
    _dirty = false;
    super.dispose();
  }
}
