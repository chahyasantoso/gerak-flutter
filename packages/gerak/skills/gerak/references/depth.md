# 3D-looking scenes with gerak in Flutter

The widget writer reads `x`, `y`, `depth`, `perspective`, `rotate`, `rotateX`, `rotateY`, `scale`, `scaleX` and
`scaleY`, so a `Moved` widget can sit and turn in 3D. There is no 3D engine here (no meshes or lights): each node is a
flat widget placed in 3D, which is enough for cards on a helix, a flip, a cover flow or a deck.

- **Paint order:** put the moved widgets in a `DepthStack`, which paints them far to near by each pose's `depth` every
  frame. A plain `Stack` paints in list order, so a card behind can draw over one in front.
- **One vanishing point:** wrap the `DepthStack` in one `Perspective(distance: 800)`. Do not give each card its own
  perspective, or they stop sharing a camera.
- **Placement as math in the move:** put a card on a helix with `x = r * sin(angle)`, `depth = r * cos(angle)`,
  `rotateY` facing out, all from one value (the turn) so every card agrees. Use `engine.derive` for a pose that
  follows other elements, and a `follow` run for one that follows a value.
- **Hit testing:** a tap reaches a `Moved` where it is drawn, as long as its ancestors' boxes hold that point. Give
  the `DepthStack` the whole scene's size.
- **Real 3D models** (glTF, lights) go through flutter_scene and `package:gerak_scene`'s `SceneWriter`, with
  `rigSkeleton` for a skinned model's joints.
- **Screen and scene points:** `project3d` puts a scene point on screen and `unproject3d` brings a screen point back
  at a depth; `viewSize3d` gives what a depth's view covers. With flutter_scene, read the camera with `lensOf(camera)`,
  and find where a tap meets a plane with `pointOnPlane`. Do not write your own projection math.

Look up: `DepthStack`, `Perspective`, `poseTransform`, `Engine.derive`, `follow`, `Engine.value`, `project3d`,
`unproject3d`, `viewSize3d`, `lensOf`, `pointOnPlane`.
