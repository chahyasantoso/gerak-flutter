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

/// The shelf's camera for a portrait view of [size], whose top [topInset] px sit under the top
/// bar. It looks down at the front toy from in front of the shelf, from as far back as makes that
/// toy about half the view's width, so the toys either side peek in at the edges. It aims a little
/// higher than the toy, so the toy sits in the middle of what the top bar leaves free.
PerspectiveCamera shelfCamera(Size size, {double topInset = 0}) {
  const fovY = 38 * math.pi / 180;
  final aspect = size.height <= 0 ? 0.7 : size.width / size.height;
  final halfTan = math.tan(fovY / 2);
  final distance = (0.78 / (aspect * halfTan)).clamp(4.5, 10.0);
  final perPx = 2 * distance * halfTan / math.max(size.height, 1);
  final front = vm.Vector3(0, 0.5 + topInset / 2 * perPx, -shelfRadius);
  final direction = vm.Vector3(0, 0.2, -1)..normalize();
  return PerspectiveCamera(
    position: front + direction * distance,
    target: front,
    fovRadiansY: fovY,
  );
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final camera = shelfCamera(size, topInset: topInset);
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
                top: mastheadTop == null ? topInset - 6 : mastheadTop! + 128,
                child: SizedBox.square(
                  dimension: 64,
                  child: CustomPaint(
                    painter: SkyLightPainter(night: look.night),
                  ),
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
                    child: const Align(
                      alignment: Alignment.topLeft,
                      child: Masthead(),
                    ),
                  ),
                ),
              if (scene != null)
                Positioned.fill(child: SceneView(scene, camera: camera)),
              // The snow and the sleigh, in the sky's own space, filling the stage.
              Positioned.fill(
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
