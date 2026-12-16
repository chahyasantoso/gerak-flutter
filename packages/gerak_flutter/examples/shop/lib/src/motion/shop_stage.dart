import 'dart:math' as math;

import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../domain/catalogue.dart';
import '../domain/shop_effect.dart';
import '../models/materials.dart';
import '../models/toy_model.dart';
import '../models/shop_models.dart';
import 'festive_lights.dart';
import 'shelf_layout.dart';
import 'shop_front.dart';
import 'shop_motion.dart';
import 'sky.dart';

/// Something in the night sky, drawn on the sky's canvas; each one is its own node.
sealed class SkyThing {}

/// A snowflake.
final class Flake extends SkyThing {}

/// Santa's sleigh and reindeer.
final class Sleigh extends SkyThing {}

/// A star or snowflake thrown from a picked toy, drawn on the canvas; each one is its own node.
final class Sparkle {
  /// Which of the sparkle colours it has.
  final int tint;
  Sparkle(this.tint);
}

/// Where the shelf's camera is and the size of the view it draws into, for projecting toys onto
/// the screen.
typedef ShelfView = ({Camera camera, Size size});

/// Plays the shop's effects with one gerak engine that moves three kinds of node: [GerakNode]s
/// (the sign's letters and the list's cards) through a [WidgetWriter], [Sparkle]s through a
/// [CanvasWriter], and flutter_scene [Node]s (the shelf and its toys) through a [SceneWriter].
/// `routeWriters` sends each node to its writer, so all of them move on one clock.
///
/// The shelf's nodes exist from the start, so the motion runs even where the 3D view cannot
/// start (as in a plain `flutter test`); [load] builds the meshes and the [scene] to draw them.
final class ShopStage extends ChangeNotifier implements ShopMotion {
  final FrameClock _clock;
  final bool reduced;
  final Future<void> Function() _initialize;
  final Scene Function() _newScene;
  final Future<ShopModels> Function() _loadModels;
  final double Function() _random;

  final WidgetWriter _widgets = WidgetWriter();
  final SceneWriter _models = SceneWriter(custom: const {'glow': writeGlow});

  /// The sparks, for the stage's canvas.
  final CanvasWriter<Sparkle> sparkles;

  /// The snow and the sleigh, for the sky's canvas, in the sky's own space (see `sky.dart`).
  final CanvasWriter<SkyThing> sky;

  /// The Santa hat on the sign's first letter.
  final GerakNode hat = GerakNode(name: 'hat');
  late final Engine<Object> engine;

  /// The sign's letters, each with its own node.
  final TextSplit sign = splitText(signText, name: 'sign');

  /// The round shelf, turned by the motion; each toy's slot node is a child of it.
  final Node shelf = Node(name: 'shelf');
  final Map<String, Node> _slots = {};
  final Map<String, ToyModel> _toys = {};
  late final MotionInputs _front;
  MotionInputs? _lights;

  Scene? _scene;
  Object? _loadError;
  ShelfView? _view;

  final Map<String, _Card> _cards = {};
  final Set<String> _entered = {};
  int _batch = 0;
  bool _batchQueued = false;
  List<String> _shown = [for (final toy in catalogue) toy.id];

  PageController? _carousel;
  Drag? _shelfDrag;

  ShopStage({
    FrameClock? clock,
    required CanvasDraw<Sparkle> drawSparkle,
    required CanvasDraw<SkyThing> drawSky,
    this.reduced = false,
    Future<void> Function()? initialize,
    Scene Function()? newScene,
    Future<ShopModels> Function()? models,
    double seed = 2026,
  }) : _clock = clock ?? FrameClock(),
       _loadModels = models ?? loadShopModels,
       _initialize = initialize ?? Scene.initializeStaticResources,
       _newScene = newScene ?? Scene.new,
       _random = seeded(seed),
       sparkles = CanvasWriter<Sparkle>(draw: drawSparkle),
       sky = CanvasWriter<SkyThing>(draw: drawSky) {
    engine = createEngine(
      clock: _clock,
      writer: routeWriters<GerakNode, Object>(
        _widgets,
        routeWriters<Sparkle, Object>(
          sparkles,
          routeWriters<SkyThing, Node>(sky, _models),
        ),
      ),
    );
    for (final (i, toy) in catalogue.indexed) {
      final slot = slotOf(i);
      final node = Node(name: 'toy ${toy.id}')
        ..position = vm.Vector3(slot.x, 0, slot.z)
        ..rotation = turnAbout(vm.Vector3(0, 1, 0), slot.rotateY);
      _slots[toy.id] = node;
      shelf.add(node);
    }
    final letters = sign.nodes;
    _front = shopFrontWith<Object>(
      motionScene(engine, (name, _) {
        if (name == 'shelf') return shelf;
        if (name == 'hat') return hat;
        if (name.startsWith('toy ')) return _slots[name.substring(4)]!;
        if (name.startsWith('sign ')) return letters[int.parse(name.substring(5))];
        throw ArgumentError('shop stage: no node named "$name"');
      }),
      calm: reduced,
    );
    skyWith<Object>(
      motionScene(engine, (name, _) => name == 'sleigh' ? Sleigh() : Flake()),
      calm: reduced,
    );
  }

  /// The 3D scene once [load] has built it; null before, or when the 3D view could not start.
  Scene? get scene => _scene;
  bool get loaded => _scene != null;

  /// Why the 3D view could not start, or null.
  Object? get loadError => _loadError;

  /// Readies flutter_scene and loads the Christmas shelf and the toys. Without Flutter GPU it
  /// records [loadError] and the shop runs without its 3D view.
  Future<void> load() async {
    if (_scene != null || _loadError != null) return;
    try {
      await _initialize();
      final models = await _loadModels();
      final model = models.shelf;
      shelf.add(model.root);
      for (final toy in catalogue) {
        final toyModel = models.toys[toy.id]!;
        _toys[toy.id] = toyModel;
        _slots[toy.id]!.add(toyModel.root);
      }
      _scene = _newScene()..add(shelf);
      _lights = festiveLightsWith<Object>(
        motionScene(engine, (name, _) {
          if (name == 'star') return model.star;
          if (name.startsWith('bulbs ')) {
            return model.bulbs[int.parse(name.substring(6))];
          }
          throw ArgumentError('shop stage: no light named "$name"');
        }),
        calm: reduced,
      );
    } catch (error) {
      _loadError = error;
    }
    notifyListeners();
  }

  /// The shelf view tells the stage where its camera is and how big it is.
  set view(ShelfView? view) => _view = view;

  /// Where toy [id]'s middle shows in the shelf view, in its px, or null when it is out of sight
  /// or there is no view yet.
  Offset? screenPointOf(String id, {double height = 0.5}) {
    final view = _view;
    final slot = _slots[id];
    if (view == null || slot == null || view.size.isEmpty) return null;
    final world = slot.globalTransform.transformed3(vm.Vector3(0, height, 0));
    final projected = project3d(
      Point3d(world.x, world.y, world.z),
      lensOf(view.camera),
      Stage3d(view.size.width, view.size.height),
    );
    return projected.visible ? Offset(projected.x, projected.y) : null;
  }

  /// The id of the shown toy drawn nearest [tap] in the shelf view, within [reach] px, or null.
  String? toyAt(Offset tap, {double reach = 90}) {
    String? best;
    var nearest = reach;
    for (final id in _shown) {
      final at = screenPointOf(id);
      if (at == null) continue;
      final distance = (at - tap).distance;
      if (distance < nearest) {
        nearest = distance;
        best = id;
      }
    }
    return best;
  }

  @override
  void play(ShopEffect effect) {
    switch (effect) {
      case Unchanged():
        return;
      case Opened(:final shown):
        _shown = [for (final toy in shown) toy.id];
        _front['open']!();
      case Filtered(:final shown, :final was, :final focus):
        _shown = [for (final toy in shown) toy.id];
        final filter = shown.length == catalogue.length
            ? -1.0
            : shown.first.category.index.toDouble();
        _front['filter']!(filter);
        // Cards the filter hid spring in again when it shows them.
        _entered.removeAll([
          for (final toy in was)
            if (!_shown.contains(toy.id)) toy.id,
        ]);
        // The list rebuilds with the new cards right after this, when the controller tells its
        // listeners: relayout measures each card now and lets it glide to where it is laid out
        // next. The list goes back to its top, or to the picked toy if the filter still shows it.
        relayout(
          [for (final card in _cards.values) card.element],
          () => _scrollTo(focus == null ? 0 : _shown.indexOf(focus), jump: true),
          stiffness: 230,
          damping: 25,
        );
      case Picked(:final id):
        final index = catalogue.indexWhere((toy) => toy.id == id);
        _front['pick']!(index.toDouble());
        _lights?['cheer']!();
        _burst(id);
        _bringIntoView(id);
    }
  }

  /// Throws a handful of sparks from above toy [id].
  void _burst(String id) {
    if (reduced) return;
    final at = screenPointOf(id, height: 1.0);
    if (at == null) return;
    for (var i = 0; i < 12; i++) {
      final angle = -math.pi / 2 + (_random() - 0.5) * math.pi * 1.4;
      final speed = 180 + _random() * 260;
      engine
          .element(Sparkle(i % 4), {
            'x': at.dx,
            'y': at.dy,
            'rotate': _random() * 90,
            'scale': 0.6 + _random() * 0.7,
            'opacity': 1,
          })
          .removeWith(
            throwOut,
            ThrowOutParams(
              vx: math.cos(angle) * speed,
              vy: math.sin(angle) * speed,
              gravity: 700,
              spin: (_random() - 0.5) * 540,
              ms: 900,
            ),
          );
    }
  }

  /// The carousel the shelf follows: its scroll turns the shelf, one card a toy. Returns the
  /// scroll value; hand it to [unfollow] when the carousel goes.
  ScrollValue follow(PageController carousel) {
    _carousel = carousel;
    final scroll = scrollValue(engine, carousel);
    _watches[scroll] = engine.watch(
      scroll.value,
      (share) => _front['scroll']!(share),
    );
    return scroll;
  }

  final Map<ScrollValue, void Function()> _watches = {};

  void unfollow(ScrollValue scroll) {
    _watches.remove(scroll)?.call();
    scroll.stop();
    _shelfDrag?.cancel();
    _carousel = null;
  }

  /// A drag across the shelf drags the carousel, so the shelf turns under the finger and snaps to
  /// a toy as the carousel does. [scale] turns the shelf's px into the carousel's.
  void dragShelfStart(DragStartDetails details) {
    final carousel = _carousel;
    if (carousel == null || !carousel.hasClients) return;
    _shelfDrag?.cancel();
    _shelfDrag = carousel.position.drag(details, () => _shelfDrag = null);
  }

  void dragShelf(DragUpdateDetails details, {double scale = 1}) =>
      _shelfDrag?.update(
        DragUpdateDetails(
          globalPosition: details.globalPosition,
          localPosition: details.localPosition,
          delta: details.delta * scale,
          primaryDelta: (details.primaryDelta ?? details.delta.dx) * scale,
          sourceTimeStamp: details.sourceTimeStamp,
        ),
      );

  void dragShelfEnd(DragEndDetails details, {double scale = 1}) => _shelfDrag
      ?.end(
        DragEndDetails(
          velocity: Velocity(
            pixelsPerSecond: details.velocity.pixelsPerSecond * scale,
          ),
          primaryVelocity: (details.primaryVelocity ?? 0) * scale,
        ),
      );

  /// Brings toy [id]'s card to the middle of the carousel, which turns the shelf to it.
  void _bringIntoView(String id) => _scrollTo(_shown.indexOf(id));

  /// Brings card [index] of the shown toys to the middle of the carousel. With [jump] it gets there
  /// at once, as when the filter changes and the cards glide by themselves.
  void _scrollTo(int index, {bool jump = false}) {
    final carousel = _carousel;
    if (carousel == null || !carousel.hasClients || index < 0) return;
    if (jump || reduced) {
      // On a filter change the carousel has not laid out its new cards yet; its next layout
      // clamps the page to the new count.
      carousel.jumpToPage(index);
    } else {
      carousel.animateToPage(
        index,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  /// The node for toy [id]'s card, made now. A card the list has not shown yet springs in, cards
  /// built in the same frame one after another.
  GerakNode attachCard(String id) {
    final known = _cards[id];
    if (known != null) {
      known.users++;
      return known.node;
    }
    final node = GerakNode(name: 'card $id');
    final GerakElement<Object> element;
    if (!reduced && _entered.add(id)) {
      element = engine.element(node, const {'y': 48, 'opacity': 0})
        ..run(
          springTo,
          const SpringToParams(
            to: {'y': 0, 'opacity': 1},
            stiffness: 240,
            damping: 22,
          ),
          at: _clock.now() + 200 + _nextInBatch() * 70,
        );
    } else {
      _entered.add(id);
      element = engine.element(node, const {'y': 0, 'opacity': 1});
    }
    _cards[id] = _Card(node, element);
    return node;
  }

  /// Toy [id]'s card is gone from the list, and its element goes too.
  void detachCard(String id) {
    final card = _cards[id];
    if (card == null || --card.users > 0) return;
    _cards.remove(id);
    card.element.remove();
  }

  int _nextInBatch() {
    if (!_batchQueued) {
      _batchQueued = true;
      _batch = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) => _batchQueued = false);
    }
    return _batch++;
  }

  @override
  void dispose() {
    // Stop the clock first, so an engine stopped mid-motion writes nothing to a disposed writer.
    _clock.stop();
    _shelfDrag?.cancel();
    for (final stop in _watches.values) {
      stop();
    }
    _watches.clear();
    _widgets.dispose();
    sparkles.dispose();
    sky.dispose();
    hat.dispose();
    _models.dispose();
    sign.dispose();
    for (final card in _cards.values) {
      card.node.dispose();
    }
    super.dispose();
  }
}

final class _Card {
  final GerakNode node;
  final GerakElement<Object> element;
  int users = 1;
  _Card(this.node, this.element);
}

/// How strongly each material shone as it was made, before [writeGlow] first changed it.
final Expando<double> _madeGlow = Expando('glow as made');

/// The scene writer's `glow` key: makes every material of [node] and below shine [value] times as
/// strongly as it was made to (1 = as made, 0 = dark).
void writeGlow(Node node, double value) {
  final stack = [node];
  while (stack.isNotEmpty) {
    final next = stack.removeLast();
    for (final primitive in next.mesh?.primitives ?? const <MeshPrimitive>[]) {
      final material = primitive.material;
      if (material is PhysicallyBasedMaterial) {
        final made = _madeGlow[material] ??= material.emissiveStrength;
        material.emissiveStrength = made * math.max(0, value);
      }
    }
    stack.addAll(next.children);
  }
}
