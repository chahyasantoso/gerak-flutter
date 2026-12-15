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

Rest place, turn and scale are read on the first write. A key that leaves the pose puts the node
back. `custom` takes your own keys. `detach(keep: true)` leaves a placeholder at the node's index.

flutter_scene is pinned to 0.24.6, since it is still before 1.0. It draws with Flutter GPU, which
needs Flutter 3.47 or newer and `--enable-flutter-gpu` (or the runner setting, see the example).
Tests that draw need `flutter test --enable-impeller --enable-flutter-gpu`.

The example in `example/` has six blocks that fall in, turn on a turntable and move between a ring,
a tower and a wave, with a block lifted and spun on a lane of its own.
