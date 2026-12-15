import 'layout.dart';

/// Where the demo is.
sealed class BlocksState {
  final int count;
  const BlocksState(this.count);
}

/// The 3D engine is still loading its shaders, so nothing can draw yet.
final class Loading extends BlocksState {
  const Loading(super.count);
}

/// The blocks are on screen in [layout], with block [picked] lifted, or none.
final class Showing extends BlocksState {
  final Layout layout;
  final int? picked;
  const Showing(super.count, {required this.layout, this.picked});
}
