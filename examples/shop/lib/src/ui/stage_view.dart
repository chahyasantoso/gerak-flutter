import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../motion/shelf_layout.dart';
import '../motion/shop_stage.dart';
import '../motion/sky.dart';
import '../state/shop_controller.dart';
import 'look.dart';
import 'sky_painter.dart';
import 'top_bar.dart';

/// How far a drag across the shelf moves the carousel, per px: a drag of about half the screen
/// turns the shelf by one toy.
const shelfDragScale = 1.5;

/// How big the stand and its toys show, as a share of the size the camera would frame them at.
const _standShown = 0.9;

/// How far the front of the stand's foot may reach into the panel: into the empty room above the
/// topic index, which [ShopPage] leaves at the panel's top.
const _footIntoPanel = 12.0;

/// The shelf's camera for a portrait view of [size], whose top [topInset] px sit under the top
/// bar and whose bottom [bottomInset] px sit under the panel. It looks down at the front toy from in
/// front of the shelf, from as far back as makes that toy about half the view's width, so the toys
/// either side peek in at the edges. It aims a little higher than the toy, so the toy sits in the
/// middle of what the top bar leaves free. On a view where the front of the stand's foot would then
/// stand behind the panel's words, it backs away and aims lower, just enough that the foot ends
/// above them while the top of the tree stays where it was, behind the masthead. Last it steps back
/// along its line until the stand shows at [_standShown] of that size, so it has room round it.
PerspectiveCamera shelfCamera(
  Size size, {
  double topInset = 0,
  double bottomInset = 0,
}) {
  const fovY = 38 * math.pi / 180;
  final aspect = size.height <= 0 ? 0.7 : size.width / size.height;
  final halfTan = math.tan(fovY / 2);
  final distance = (0.78 / (aspect * halfTan)).clamp(4.5, 10.0);
  final perPx = 2 * distance * halfTan / math.max(size.height, 1);
  final front = vm.Vector3(0, 0.5 + topInset / 2 * perPx, -shelfRadius);
  final direction = vm.Vector3(0, 0.2, -1)..normalize();
  // Where it aims stays where it is on screen; the camera stands further back along its line, so
  // the stand's middle shows at [_standShown] of the size.
  PerspectiveCamera at(vm.Vector3 position, vm.Vector3 target) {
    final forward = (target - position)..normalize();
    final middle = -position.dot(forward);
    return PerspectiveCamera(
      position: position - forward * (middle * (1 / _standShown - 1)),
      target: target,
      fovRadiansY: fovY,
    );
  }

  final first = front + direction * distance;
  if (bottomInset <= 0 || size.height <= 0) return at(first, front);

  // The camera's own axes: it moves along them without turning.
  final forward = -direction;
  final up = forward.cross(vm.Vector3(0, 1, 0)).cross(forward)..normalize();
  final foot = vm.Vector3(0, standBase, -standRadius);
  final tip = vm.Vector3(0, treeTop, 0);
  // Where [point] lands seen from [position], in px from the view's top, and how deep it is.
  ({double y, double depth}) seen(vm.Vector3 point, vm.Vector3 position) {
    final to = point - position;
    final depth = to.dot(forward);
    return (
      y: size.height / 2 * (1 - to.dot(up) / (depth * halfTan)),
      depth: depth,
    );
  }

  final limit = size.height - bottomInset + _footIntoPanel;
  if (seen(foot, first).y <= limit) return at(first, front);
  final tipY = seen(tip, first).y;
  // From [away] times as far back, the camera moved down its up axis by as much as lifts the foot
  // to [limit] on screen.
  vm.Vector3 lifted(double away) {
    final position = front + direction * (distance * away);
    final (:y, :depth) = seen(foot, position);
    return position - up * ((y - limit) * 2 * depth * halfTan / size.height);
  }

  // The nearest such camera that leaves the tree's top no higher than it was.
  var near = 1.0;
  var far = 2.0;
  for (var i = 0; i < 24; i++) {
    final away = (near + far) / 2;
    if (seen(tip, lifted(away)).y < tipY) {
      near = away;
    } else {
      far = away;
    }
  }
  final position = lifted(far);
  return at(position, position - direction * (distance * far));
}

/// The stage: the sky, the masthead, the 3D shelf in front of it and the sparkles' canvas over it. A tap on the toy at the front plays
/// it, and a tap on one either side turns it to the front. A tap on the snow beside the digger at
/// the front digs there, and a tap on the tree shakes it. A drag sideways turns the shelf, through
/// the carousel.
class StageView extends StatelessWidget {
  /// How many px at the top sit under the top bar.
  final double topInset;

  /// How many px at the bottom sit under the panel.
  final double bottomInset;

  /// Where the masthead's top stands, in px from the stage's top; none when null.
  final double? mastheadTop;

  const StageView({
    super.key,
    this.topInset = 0,
    this.bottomInset = 0,
    this.mastheadTop,
  });

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<ShopStage>();
    final look = ShopLook.of(context);
    final scene = stage.scene;
    final error = stage.loadError;
    final dpr = math.min(MediaQuery.devicePixelRatioOf(context), 1.75);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final camera = shelfCamera(
          size,
          topInset: topInset,
          bottomInset: bottomInset,
        );
        stage.view = (camera: camera, size: size);
        return GestureDetector(
          key: const ValueKey<String>('shelf'),
          behavior: HitTestBehavior.opaque,
          // Only the toy at the front plays; tapping one either side turns it to the front.
          onTapUp: (details) {
            final at = details.localPosition;
            final controller = context.read<ShopController>();
            final snow = stage.snowAt(at);
            if (snow != null) {
              controller.tapSnow(snow.angle, snow.distance);
              return;
            }
            final id = stage.toyAt(at);
            if (id == stage.centreToy && id != null) {
              controller.pick(id);
            } else if (id != null) {
              stage.bringToCentre(id);
            } else if (stage.treeAt(at)) {
              controller.tapTree();
            }
          },
          onHorizontalDragStart: stage.dragShelfStart,
          onHorizontalDragUpdate: (details) =>
              stage.dragShelf(details, scale: shelfDragScale),
          onHorizontalDragEnd: (details) =>
              stage.dragShelfEnd(details, scale: shelfDragScale),
          child: Stack(
            children: [
              Positioned.fill(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [look.skyTop, look.skyBottom],
                          ),
                        ),
                      ),
                    ),
                    // The moon or sun, clear of the masthead's letters when there is one.
                    Positioned(
                      right: 18,
                      top: mastheadTop == null
                          ? topInset - 6
                          : mastheadTop! + Masthead.height + 14,
                      child: SizedBox.square(
                        dimension: 64,
                        child: CustomPaint(
                          painter: SkyLightPainter(night: look.night),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Behind the shelf, so the toy at the front stands over its letters.
              if (mastheadTop case final top?)
                Positioned(
                  left: 16,
                  right: 12,
                  top: top,
                  child: Moved(
                    node: stage.product.masthead,
                    child: RepaintBoundary(
                      child: Align(
                        alignment: Alignment.topLeft,
                        // Beside the top bar's buttons, with room to breathe before them.
                        child: Masthead(
                          titleWidth:
                              size.width - 16 - TopBar.buttonsWidth - 24,
                        ),
                      ),
                    ),
                  ),
                ),
              // Each 3D view sits in a layer of its own. A SceneView renders its scene again
              // whenever it paints, so without the boundary a paused shelf would render on every
              // frame that anything beside it, such as the turntable, repaints.
              if (scene != null)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: stage.shelfTicking,
                      builder: (context, ticking, _) =>
                          ValueListenableBuilder<double?>(
                        valueListenable: stage.shelfMaxFps,
                        builder: (context, maxFps, _) => SceneView(
                          scene,
                          camera: camera,
                          pixelRatio: dpr,
                          autoTick: ticking,
                          maxFrameRate: maxFps,
                        ),
                      ),
                    ),
                  ),
                ),
              // While a product page is open, a veil dims the shelf and the sky, and the toy on its
              // turntable shows over it in a 3D view of its own, through the same camera.
              Positioned.fill(
                child: IgnorePointer(
                  child: Moved(
                    node: stage.product.dim,
                    selfFade: true,
                    builder: (context, _, _) {
                      final a = stage.product.dim.opacity;
                      if (a <= 0) return const SizedBox.shrink();
                      return ColoredBox(
                        color: look.backdrop.withValues(
                          alpha: look.backdrop.a * a,
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (stage.standScene case final stand?)
                Positioned.fill(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: stage.product.showing,
                    builder: (context, showing, _) => showing
                        ? IgnorePointer(
                            child: RepaintBoundary(
                              child: ValueListenableBuilder<bool>(
                                valueListenable: stage.standTicking,
                                builder: (context, ticking, _) => SceneView(
                                  stand,
                                  camera: camera,
                                  pixelRatio: dpr,
                                  autoTick: ticking,
                                  maxFrameRate: stage.reduced &&
                                          stage.pauseHiddenScenes
                                      ? 1.0
                                      : null,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              // The snow and the sleigh, in the sky's own space, filling the stage.
              Positioned.fill(
                child: Moved(
                  node: stage.product.snow,
                  selfFade: true,
                  child: ClipRect(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: skyWidth,
                        height: skyHeight,
                        child: GerakCanvas(writer: stage.sky),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(child: GerakCanvas(writer: stage.sparkles)),
              if (error != null)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: bottomInset + 12,
                  child: Text(
                    'The 3D shelf could not start: $error\n'
                    'Run with --enable-flutter-gpu, or turn Flutter GPU on in the runner.',
                    style: TextStyle(color: look.skyInk, fontSize: 12),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
