# gerak_scene

A gerak writer for [flutter_scene](https://pub.dev/packages/flutter_scene): `SceneWriter` moves
3D nodes from gerak poses, so springs, staggers, kicks and timelines drive real models.

```dart
final writer = SceneWriter();
final engine = createEngine<Node>(clock: FrameClock(), writer: writer);
engine.element(cube).run(springTo, {'to': {'y': 1.0, 'rotateY': 90.0}});
```

| Pose key | What it does |
| --- | --- |
| `x`, `y`, `z` | moves the node from its rest place |
| `rotate`, `rotateX`, `rotateY` | turns it in degrees, Z then X then Y, after its rest turn |
| `scale`, `scaleX`, `scaleY`, `scaleZ` | multiplies its rest size |
| `opacity` | fades the node's own materials (not other written nodes below it), hides it at 0 |
| `visible` | hides the node at 0 or less, its materials untouched: for a model out of sight |

Rest place, turn and scale are read on the first write. A key that leaves the pose puts the node
back. `custom` takes your own keys. `detach(keep: true)` leaves a placeholder at the node's index.

## Many small pictures

`SceneSpriteWriter` draws many small flat pictures that always face the camera, such as snow,
smoke, sparks or coins, all in one call. They are in the scene, so whatever stands in front of one
hides it. The pictures are the cells of one image.

```dart
final flakes = SceneSpriteWriter<Flake>(
  columns: 4, // cells across the image
  cell: (flake, pose) => flake.kind,
  size: (flake) => 0.1, // in the scene's units
  from: (flake) => flake.start, // where its x, y and z count from
);
scene.add(flakes.node);
flakes.texture = await Texture2D.fromImage(sheet); // once flutter_scene is ready
await scene.warmUp(views, extraNodes: [flakes.warmUpNode()]);
```

It takes `x`, `y`, `z`, `rotate`, `scale`, `scaleX`, `scaleY` and `opacity`. `Scene.warmUp`
finds nothing to draw while no sprite shows, so give it `warmUpNode()`, or the first burst stutters. `routeWriters` puts it on one engine
with a `SceneWriter`. The sprites take no light, and ones that overlap are drawn in the order they
were first written. For pictures on a flat canvas, use `SpriteWriter` of gerak_flutter.

## Skinned models and the rig

`rigSkeleton` lays a gerak `rig` onto a skinned model's joint nodes. The rig works in the x-y plane
of the skeleton's parent, in the model's units; each joint node is turned by its rig angle less
its parent's, so the skin bends with the chain, two-bone IK included.

```dart
final arm = await Node.fromGlbAsset('assets/arm.glb');
final skeleton = rigSkeleton(
  engine,
  driver,
  RigSpec(joints: armJoints, ik: TwoBoneIk(upper: 'upper', lower: 'lower',
      target: IkTarget.element(ball), bend: Bend.ccw)),
  (name) => jointNamed(arm, name),
);
```

Bones are taken to point along their parent's x axis at rest; give `rest` for any that don't.

flutter_scene is pinned to 0.25.1, since it is still before 1.0. It draws with Flutter GPU, which
needs Flutter 3.47 or newer and `--enable-flutter-gpu` (or the runner setting, see the example).
Tests that draw need `flutter test --enable-impeller --enable-flutter-gpu`.

The example in `example/` has six blocks that fall in, turn on a turntable and move between a ring,
a tower and a wave, with a block lifted and spun on a lane of its own.

## Cameras and taps

`lensOf(camera)` reads a flutter_scene camera as gerak's `Lens3d`, so `project3d`, `unproject3d`
and `viewSize3d` agree with what the camera draws. `pointOnPlane(camera, screen, viewSize,
origin:, normal:)` returns where a screen point lands on a plane, or null when the plane isn't
under it, such as the point on a model's plane that a tap lands on.

## Drawing only part of the page

A 3D model that can stand anywhere on a page is often drawn in a `SceneView` as large as the page,
and then the graphics chip clears, resolves and mixes every dot of it. When the model fills only a
part, draw only that part. Measured on a Poco X6 with four such views at once: 3% of the frames came
late with whole pages and none with parts. With one or two views that phone kept up either way.
`cameraOnPart` shows in the part exactly what the whole view showed there:

```dart
final part = partInWholeDots(
  Rect.fromCenter(center: middle, width: 220, height: 320),
  pixelRatio: MediaQuery.devicePixelRatioOf(context),
);

Positioned.fromRect(
  rect: part,
  child: SceneView(
    scene,
    camera: cameraOnPart(camera, view: pageSize, part: part),
  ),
)
```

- **Move the part, and keep its size.** A size that changes makes new pictures to draw into, in the
  middle of a move.
- **Keep the part on whole dots** with `partInWholeDots`. A scene draws in whole dots and stretches
  that over its view, so between them the model trembles as it moves. The right and bottom edge may
  lose less than a dot, so leave a little room round the model.
- **Points on the page are still found with the camera of the whole page**, with `lensOf` and
  `pointOnPlane`. The part follows that camera when it moves.
