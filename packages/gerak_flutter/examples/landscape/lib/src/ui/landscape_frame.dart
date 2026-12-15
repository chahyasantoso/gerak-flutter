import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/stage_size.dart';
import '../motion/landscape_stage.dart';
import 'palette.dart';
import 'parts/fliers.dart';
import 'parts/lake.dart';
import 'parts/landmarks.dart';
import 'parts/mountains.dart';
import 'parts/pelican.dart';
import 'parts/shore.dart';
import 'parts/sky.dart';

/// The 1280 x 720 scene, laid out as on the web, back to front, with every moving part in a
/// [Moved] on its node.
class LandscapeFrame extends StatelessWidget {
  static const size = Size(stageWidth, stageHeight);

  const LandscapeFrame({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.read<LandscapeStage>();
    return SizedBox.fromSize(
      size: size,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(child: IgnorePointer(child: _scene(stage))),
            // Two clear zones on top, so a test can find the sky and the pond to tap and drag.
            // The page's Listener reads the pointer itself, so the zones only mark the places.
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: lakeTop,
              child: ColoredBox(key: ValueKey('sky'), color: Color(0x00000000)),
            ),
            const Positioned(
              left: 0,
              right: 0,
              top: lakeTop,
              bottom: 0,
              child: ColoredBox(
                key: ValueKey('pond'),
                color: Color(0x00000000),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Every layer of the scene, back to front.
  static Widget _scene(LandscapeStage stage) {
    final scenery = stage.scenery;
    final clouds = scenery.clouds.indexed;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned.fill(child: Sky()),
        for (final (i, star) in scenery.stars.indexed)
          Positioned(
            left: star.x,
            top: star.y,
            width: star.size,
            height: star.size,
            child: Moved(node: stage.stars[i].node, child: const StarDot()),
          ),
        Positioned(
          left: 740 - Sun.size / 2,
          top: 295 - Sun.size / 2,
          width: Sun.size,
          height: Sun.size,
          child: Moved(node: stage.sun.node, child: const Sun()),
        ),
        for (final (i, cloud) in clouds)
          if (!cloud.front) _cloud(stage, i),
        for (final (i, ridge) in scenery.ridges.indexed) ...[
          Positioned(
            left: -80,
            top: 0,
            width: RidgeShape.size.width,
            height: RidgeShape.size.height,
            child: Moved(
              node: stage.ridges[i].node,
              child: RidgeShape(ridge: ridge),
            ),
          ),
          if (ridge.mist case final mist?)
            Positioned(
              left: -120,
              top: mist.top,
              width: MistBand.size.width,
              height: MistBand.size.height,
              child: Moved(node: stage.mists[i]!.node, child: const MistBand()),
            ),
        ],
        Positioned.fill(
          child: Moved(node: stage.landmarks.node, child: const Landmarks()),
        ),
        for (final (i, cloud) in clouds)
          if (cloud.front) _cloud(stage, i),
        Positioned(
          left: 0,
          right: 0,
          top: lakeTop,
          bottom: 0,
          child: _Lake(stage: stage),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: Road.top,
          height: Road.height,
          child: Road(),
        ),
        for (final (i, stalk) in scenery.bamboo.indexed)
          Positioned(
            left: stalk.x - BambooStalk.width / 2,
            top: 548 - stalk.height,
            width: BambooStalk.width,
            height: stalk.height,
            child: Moved(
              node: stage.bamboo[i].node,
              alignment: Alignment.bottomCenter,
              child: BambooStalk(bamboo: stalk),
            ),
          ),
        Positioned(
          left: -150,
          top: 446,
          width: PelicanRider.size.width,
          height: PelicanRider.size.height,
          child: _Bike(stage: stage),
        ),
        for (final (i, bird) in scenery.birds.indexed)
          Positioned(
            left: bird.baseX,
            top: bird.top,
            width: BirdShape.size.width,
            height: BirdShape.size.height,
            child: Moved(node: stage.birds[i].node, child: const BirdShape()),
          ),
        for (final (i, petal) in scenery.petals.indexed)
          Positioned(
            left: petal.baseX,
            top: petal.baseY,
            width: PetalShape.size.width,
            height: PetalShape.size.height,
            child: Moved(
              node: stage.petals[i].node,
              child: PetalShape(light: petal.light),
            ),
          ),
        for (final (i, lantern) in scenery.lanterns.indexed)
          Positioned(
            left: lantern.x,
            top: lantern.y,
            width: LanternShape.size.width,
            height: LanternShape.size.height,
            child: Moved(
              node: stage.lanterns[i].node,
              alignment: Alignment.topCenter,
              child: const LanternShape(),
            ),
          ),
        const Positioned(right: 18, bottom: 14, child: _Hint()),
      ],
    );
  }

  static Widget _cloud(LandscapeStage stage, int index) {
    final cloud = stage.scenery.clouds[index];
    return Positioned(
      left: cloud.baseX,
      top: cloud.y,
      width: CloudShape.size.width,
      height: CloudShape.size.height,
      child: Moved(
        node: stage.clouds[index].node,
        child: CloudShape(cloud: cloud),
      ),
    );
  }
}

/// The lake: water, the sun's glow, the torii's reflection, glints and the rings the pointer
/// draws, all clipped to the water.
class _Lake extends StatelessWidget {
  final LandscapeStage stage;

  const _Lake({required this.stage});

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned.fill(child: LakeWater()),
        Positioned(
          left: 560,
          top: -10,
          width: LakeGlow.size.width,
          height: LakeGlow.size.height,
          child: Moved(node: stage.glow.node, child: const LakeGlow()),
        ),
        Positioned(
          left: 208,
          top: 16,
          width: ToriiReflection.size.width,
          height: ToriiReflection.size.height,
          child: Moved(
            node: stage.reflection.node,
            child: const ToriiReflection(),
          ),
        ),
        for (final (i, ripple) in stage.scenery.ripples.indexed)
          Positioned(
            left: ripple.x,
            top: ripple.y,
            width: ripple.width,
            height: RippleLine.height,
            child: Moved(
              node: stage.ripples[i].node,
              child: const RippleLine(),
            ),
          ),
        Positioned.fill(
          child: ListenableBuilder(
            listenable: stage.rings,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (final ring in stage.rings.all)
                  Positioned(
                    key: ObjectKey(ring.part.node),
                    left: ring.x - WaterRingShape.size.width / 2,
                    top: ring.y - WaterRingShape.size.height / 2,
                    width: WaterRingShape.size.width,
                    height: WaterRingShape.size.height,
                    child: Moved(
                      node: ring.part.node,
                      child: const WaterRingShape(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// The pelican's bicycle, turning about the back of its frame on the road.
class _Bike extends StatelessWidget {
  final LandscapeStage stage;

  const _Bike({required this.stage});

  @override
  Widget build(BuildContext context) => Moved(
    node: stage.bike.node,
    // About (65, 95) of the 130 x 105 box, where the wheels meet the road.
    alignment: const Alignment(0, 95 / 52.5 - 1),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 14,
          top: 56,
          width: Wheel.size,
          height: Wheel.size,
          child: Moved(node: stage.backWheel.node, child: const Wheel()),
        ),
        Positioned(
          left: 78,
          top: 56,
          width: Wheel.size,
          height: Wheel.size,
          child: Moved(node: stage.frontWheel.node, child: const Wheel()),
        ),
        Positioned(
          left: 46,
          top: 66,
          width: Crank.size,
          height: Crank.size,
          child: Moved(node: stage.crank.node, child: const Crank()),
        ),
        Positioned.fill(
          child: Moved(
            node: stage.pelican.node,
            // About (58, 66), the saddle.
            alignment: const Alignment(58 / 65 - 1, 66 / 52.5 - 1),
            child: const PelicanRider(),
          ),
        ),
      ],
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: Text(
      'DRAG ON POND FOR WATER RINGS · CLICK SKY FOR WIND GUST & WHEELIE',
      style: TextStyle(
        color: Palette.hint,
        fontSize: 12,
        height: 1,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.96,
      ),
    ),
  );
}
