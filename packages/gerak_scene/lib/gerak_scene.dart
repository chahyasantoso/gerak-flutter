/// gerak for flutter_scene: a writer that moves 3D [Node]s from gerak poses, one that draws many
/// small pictures among them, a skeleton driven by
/// a gerak rig, and a lens that lets gerak's 3D math agree with the camera.
library;

export 'src/lens.dart' show lensOf, pointOnPlane;
export 'src/scene_sprite_writer.dart' show SceneSpriteWriter;
export 'src/scene_writer.dart' show ScenePropertyWriter, SceneWriter;
export 'src/rig_skeleton.dart' show RigSkeleton, jointNamed, rigSkeleton;
export 'src/view_part.dart' show cameraOnPart, partInWholeDots;
