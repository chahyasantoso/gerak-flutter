import 'dart:math' as math;
import 'dart:ui' as ui;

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
import '../models/joined.dart';
import '../models/materials.dart';
import '../models/shelf_model.dart';
import '../models/toy_model.dart';
import '../models/shop_models.dart';
import '../ui/look.dart';
import '../ui/present_layer.dart' show twinCamera;
import '../ui/stage_view.dart' show shelfCamera;
import 'checkout_motion.dart' show stepCalmMs, stepMs;
import 'checkout_stage.dart';
import 'digger_dig.dart';
import 'festive_lights.dart';
import 'idle.dart' show idleFadeMs;
import 'melt.dart';
import 'order_stage.dart';
import 'page_turn.dart' as page_turn;
import 'present_stage.dart';
import 'product_stage.dart';
import 'sack_stage.dart';
import 'rings_hop.dart';
import 'robot_march.dart';
import 'shelf_layout.dart';
import 'shop_front.dart';
import 'shop_motion.dart';
import 'sky.dart';
import 'specks.dart';
import 'sprites.dart';
import 'top_spin.dart';
import 'train_run.dart';

/// Something far off in the sky, drawn on the sky's canvas behind the 3D view; each one is its own
/// node.
sealed class SkyThing {}

/// Santa's sleigh and reindeer.
final class Sleigh extends SkyThing {}

/// A shooting star, its tail behind it.
final class ShootingStar extends SkyThing {}

/// Where the shelf view shows a point of the 3D scene, and how many px a scene unit is there.
typedef _ScenePlace = ({Offset at, double unitPx});

/// Where the shelf's camera is and the size of the view it draws into, for projecting toys onto
/// the screen.
typedef ShelfView = ({Camera camera, Size size});

/// Draws one node at its pose, as [CanvasDraw] does, in the night look or the snowy day's.
typedef LookDraw<N> = void Function(
  Canvas canvas,
  N node,
  Pose pose,
  bool night,
);

/// A picture of the whole screen, and the screen's size in logical px.
typedef ScreenShot = ({ui.Image picture, Size size});

/// A picture of the whole screen in the look it had, melting off the screen (see `melt.dart`).
final class MeltSheet {
  final ui.Image picture;

  /// The screen's size in logical px, when the picture was taken.
  final Size size;

  MeltSheet(this.picture, this.size);
}

/// How much brighter the 3D shelf is by day than at night, as the scene's exposure.
const dayExposure = 1.15;

/// How strongly the tree's lights shine by day, times their night glow.
const dayGlow = 0.6;

/// Plays the shop's effects with one gerak engine that moves these kinds of node: [GerakNode]s
/// (the sign's letters and the list's cards) through a [WidgetWriter]; [MeltSheet]s and
/// [SkyThing]s through [CanvasWriter]s; the [Snow] and the [Spark]s through
/// [SpriteWriter]s; and flutter_scene [Node]s (the shelf and its toys) through a [SceneWriter], with
/// the [Speck]s among them through a [SceneSpriteWriter]. `routeWriters` sends each node to its
/// writer, so all of them move on one clock.
///
/// It also keeps the look, night or snowy day: the canvases draw in it, the 3D shelf is brighter by
/// day, and a change melts the old look off the screen (see [LookChanged]).
///
/// The shelf's nodes exist from the start, so the motion runs even where the 3D view cannot
/// start (as in a plain `flutter test`); [load] builds the meshes and the [scene] to draw them.
final class ShopStage extends ChangeNotifier implements ShopMotion {
  final FrameClock _clock;
  final bool reduced;
  final bool _useDefaultInit;
  final bool _pauseHiddenScenes;
  final Future<void> Function() _initialize;
  final Scene Function() _newScene;
  final Future<ShopModels> Function(void Function() loadedOne) _loadModels;
  final Future<TextureSource> Function(ui.Image sheet) _loadSprites;

  /// How many of the [shopModelCount] 3D models are in: the loading page lights a bulb for each.
  final ValueNotifier<int> loadedModels = ValueNotifier(0);

  /// Scene ticking/pacing gates so hidden 3D views sleep or throttle cleanly.
  final ValueNotifier<bool> shelfTicking = ValueNotifier(true);
  final ValueNotifier<double?> shelfMaxFps = ValueNotifier(null);

  /// Whether the loading page, which is opaque and has the same sky on it, covers the shop front.
  final ValueNotifier<bool> loadingCovered = ValueNotifier(false);
  bool _refreshShelfOnce = false;
  final double Function() _random;

  final WidgetWriter _widgets = WidgetWriter();
  late final SceneWriter _models = SceneWriter(
    custom: {
      'glow': _writeGlow,
      'tint': (node, v) => product.writeTint(node, v),
    },
  );
  final BlueprintWriter _blueprint = BlueprintWriter();

  /// Draws the shelf's and each toy's unmoved pieces as one.
  final JoinWriter _joins = JoinWriter();

  /// The product page's side of the stage: the toy's hop to the turntable and the page's motion.
  late final ProductStage product;

  /// The app-wide sack badge state shared by the shop front and product page buttons.
  late final SackBadge sack;

  /// A toy wrapped as a present and flown into the sack.
  late final PresentStage present;

  final LookDraw<OrderThing> _drawOrder;
  SackSheetStage? _activeSack;
  CheckoutStage? _activeCheckout;
  SackLayout? _sackLayout;
  CheckoutLayout? _checkoutLayout;

  /// The right end of the sack's subtotal line, in global px, for the next checkout total flight.
  Offset? checkoutFrom;

  /// The currently open (or closing) route-scoped sack sheet stage, if any.
  SackSheetStage? get activeSack => _activeSack;

  /// The currently open (or closing) route-scoped checkout stage (owning its [OrderStage]), if any.
  CheckoutStage? get activeCheckout => _activeCheckout;

  set sackLayout(SackLayout? value) {
    _sackLayout = value;
    _activeSack?.layout = value;
  }

  set checkoutLayout(CheckoutLayout? value) {
    _checkoutLayout = value;
    _activeCheckout?.layout = value;
  }

  /// The carousel's page in the middle, counted from [carouselBase], for the cards to show which
  /// one is there.
  final ValueNotifier<int> centre = ValueNotifier(0);

  /// The pictures the snow, the sparks and the specks are drawn with.
  final SpriteSheet _sprites;

  /// The sparks, for the stage's canvas over the 3D view.
  late final SpriteWriter<Spark> sparks;

  /// The specks, in the 3D scene among the toys.
  late final SceneSpriteWriter<Speck> _specks = SceneSpriteWriter<Speck>(
    columns: SpriteSheet.columns,
    rows: SpriteSheet.rows,
    cell: (speck, _) => SpriteSheet.cellOf(speck.sprite, night: _night),
    size: (speck) => speck.size,
    from: (speck) => speck.start(),
  );

  /// The falling snow, for the canvas over the 3D view, in the sky's own space (see `sky.dart`).
  late final SpriteWriter<FlakeWay> snow;
  late final SnowWriter _snow;

  /// The sleigh and the shooting stars, for the sky's canvas behind the 3D view, in the same space.
  late final CanvasWriter<SkyThing> sky;

  /// The old look melting off the screen, for a canvas over the whole screen.
  final CanvasWriter<MeltSheet> melt;
  late final _SheetWriter _sheets = _SheetWriter(melt);
  late final MotionInputs _melt;

  /// Whether the old look is still melting off the screen: the look's button waits meanwhile, as
  /// each change takes a picture of the whole screen.
  final ValueNotifier<bool> lookMelting = ValueNotifier(false);
  void Function()? _cancelMelted;
  // The sheet the melt's next node is, and the one melting last.
  MeltSheet? _nextSheet;
  bool _night;

  /// Takes a picture of the whole screen as it is now, or null when it cannot; the app sets it.
  /// Without one a change of look is at once.
  ScreenShot? Function()? snapshot;

  // The glow the lights' motion wrote last on each node, before the look's own share of it.
  final Map<Node, double> _glows = {};

  /// The Santa hat on the masthead's first letter.
  final GerakNode hat = GerakNode(name: 'hat');

  /// The line under the chosen topic in the panel's index, which springs from one topic to the
  /// next: its `x`, and its `scaleX` times [indexLineWidth].
  final GerakNode indexLine = GerakNode(name: 'index line');
  GerakElement<Object?>? _indexLine;

  // The carousel's page as a value, counted from [carouselBase]: the toy pages' drift and fade
  // run on it.
  late final Value _pageAt;

  /// The app-level gerak stage owning the main engine and cached pausable times.
  late final GerakStage gerakStage;

  /// The main gerak engine owned by [gerakStage].
  Engine<Object?> get engine => gerakStage.engine;

  /// The sign's letters, each with its own node.
  final TextSplit sign = splitText(signText, name: 'sign');

  /// The round shelf, turned by the motion; each toy's slot node is a child of it.
  final Node shelf = Node(name: 'shelf');
  final Map<String, Node> _slots = {};

  /// Each toy's own place, in its slot, which its model stands in. The shop front moves the slot
  /// (a topic chip sinks it), and the product page this place, so neither fights the other.
  final Map<String, Node> _shelved = {};
  final Map<String, ToyModel> _toys = {};
  late final MotionInputs _front;
  MotionInputs? _lights;
  ShelfModel? _shelfModel;

  /// Each toy's own move, by toy id, once the models are loaded.
  final Map<String, MotionInputs> _moves = {};

  /// The toy idling at the front of the shelf, if any; the shop idles its toy once it has opened.
  String? _idling;
  bool _opened = false;

  Scene? _scene;
  Object? _loadError;
  ShelfView? _view;
  Lens3d? _cachedLens;
  Stage3d? _cachedStage3d;

  final Map<String, _Card> _cards = {};
  // Cards made before this clock time spring in: the first ones, and those a filter brings.
  double _entryUntil = double.infinity;
  int _batch = 0;
  bool _batchQueued = false;
  List<String> _shown = [for (final toy in catalogue) toy.id];

  PageController? _carousel;
  Drag? _shelfDrag;
  // The carousel's page, counted from [carouselBase].
  double _page = 0;
  // A page the carousel is about to jump to; its scroll is not followed until it gets there.
  int? _goingTo;

  ShopStage({
    FrameClock? clock,
    required SpriteSheet Function() drawSprites,
    required void Function(
      Canvas canvas,
      SkyThing thing,
      Pose pose,
      bool night, {
      double opacity,
    })
    drawSky,
    required this._drawOrder,
    required CanvasDraw<MeltSheet> drawMelt,
    this.reduced = false,
    this._night = true,
    Future<void> Function()? initialize,
    Scene Function()? newScene,
    bool? pauseHiddenScenes,
    Future<ShopModels> Function(void Function() loadedOne)? models,
    Future<TextureSource> Function(ui.Image sheet)? sprites,
    double seed = 2026,
  }) : _clock = clock ?? FrameClock(),
       _useDefaultInit = initialize == null,
       _pauseHiddenScenes = pauseHiddenScenes ?? (newScene == null),
       _loadModels =
           models ?? ((loadedOne) => loadShopModels(loadedOne: loadedOne)),
       _loadSprites = sprites ?? Texture2D.fromImage,
       _initialize =
           initialize ?? (() => Scene.preload(physicalMaterials: false)),
       _newScene = newScene ?? Scene.new,
       _random = seeded(seed),
       _sprites = drawSprites(),
       melt = CanvasWriter<MeltSheet>(draw: drawMelt) {
    sparks = _spritesOf((spark) => spark.sprite);
    snow = _spritesOf((_) => ShopSprite.skyFlake);
    _snow = SnowWriter(snow, opacity: () => product.snow.opacity);
    sky = CanvasWriter<SkyThing>(
      selfFade: true,
      draw: (canvas, thing, pose) =>
          drawSky(canvas, thing, pose, _night, opacity: product.snow.opacity),
    );
    gerakStage = GerakStage(
      clock: _clock,
      writer: routeWriters<GerakNode, Object>(
        _widgets,
        routeWriters<MeltSheet, Object>(
          _sheets,
          routeWriters<Snow, Object>(
            _snow,
            routeWriters<SkyThing, Object>(
              sky,
              routeWriters<Spark, Object>(
                sparks,
                routeWriters<Node, Speck>(
                  // The blueprint of a product page's toy draws the very poses the 3D toy shows.
                  composeWriters<Node>([_models, _blueprint, _joins]),
                  // After the toys, as a speck starts from where one is.
                  _specks,
                ),
              ),
            ),
          ),
        ),
      ),
      policy: reduced ? MotionPolicy.reduced : MotionPolicy.full,
    );
    for (final (i, toy) in catalogue.indexed) {
      final slot = slotOf(i);
      final node = Node(name: 'toy ${toy.id}')
        ..position = vm.Vector3(slot.x, 0, slot.z)
        ..rotation = turnAbout(vm.Vector3(0, 1, 0), slot.rotateY);
      final place = Node(name: 'shelved ${toy.id}');
      _slots[toy.id] = node;
      _shelved[toy.id] = place;
      shelf.add(node..add(place));
    }
    product = ProductStage(
      engine: engine,
      models: _models,
      clock: _clock,
      blueprint: _blueprint,
      reduced: reduced,
      toyOf: (id) => _toys[id],
      slotOf: (id) => _shelved[id]!,
      project: _projectPoint,
      view: () => _view,
    )..onSceneState = _updateScenePacing;
    product.snow.addListener(_onSnowFade);
    product.dim.addListener(_syncDimVeil);
    product.sink.add(shelf);
    sack = SackBadge(reduced: reduced);
    present = PresentStage(engine: engine, reduced: reduced, place: _place)
      ..onLanded = _landInSack;
    product.wrapped = () => present.flying;
    _updateScenePacing();
    _pageAt = engine.value(0);
    final letters = sign.nodes;
    _front = shopFrontWith<Object?>(
      motionScene<Object?>(engine, (name, _) {
        if (name == 'shelf') return shelf;
        if (name == 'hat') return hat;
        if (name.startsWith('toy ')) return _slots[name.substring(4)]!;
        if (name.startsWith('sign ')) {
          return letters[int.parse(name.substring(5))];
        }
        throw ArgumentError('shop stage: no node named "$name"');
      }),
      calm: reduced,
      time: ambient,
    );
    skyWith<Object?>(
      motionScene<Object?>(
        engine,
        (name, props) => switch (name) {
          'sleigh' => Sleigh(),
          'snow' => Snow(props!['flakes']! as List<FlakeWay>),
          _ when name.startsWith('shooting star') => ShootingStar(),
          _ => throw ArgumentError('shop stage: no sky node named "$name"'),
        },
      ),
      calm: reduced,
      time: skyTime,
    );
    _melt = meltWith<Object?>(
      motionScene<Object?>(
        engine,
        (name, _) =>
            _nextSheet ??
            (throw ArgumentError('shop stage: no melt sheet to melt')),
      ),
      calm: reduced,
    );
  }

  /// Whether the shop shows its night (dark mode) rather than its snowy day (light mode).
  bool get night => _night;

  /// The unified 3D scene (shelf, dim veil, and product turntable) once [load] has built it; null
  /// before, or when the 3D view could not start.
  Scene? get scene => _scene;
  bool get loaded => _scene != null;

  /// Whether the 3D scene draws the dimming veil behind the turntable (so [StageView] skips the
  /// 2D fallback veil and avoids double-dimming the sky).
  bool get has3dDimVeil => _dimVeil != null;

  Node? _dimVeil;
  UnlitMaterial? _dimMaterial;

  /// Why the 3D view could not start, or null.
  Object? get loadError => _loadError;

  /// Readies flutter_scene and loads the Christmas shelf and the toys. Without Flutter GPU it
  /// records [loadError] and the shop runs without its 3D view.
  Future<void> load() async {
    if (_scene != null || _loadError != null) return;
    try {
      await _initialize();
      final models = await _loadModels(() {
        if (loadedModels.value < shopModelCount) loadedModels.value++;
      });
      _specks.texture = await _loadSprites(_sprites.image);
      final model = models.shelf;
      shelf.add(model.root);
      for (final toy in catalogue) {
        final toyModel = models.toys[toy.id]!;
        _toys[toy.id] = toyModel;
        _shelved[toy.id]!.add(toyModel.root);
      }
      // The toys' parts get their wrappers for pulling apart before any motion writes them.
      product.attach(model, _toys);
      // Joined once every piece has its last parent, and before any motion moves it.
      for (final root in [
        model.root,
        for (final toy in _toys.values) toy.root,
      ]) {
        _joins.add(JoinedPieces.of(root));
      }
      final gift = models.present;
      final twin = models.presentTwin;
      if (gift != null && twin != null) {
        final twinScene = _newScene();
        _configureScene(twinScene);
        present.attach(
          anchor: product.anchor,
          pack: product.pack,
          model: gift,
          twin: twin,
          scene: twinScene,
        );
      }
      product.anchor.visible = product.showing.value;
      _scene = _newScene()
        ..add(product.sink)
        ..add(product.anchor)
        ..add(_specks.node);
      if (_useDefaultInit) {
        final veilMaterial = UnlitMaterial()..alphaMode = AlphaMode.blend;
        final veilNode = Node(
          name: 'dim veil',
          mesh: Mesh(PlaneGeometry(width: 1, depth: 1), veilMaterial),
        );
        _dimMaterial = veilMaterial;
        _dimVeil = veilNode;
        _scene!.add(veilNode);
      }
      _configureScene(_scene!);
      _shelfModel = model;
      _applyLook();
      if (_useDefaultInit) {
        const budget = Duration(milliseconds: 16);
        final warmCamera = _view?.camera ?? shelfCamera(const Size(412, 915));
        // Keep the turntable and veil visible during warmUp so their shader pipelines compile
        // under the loading curtain rather than on the first product page open.
        final wasShowing = product.anchor.visible;
        product.anchor.visible = true;
        _dimVeil?.visible = true;
        await _scene!.warmUp(
          [RenderView(camera: warmCamera)],
          includeOffscreen: true,
          sliceBudget: budget,
          extraNodes: [_specks.warmUpNode()],
        );
        product.anchor.visible = wasShowing;
        _syncDimVeil();
        if (present.twinScene case final twinScene?) {
          await twinScene.warmUp(
            [RenderView(camera: twinCamera())],
            includeOffscreen: true,
            sliceBudget: budget,
          );
        }
      }
      final scene = motionScene<Object?>(engine, _sceneNode);
      _lights = festiveLightsWith<Object?>(scene, calm: reduced, time: ambient);
      _moves.addAll({
        'digger': diggerDigWith<Object?>(
          scene,
          calm: reduced,
          time: idleTimeOf('digger'),
        ),
        'train': trainRunWith<Object?>(
          scene,
          calm: reduced,
          time: idleTimeOf('train'),
        ),
        'top': topSpinWith<Object?>(
          scene,
          calm: reduced,
          time: idleTimeOf('top'),
        ),
        'rings': ringsHopWith<Object?>(
          scene,
          calm: reduced,
          time: idleTimeOf('rings'),
        ),
        'robot': robotMarchWith<Object?>(
          scene,
          calm: reduced,
          time: idleTimeOf('robot'),
        ),
      });
      _idleCentre();
      loadedModels.value = shopModelCount;
    } catch (error) {
      _loadError = error;
    }
    notifyListeners();
  }

  /// The node a motion on the loaded shelf asks for by [name]: the tree, its lights and star and
  /// the presents; a toy's model root by the toy's id; a toy's part as `'<toy> <part>'`, and the
  /// nodes of its rig as `'<toy> rig <name>'`, which carry angles and are not drawn; or a speck.
  Object _sceneNode(String name, Map<String, Object?>? props) {
    if (name == 'speck') return _speck(props ?? const {});
    final model = _shelfModel!;
    if (name == 'tree') return model.tree;
    if (name == 'star') return model.star;
    if (name.startsWith('bulbs ')) {
      return model.bulbs[int.parse(name.substring(6))];
    }
    final present = model.presents[name];
    if (present != null) return present;
    final space = name.indexOf(' ');
    final toy = _toys[space < 0 ? name : name.substring(0, space)];
    if (toy != null) {
      if (space < 0) return toy.root;
      final part = name.substring(space + 1);
      if (part.startsWith('rig ')) return Node(name: name);
      final node = toy.parts[part];
      if (node != null) return node;
    }
    throw ArgumentError('shop stage: no node named "$name"');
  }

  Speck _speck(Map<String, Object?> props) {
    final from = props['from'] as String? ?? '';
    double prop(String key) => (props[key] as num?)?.toDouble() ?? 0;
    final offset = vm.Vector3(prop('dx'), prop('dy'), prop('dz'));
    final kind =
        SpeckKind.values[prop('kind')
            .round()
            .clamp(0, SpeckKind.values.length - 1)];
    return Speck(kind, () {
      final space = from.indexOf(' ');
      final node = from == 'tree'
          ? _shelfModel?.tree
          : space < 0
          ? null
          : _toys[from.substring(0, space)]?.parts[from.substring(space + 1)];
      return node?.globalTransform.transformed3(offset);
    });
  }

  /// A writer for nodes that are each a picture on the shop's sheet, in the look the shop shows.
  SpriteWriter<N> _spritesOf<N extends Object>(
    ShopSprite Function(N node) spriteOf,
  ) => SpriteWriter<N>(
    image: _sprites.image,
    imageScale: SpriteSheet.scale,
    filterQuality: FilterQuality.medium,
    sprite: (node, _) => _sprites.rectOf(spriteOf(node), night: _night),
  );

  bool get pauseHiddenScenes => _pauseHiddenScenes;

  void _landInSack({int flying = 0}) {
    sack.land(flying: flying);
    engine.cue('land');
  }

  /// Marks whether the opaque loading curtain hides the 3D views below it.
  void setLoadingCovered(bool covered) {
    if (loadingCovered.value == covered) return;
    loadingCovered.value = covered;
    _updateScenePacing();
  }

  void _configureScene(Scene s) {
    s.antiAliasingMode = AntiAliasingMode.fxaa;
    // A second frame may still be on the GPU when the next one is encoded. With one, a 3D frame
    // the GPU had not quite finished made the view show its last picture again, every other frame
    // at full size on a Poco X6, while the 2D around it moved on. Two kept every frame there.
    s.maxGpuFramesInFlight = 2;
    // A fixed size: the adaptive one stepped down on every busy moment, such as a page opening,
    // and each step back up reallocated the view's targets and skipped frames of its own.
    s.renderQuality
      ..tier = RenderQualityTier.medium
      ..adaptive = false
      ..adaptiveTiers = false;
  }

  void _updateScenePacing() {
    _paceScenes();
    // With no 3D view drawing, or while a product page is open or closing over the shelf, the
    // shelf's sway, the tree's lights and the toys' idles hold where they are, so they go on from
    // there, with no jump, once the shop front is back.
    final runAmbient = shelfTicking.value && !product.busy;
    if (runAmbient != ambient.running) {
      runAmbient ? ambient.resume() : ambient.pause();
    }
    product.holdTour(sheetOver);
    _runIdleTimes();
    _syncSkyTime();
    _syncDimVeil();
  }

  double _lastSnowOpacity = 1;

  void _onSnowFade() {
    final op = product.snow.opacity;
    if (op == _lastSnowOpacity) return;
    _lastSnowOpacity = op;
    _syncSkyTime();
    sky.redraw();
    _snow.fade();
  }

  void _syncSkyTime() {
    // The sky shows on the loading curtain and on the shop front, and fades out as a product page
    // opens; while a sheet covers the screen or the snow is fully faded, pause its loops.
    final runSky =
        loadingCovered.value || (!sheetOver && product.snow.opacity > 0.001);
    if (runSky != skyTime.running) {
      runSky ? skyTime.resume() : skyTime.pause();
    }
  }

  /// The time the tree's lights and star run on. It stops while no 3D view draws.
  late final PausableTime ambient = gerakStage.pausable('ambient');

  /// The time the 2D sky (snow, sleigh, shooting stars) runs on. It pauses while covered.
  late final PausableTime skyTime = gerakStage.pausable('sky');

  /// The time toy [id]'s idle runs on. It runs while the toy idles at the front of the shelf, or
  /// fades out of it, and a 3D view draws; else it holds, so the toys nobody sees idling give a
  /// frame no work.
  PausableTime idleTimeOf(String id) => _idleTimes[id]!;

  late final Map<String, PausableTime> _idleTimes = {
    for (final toy in catalogue)
      toy.id: gerakStage.pausable('idle ${toy.id}', running: false),
  };

  // The toy that idles at the front, and, for each toy that left the front, the clock time its
  // idle has faded out by.
  String? _idleFront;
  final Map<String, double> _idleFadesUntil = {};

  void _runIdleTimes() {
    final now = _clock.now();
    for (final MapEntry(key: id, value: time) in _idleTimes.entries) {
      final idles = id == _idleFront || now < (_idleFadesUntil[id] ?? 0);
      final run = ambient.running && idles;
      if (run != time.running) run ? time.resume() : time.pause();
    }
  }

  void _paceScenes() {
    product.anchor.visible = product.showing.value;
    if (!_pauseHiddenScenes) {
      shelfTicking.value = true;
      shelfMaxFps.value = null;
      return;
    }
    if (loadingCovered.value || (sheetOver && !_refreshShelfOnce)) {
      shelfTicking.value = false;
      return;
    }
    if (reduced) {
      shelfTicking.value = true;
      shelfMaxFps.value = 1.0;
      return;
    }
    shelfTicking.value = true;
    shelfMaxFps.value = null;
  }

  /// Whether the sack's sheet or the checkout's is over the shop: from the page's opening until it
  /// has gone.
  bool get sheetOver =>
      (_activeSack?.busy ?? false) || (_activeCheckout?.busy ?? false);

  /// Claims (or creates) the route-scoped [SackSheetStage] for an opening [SackRoute].
  SackSheetStage claimSack() {
    final existing = _activeSack;
    if (existing != null && !existing.disposed && existing.busy) {
      return existing;
    }
    existing?.dispose();
    final stage = SackSheetStage(
      clock: _clock,
      reduced: reduced,
      onSceneState: _updateScenePacing,
    )..open(layout: _sackLayout, from: sack.takeFrom());
    _activeSack = stage;
    _updateScenePacing();
    return stage;
  }

  /// Marks [stage] as no longer busy once its route has dismissed or been removed.
  void markSackGone(SackSheetStage stage) {
    if (identical(_activeSack, stage)) _activeSack = null;
    stage.gone();
    _updateScenePacing();
  }

  /// Disposes [stage] after its [SackRoute] has unmounted its widgets.
  void disposeSack(SackSheetStage stage) {
    if (identical(_activeSack, stage)) _activeSack = null;
    stage.dispose();
    _updateScenePacing();
  }

  /// Claims (or creates) the route-scoped [CheckoutStage] for an opening [CheckoutRoute].
  CheckoutStage claimCheckout() {
    final existing = _activeCheckout;
    if (existing != null && !existing.disposed && existing.busy) {
      return existing;
    }
    existing?.dispose();
    final from = checkoutFrom;
    checkoutFrom = null;
    final stage = CheckoutStage(
      clock: _clock,
      reduced: reduced,
      sprites: _sprites,
      drawOrder: _drawOrder,
      isNight: () => _night,
      onGone: _updateScenePacing,
    )..open(layout: _checkoutLayout, from: from);
    _activeCheckout = stage;
    _updateScenePacing();
    return stage;
  }

  /// Marks [stage] as no longer busy once its route has dismissed or been removed.
  void markCheckoutGone(CheckoutStage stage) {
    if (identical(_activeCheckout, stage)) _activeCheckout = null;
    stage.gone();
    _updateScenePacing();
  }

  /// Disposes [stage] (and its [OrderStage] and local engine) after [CheckoutRoute] unmounts.
  void disposeCheckout(CheckoutStage stage) {
    if (identical(_activeCheckout, stage)) _activeCheckout = null;
    stage.dispose();
    _updateScenePacing();
  }

  /// Places the 3D dimming veil behind the turntable (and in front of the sinking tree) sized to
  /// cover the full camera frustum, with the active look's backdrop colour and `product.dim`'s
  /// opacity. It runs on every frame of a sheet's slide, so it writes only what changed: any write
  /// makes the 3D view draw again, also while it is paused under the sheet.
  Camera? _dimVeilCamera;
  Size? _dimVeilSize;
  vm.Vector3? _dimVeilAnchor;

  void _syncDimVeil() {
    final veil = _dimVeil;
    final material = _dimMaterial;
    if (veil == null || material == null) return;
    final a = product.dim.opacity;
    if (a <= 0.001) {
      veil.visible = false;
      return;
    }
    final look = _night ? ShopLook.starryNight : ShopLook.snowyDay;
    final c = look.backdrop;
    final colour = vm.Vector4(
      _toLinear(c.r),
      _toLinear(c.g),
      _toLinear(c.b),
      c.a * a,
    );
    if (material.baseColorFactor != colour) material.baseColorFactor = colour;
    final view = _view;
    if (view == null || view.size.isEmpty) {
      veil.visible = false;
      return;
    }
    final cam = view.camera;
    if (cam is! PerspectiveCamera) {
      veil.visible = false;
      return;
    }
    final anchorPos = product.anchor.localTransform.getTranslation();
    if (_dimVeilCamera != cam ||
        _dimVeilSize != view.size ||
        _dimVeilAnchor != anchorPos) {
      _dimVeilCamera = cam;
      _dimVeilSize = view.size;
      _dimVeilAnchor = anchorPos.clone();
      final forward = (cam.target - cam.position)..normalize();
      final right = forward.cross(cam.up)..normalize();
      final up = right.cross(forward)..normalize();
      final anchorDepth = anchorPos.length2 > 1e-6
          ? (anchorPos - cam.position).dot(forward)
          : 7.4;
      // Sit behind the turntable and toy (~0.65 radius) yet in front of the sinking Christmas tree.
      final veilDepth = anchorDepth + 0.85;
      final halfTan = math.tan(cam.fovRadiansY / 2);
      final aspect = view.size.width / math.max(view.size.height, 1.0);
      final fullH = 2.3 * veilDepth * halfTan;
      final fullW = fullH * aspect;
      final center = cam.position + forward * veilDepth;
      // PlaneGeometry lies in XZ facing +Y: map X->right, Y->-forward (at camera), Z->-up (det=+1).
      // The veil is one plain colour, so which way up it lies shows nothing.
      final place = vm.Matrix4(
        right.x * fullW,
        right.y * fullW,
        right.z * fullW,
        0,
        -forward.x,
        -forward.y,
        -forward.z,
        0,
        -up.x * fullH,
        -up.y * fullH,
        -up.z * fullH,
        0,
        center.x,
        center.y,
        center.z,
        1,
      );
      if (veil.localTransform != place) veil.localTransform = place;
    }
    veil.visible = true;
  }

  static double _toLinear(double srgb) => srgb <= 0.04045
      ? srgb / 12.92
      : math.pow((srgb + 0.055) / 1.055, 2.4).toDouble();

  _ScenePlace? _place(vm.Vector3 world) {
    final lens = _cachedLens;
    final stage = _cachedStage3d;
    if (lens == null || stage == null) return null;
    final at = project3d(Point3d(world.x, world.y, world.z), lens, stage);
    final above = project3d(
      Point3d(world.x, world.y + 0.1, world.z),
      lens,
      stage,
    );
    if (!at.visible) return null;
    final px = Offset(at.x - above.x, at.y - above.y).distance / 0.1;
    return (at: Offset(at.x, at.y), unitPx: px);
  }

  Offset? _projectPoint(vm.Vector3 world) {
    final lens = _cachedLens;
    final stage = _cachedStage3d;
    if (lens == null || stage == null) return null;
    final projected = project3d(
      Point3d(world.x, world.y, world.z),
      lens,
      stage,
    );
    return projected.visible ? Offset(projected.x, projected.y) : null;
  }

  /// The shelf view tells the stage where its camera is and how big it is.
  set view(ShelfView? view) {
    final old = _view;
    _view = view;
    if (view == null || view.size.isEmpty) {
      _cachedLens = null;
      _cachedStage3d = null;
      return;
    }
    if (old == null || old.camera != view.camera) {
      _cachedLens = lensOf(view.camera);
    }
    if (old == null || old.size != view.size) {
      _cachedStage3d = Stage3d(view.size.width, view.size.height);
    }
    _syncDimVeil();
  }

  /// Where toy [id]'s middle shows in the shelf view, in its px, or null when it is out of sight
  /// or there is no view yet.
  Offset? screenPointOf(String id, {double height = 0.5}) {
    final lens = _cachedLens;
    final stage = _cachedStage3d;
    final slot = _slots[id];
    if (lens == null || stage == null || slot == null) return null;
    final world = slot.globalTransform.transformed3(vm.Vector3(0, height, 0));
    final projected = project3d(
      Point3d(world.x, world.y, world.z),
      lens,
      stage,
    );
    return projected.visible ? Offset(projected.x, projected.y) : null;
  }

  /// Where the shelf view shows the scene's point [world], in its px, or null when it is out of
  /// sight or there is no view yet.
  Offset? scenePoint(vm.Vector3 world) => _projectPoint(world);

  /// Where the shelf view shows the point [local] in the space of toy [id]'s [part], as
  /// [scenePoint] does; null before the models are loaded.
  Offset? partPoint(String id, String part, vm.Vector3 local) {
    final node = _toys[id]?.parts[part];
    return node == null
        ? null
        : scenePoint(node.globalTransform.transformed3(local));
  }

  /// Whether [tap] lands on the Christmas tree in the shelf view: within its cone, which narrows
  /// from its lowest branches to its star.
  bool treeAt(Offset tap) {
    final lens = _cachedLens;
    final stage = _cachedStage3d;
    if (lens == null || stage == null || _scene == null) return false;
    final foot = project3d(const Point3d(0, 0.25, 0), lens, stage);
    final top = project3d(const Point3d(0, 2.1, 0), lens, stage);
    final hem = project3d(const Point3d(1.1, 0.25, 0), lens, stage);
    if (!foot.visible || !top.visible || !hem.visible) return false;
    if (tap.dy < top.y || tap.dy > foot.y) return false;
    final up = (foot.y - tap.dy) / math.max(foot.y - top.y, 1);
    final half = (hem.x - foot.x).abs() * (1 - 0.85 * up);
    return (tap.dx - foot.x).abs() <= half;
  }

  /// Where [tap] lands on the snow beside the digger, as [SnowTapped] gives it: when the digger is
  /// at the front and the tap lands on its plate, off the digger itself. Null otherwise.
  ({double angle, double distance})? snowAt(Offset tap) {
    final view = _view;
    final tracks = _toys['digger']?.parts['tracks'];
    if (centreToy != 'digger' || view == null || tracks == null) return null;
    final floor = pointOnPlane(
      view.camera,
      tap,
      view.size,
      origin: vm.Vector3.zero(),
      normal: vm.Vector3(0, 1, 0),
    );
    if (floor == null) return null;
    // In the undercarriage's own space: x along the arm at rest, z towards the digger's front.
    final local = vm.Matrix4.inverted(tracks.globalTransform)
        .transformed3(floor);
    final onDigger = local.x.abs() < 0.46 && local.z.abs() < 0.37;
    final onPlate =
        Offset(local.x - 0.12, local.z).distance <= shelfPlateRadius + 0.05;
    if (onDigger || !onPlate) return null;
    return (
      angle: math.atan2(-local.z, local.x) * 180 / math.pi,
      distance: Offset(local.x, local.z).distance,
    );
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
        _entryUntil = reduced ? 0 : _clock.now() + 300;
        _front['open']!();
        _opened = true;
        _idleCentre();
      case Filtered(:final shown, :final focus):
        _shown = [for (final toy in shown) toy.id];
        final filter = shown.length == catalogue.length
            ? -1.0
            : shown.first.category.index.toDouble();
        // The carousel goes to the nearest page showing the picked toy, or the first toy, and the
        // shelf turns the short way to it.
        final index = focus == null ? 0 : _shown.indexOf(focus);
        final page = nearestPageOf(index, _shown.length, _page);
        _front['filter']!(filter, page.toDouble());
        _page = page.toDouble();
        _pageAt.set(_page, jump: true);
        centre.value = page;
        // The list rebuilds with the new cards in the next frame, when the controller tells its
        // listeners. Jumping now lays them out on the new page in that same frame, and they
        // spring in there.
        if (!reduced) _entryUntil = _clock.now() + 200;
        final carousel = _carousel;
        if (carousel != null && carousel.hasClients) {
          _goingTo = page;
          carousel.jumpToPage(carouselBase + page);
          _goingTo = null;
        }
        engine.cue('tick');
        _idleCentre();
      case Picked(:final id):
        _playToy(id);
      case TreeShaken():
        _lights?['shake']!();
        engine.cue('tap');
      case Dug(:final angle, :final distance):
        _moves['digger']?['dig']!(angle, distance);
        engine.cue('tap');
      case LookChanged(:final night):
        _changeLook(night);
      case ProductOpen(:final id, :final size):
        // It goes on with its move as it hops to the turntable.
        _playToy(id);
        product.openFor(toyById(id), size: size);
      case ProductClose():
        product.close();
      case Repainted(:final id, :final rgb):
        product.repaint(id, rgb);
      case Resized(:final id, :final size):
        product.resize(id, size);
      case FeatureShown(:final id, :final index):
        product.showFeature(id, index);
      case Bagged(:final rgb, :final count):
        // The sack buttons count it once its present has flown in; at once when none flies.
        sack.count(count, shown: false);
        // One present flies at a time, and "Add to sack" waits for it: a toy added meanwhile, in
        // code, counts at once.
        if (present.flying) {
          _landInSack(flying: 1);
        } else if (!present.drop(rgb: rgb, to: sack.landing)) {
          _landInSack();
        }
      case SackOpen():
        claimSack();
      case SackClose():
        // The page's route closes it.
        return;
      case Recounted(:final count):
        sack.count(count);
      case Unbagged(:final count) || Rebagged(:final count):
        sack.count(count);
      case CheckoutOpen():
        claimCheckout();
      case Shaken(:final step, :final from, :final fields):
        // On another step, they shake once its page has come.
        final delay = step == from ? 0.0 : (reduced ? stepCalmMs / 2 : stepMs);
        _activeCheckout?.shake(fields, delay: delay.toDouble());
      case OrderClose():
        // The sack went with the sleigh: its buttons count none, and any pages under the
        // checkout snap straight back to the shop front so closing the checkout reveals it
        // cleanly without flashing the product page behind it.
        sack.count(0);
        final snappedProduct = product.busy;
        if (snappedProduct) product.snapGone();
        if (_activeSack case final sheet?) markSackGone(sheet);
        if (snappedProduct) {
          // SceneView is paused inside a RepaintBoundary while sheetOver is true, holding the
          // last rendered Product Page 3D frame. Allow a single tick so it paints the restored
          // shelf before pausing again for the rest of the checkout slide-out.
          _refreshShelfOnce = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (engine.disposed) return;
            _refreshShelfOnce = false;
            _updateScenePacing();
          });
        }
        _updateScenePacing();
      case PayChosen(:final payBy):
        _activeCheckout
          ?..pickPay(payBy.index)
          ..payShown();
      case QrisShown():
        _activeCheckout?.qris(on: true);
      case QrisPaidShown():
        _activeCheckout?.qrisPaid();
      case QrisGone():
        _activeCheckout?.qris(on: false);
      case Placed(:final number):
        // Its page comes over the checkout's sheet as the state shows it, and the QRIS ticket, if
        // any, drops away under it.
        _activeCheckout?.placed(number);
      case StepTo():
        _activeCheckout?.stepChanged();
      case CheckoutClose() || Retotalled() || Placing():
        // The pages follow the state: the routes, the steps' pages and the totals.
        return;
    }
  }

  /// Changes to the night look or the snowy day: a picture of the screen as it was melts off it,
  /// while everything under it is in the new look at once.
  void _changeLook(bool night) {
    if (night == _night) return;
    // The picture is taken before anything changes.
    final shot = snapshot?.call();
    _night = night;
    _applyLook();
    if (shot == null) return;
    _nextSheet = MeltSheet(shot.picture, shot.size);
    _melt['melt']!();
    _nextSheet = null;
    lookMelting.value = true;
    _cancelMelted?.call();
    _cancelMelted = engine.after(reduced ? meltCalmMs : meltMs, () {
      _cancelMelted = null;
      lookMelting.value = false;
    });
  }

  /// Shows the 3D shelf and the canvases in the look: brighter by day, its lights dimmer.
  void _applyLook() {
    _scene?.exposure = _night ? 1.0 : dayExposure;
    present.twinScene?.exposure = _night ? 1.0 : dayExposure;
    for (final MapEntry(key: node, :value) in _glows.entries) {
      writeGlow(node, value * _glowShare);
    }
    _syncDimVeil();
    sky.redraw();
    snow.redraw();
    sparks.redraw();
    _specks.redraw();
  }

  double get _glowShare => _night ? 1.0 : dayGlow;

  void _writeGlow(Node node, double value) {
    _glows[node] = value;
    writeGlow(node, value * _glowShare);
  }

  /// Plays toy [id]'s own move, with sparks and the tree's lights to cheer it on.
  void _playToy(String id) {
    _lights?['cheer']!();
    _moves[id]?['play']!();
    _burst(id);
    engine.cue('tap');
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
          .element(Spark(i % 4), {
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

  /// The carousel the shelf follows: its page turns the shelf, one card a toy. The motion's
  /// `page` input takes the page as it scrolls, and the motion makes it an engine value, so the
  /// shelf's turn is smoothed, checked and replayed like any other motion.
  void follow(PageController carousel) {
    _carousel = carousel..addListener(_followCarousel);
  }

  void unfollow(PageController carousel) {
    carousel.removeListener(_followCarousel);
    _shelfDrag?.cancel();
    if (identical(_carousel, carousel)) _carousel = null;
  }

  void _followCarousel() {
    final carousel = _carousel;
    if (_goingTo != null || carousel == null || !carousel.hasClients) return;
    final page = carousel.page;
    if (page == null || !page.isFinite) return;
    _page = page - carouselBase;
    _pageAt.set(_page);
    centre.value = centrePage;
    _front['page']!(_page);
    _idleCentre();
  }

  /// Springs the index's line under the topic that stands [x] px from the index's start and is
  /// [width] px wide. The first time it is simply there, from the frame it is first drawn. With
  /// reduced motion it fades out, moves while unseen, and fades back in.
  void underline(double x, double width) {
    final to = pose(x: x, scaleX: width / indexLineWidth);
    final line = _indexLine;
    if (line == null) {
      _indexLine = engine.element(indexLine, {...to, PoseKey.opacity: 1});
      return;
    }
    if (reduced) {
      final current = indexLine.pose;
      final held = pose(
        x: current[PoseKey.x] ?? x,
        scaleX: current[PoseKey.scaleX] ?? (width / indexLineWidth),
        opacity: 0,
      );
      line.run(
        keyframes,
        KeyframesParams(
          stops: [
            Keyframe(at: 120, to: held),
            Keyframe(at: 121, to: {...to, PoseKey.opacity: 0}),
            Keyframe(at: 240, to: {...to, PoseKey.opacity: 1}),
          ],
        ),
      );
      return;
    }
    line.springTo(to, stiffness: 210, damping: 24);
  }

  /// Lets the toy at the front idle, and the one that was there stop.
  void _idleCentre() {
    final centre = _opened ? centreToy : null;
    if (centre != _idleFront) {
      // The toy that leaves the front fades out of its idle on the idle's own time, which then
      // holds.
      final was = _idleFront;
      if (was != null) {
        _idleFadesUntil[was] = _clock.now() + idleFadeMs;
        engine.after(idleFadeMs, _runIdleTimes);
      }
      _idleFront = centre;
      _runIdleTimes();
    }
    if (centre == _idling) return;
    final was = _idling;
    if (was != null) _moves[was]?['idle']!(0.0);
    if (centre != null) _moves[centre]?['idle']!(1.0);
    // A toy whose moves are not loaded yet starts idling once they are.
    _idling = centre != null && _moves.containsKey(centre) ? centre : null;
  }

  /// The page in the middle of the carousel, counted from [carouselBase].
  int get centrePage => _page.round();

  /// The toy at the front of the shelf, whose card is in the middle; null when none is shown.
  String? get centreToy =>
      _shown.isEmpty ? null : _shown[centrePage % _shown.length];

  /// Whether the card on [page] is the one in the middle, the only one that plays its toy.
  bool isCentre(int page) => page == centrePage;

  /// Slides the card on [page] to the middle of the carousel, which turns the shelf to its toy.
  void scrollToPage(int page) {
    final carousel = _carousel;
    if (carousel == null || !carousel.hasClients) return;
    if (reduced) {
      carousel.jumpToPage(carouselBase + page);
    } else {
      carousel.animateToPage(
        carouselBase + page,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  /// Slides toy [id] to the middle, the short way round.
  void bringToCentre(String id) {
    final index = _shown.indexOf(id);
    if (index < 0) return;
    scrollToPage(nearestPageOf(index, _shown.length, _page));
  }

  /// A drag across the shelf drags the carousel, so the shelf turns under the finger and snaps to
  /// a toy as the carousel does. [scale] turns the shelf's px into the carousel's.
  void dragShelfStart(DragStartDetails details) {
    final carousel = _carousel;
    if (carousel == null || !carousel.hasClients || _shown.length < 2) return;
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

  void dragShelfEnd(DragEndDetails details, {double scale = 1}) =>
      _shelfDrag?.end(
        DragEndDetails(
          velocity: Velocity(
            pixelsPerSecond: details.velocity.pixelsPerSecond * scale,
          ),
          primaryVelocity: (details.primaryVelocity ?? 0) * scale,
        ),
      );

  /// The node for the card in carousel slot [slot] (its toy id and page), made now. Cards made as
  /// the shop opens or a filter changes spring in, those built in the same frame one after
  /// another; cards that scroll into view are simply there.
  GerakNode attachCard(String slot, {String filter = ''}) {
    final key = '$filter:$slot';
    final known = _cards[key];
    if (known != null) {
      known.users++;
      return known.node;
    }
    final node = GerakNode(name: 'card $slot');
    final GerakElement<Object?> element;
    if (!reduced && _clock.now() < _entryUntil) {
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
      element = engine.element(node, const {'y': 0, 'opacity': 1});
    }
    // A page either side of the middle is faint, more so the further it is.
    final page = int.parse(slot.substring(slot.lastIndexOf('/') + 1));
    element
      ..lane('fade', mode: LaneMode.add, order: 1)
      ..run(page_turn.fadeBeside, page.toDouble(), lane: 'fade', time: _pageAt);
    final card = _Card(node, element, page)..parts = _partsFor(node.name, page);
    _cards[key] = card;
    return node;
  }

  /// The headline of the toy page on [page]: it drifts against the scroll, and fades with its
  /// page.
  _Parts _partsFor(String card, int page) {
    final node = GerakNode(name: '$card headline');
    final headline = engine.element(node, const {'x': 0});
    if (!reduced) {
      headline
        ..lane('drift', mode: LaneMode.add, order: 1)
        ..run(
          page_turn.driftAgainst,
          page.toDouble(),
          lane: 'drift',
          time: _pageAt,
        );
    }
    return _Parts(node, headline);
  }

  /// The node of the headline on the card in [slot], made for [filter]; the card must be attached.
  GerakNode pageHeadline(String slot, {String filter = ''}) =>
      _cards['$filter:$slot']!.parts!.node;

  /// The nodes of the name and price on the card in [slot], made for [filter]; the card must be
  /// attached. They live as long as the stage, as the card's own node does, so a flight that ends
  /// after the card has gone writes to a node that is still there.
  ({GerakNode name, GerakNode price}) cardText(
    String slot, {
    String filter = '',
  }) => _cards['$filter:$slot']!.text;

  /// The card in [slot], made for [filter], is gone from the list, and its element goes too.
  void detachCard(String slot, {String filter = ''}) {
    final key = '$filter:$slot';
    final card = _cards[key];
    if (card == null || --card.users > 0) return;
    _cards.remove(key);
    card.element.remove();
    card.parts?.remove();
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
    _carousel?.removeListener(_followCarousel);
    product.snow.removeListener(_onSnowFade);
    product.dim.removeListener(_syncDimVeil);
    gerakStage.dispose();
    _widgets.dispose();
    _sheets.dispose();
    sparks.dispose();
    _specks.dispose();
    snow.dispose();
    sky.dispose();
    hat.dispose();
    indexLine.dispose();
    _models.dispose();
    _blueprint.dispose();
    product.dispose();
    _activeSack?.dispose();
    _activeSack = null;
    _activeCheckout?.dispose();
    _activeCheckout = null;
    _sprites.dispose();
    sack.dispose();
    present.dispose();
    _cancelMelted?.call();
    lookMelting.dispose();
    loadingCovered.dispose();
    shelfTicking.dispose();
    shelfMaxFps.dispose();
    centre.dispose();
    loadedModels.dispose();
    sign.dispose();
    for (final card in _cards.values) {
      card.dispose();
    }
    super.dispose();
  }
}

/// Hands the melt's sheets to its canvas, and frees each one's picture when its node goes.
final class _SheetWriter extends Writer<MeltSheet> {
  final CanvasWriter<MeltSheet> canvas;
  final Set<MeltSheet> _live = {};

  _SheetWriter(this.canvas);

  @override
  void write(MeltSheet node, Pose pose) {
    _live.add(node);
    canvas.write(node, pose);
  }

  @override
  void cut(MeltSheet node) => canvas.cut(node);

  @override
  void detach(MeltSheet node, {bool keep = false}) {
    canvas.detach(node, keep: keep);
    if (!keep && _live.remove(node)) node.picture.dispose();
  }

  @override
  void flush() => canvas.flush();

  @override
  void dispose() {
    canvas.dispose();
    for (final sheet in _live) {
      sheet.picture.dispose();
    }
    _live.clear();
  }
}

/// The width of the index's line at a `scaleX` of 1.
const indexLineWidth = 100.0;

/// A toy page's headline: its node, and the element that moves it.
final class _Parts {
  final GerakNode node;
  final GerakElement<Object?> headline;

  const _Parts(this.node, this.headline);

  void remove() => headline.remove();

  void dispose() => node.dispose();
}

final class _Card {
  final GerakNode node;
  final GerakElement<Object?> element;

  /// The carousel page the card is on, counted from [carouselBase].
  final int page;
  int users = 1;

  /// Its headline.
  _Parts? parts;

  ({GerakNode name, GerakNode price})? _text;

  _Card(this.node, this.element, this.page);

  /// The nodes of the card's name and price, which fly to a product page's header; made when
  /// first asked for.
  ({GerakNode name, GerakNode price}) get text => _text ??= (
    name: GerakNode(name: '${node.name} name'),
    price: GerakNode(name: '${node.name} price'),
  );

  void dispose() {
    node.dispose();
    parts?.dispose();
    _text?.name.dispose();
    _text?.price.dispose();
  }
}

/// How strongly each material shone as it was made, before [writeGlow] first changed it.
final Expando<double> _madeGlow = Expando('glow as made');

/// Cached PBR materials per node subtree walked by [writeGlow].
final Expando<List<PhysicallyBasedMaterial>> _glowMaterials = Expando(
  'glow materials',
);

/// The scene writer's `glow` key: makes every material of [node] and below shine [value] times as
/// strongly as it was made to (1 = as made, 0 = dark).
void writeGlow(Node node, double value) {
  var materials = _glowMaterials[node];
  if (materials == null) {
    final seen = <PhysicallyBasedMaterial>{};
    final collected = <PhysicallyBasedMaterial>[];
    final stack = [node];
    while (stack.isNotEmpty) {
      final next = stack.removeLast();
      for (final primitive
          in next.mesh?.primitives ?? const <MeshPrimitive>[]) {
        final material = primitive.material;
        if (material is PhysicallyBasedMaterial && seen.add(material)) {
          _madeGlow[material] ??= material.emissiveStrength;
          collected.add(material);
        }
      }
      stack.addAll(next.children);
    }
    materials = collected;
    _glowMaterials[node] = materials;
  }
  final factor = math.max(0.0, value);
  for (final material in materials) {
    final made = _madeGlow[material] ??= material.emissiveStrength;
    final next = made * factor;
    if ((next - material.emissiveStrength).abs() >= 1e-4) {
      material.emissiveStrength = next;
    }
  }
}
