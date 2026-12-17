/// What the scene should show for an event.
sealed class LandscapeEffect {
  const LandscapeEffect();
}

/// Shift the far layers against the pointer: [nx] and [ny] run from -1 to 1 across the scene.
final class Parallax extends LandscapeEffect {
  final double nx, ny;
  const Parallax(this.nx, this.ny);

  @override
  bool operator ==(Object other) =>
      other is Parallax && other.nx == nx && other.ny == ny;

  @override
  int get hashCode => Object.hash(nx, ny);

  @override
  String toString() => 'Parallax($nx, $ny)';
}

/// A water ring at [x], [y] in the lake's own pixels, larger nearer the viewer.
final class Ring extends LandscapeEffect {
  final double x, y, size;
  const Ring(this.x, this.y, this.size);

  @override
  bool operator ==(Object other) =>
      other is Ring && other.x == x && other.y == y && other.size == size;

  @override
  int get hashCode => Object.hash(x, y, size);

  @override
  String toString() => 'Ring($x, $y, $size)';
}

/// A gust of wind: the bamboo, lanterns and birds swing, and the pelican pulls a wheelie.
final class Gust extends LandscapeEffect {
  const Gust();

  @override
  bool operator ==(Object other) => other is Gust;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'Gust()';
}
