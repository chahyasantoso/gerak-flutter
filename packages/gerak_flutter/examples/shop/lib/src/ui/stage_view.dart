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
import 'palette.dart';
import 'sky_painter.dart';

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

/// The stage: the 3D shelf with the sparkles' canvas over it. A tap picks the toy drawn nearest
/// it; a drag sideways turns the shelf, through the carousel.
class StageView extends StatelessWidget {
  /// How many px at the top sit under the top bar.
  final double topInset;

  /// How many px at the bottom sit under the panel.
  final double bottomInset;

  const StageView({super.key, this.topInset = 0, this.bottomInset = 0});

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<ShopStage>();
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
          onTapUp: (details) {
            final id = stage.toyAt(details.localPosition);
            if (id != null) context.read<ShopController>().pick(id);
          },
          onHorizontalDragStart: stage.dragShelfStart,
          onHorizontalDragUpdate: (details) =>
              stage.dragShelf(details, scale: shelfDragScale),
          onHorizontalDragEnd: (details) =>
              stage.dragShelfEnd(details, scale: shelfDragScale),
          child: Stack(
            children: [
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Palette.skyTop, Palette.skyBottom],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 18,
                top: topInset - 6,
                child: const SizedBox.square(
                  dimension: 64,
                  child: CustomPaint(painter: MoonPainter()),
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
                    style: const TextStyle(color: Palette.snow, fontSize: 12),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
