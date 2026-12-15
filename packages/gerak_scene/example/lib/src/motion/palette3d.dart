import 'package:vector_math/vector_math.dart' as vm;

/// The blocks' colours, in linear RGBA as flutter_scene's materials take them.
abstract final class Palette3d {
  static final List<vm.Vector4> blocks = [
    vm.Vector4(0.95, 0.42, 0.18, 1),
    vm.Vector4(0.98, 0.78, 0.20, 1),
    vm.Vector4(0.30, 0.78, 0.45, 1),
    vm.Vector4(0.20, 0.62, 0.95, 1),
    vm.Vector4(0.55, 0.38, 0.92, 1),
    vm.Vector4(0.92, 0.32, 0.55, 1),
  ];

  static vm.Vector4 block(int index) => blocks[index % blocks.length];
}
