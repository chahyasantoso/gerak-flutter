import 'package:flutter_test/flutter_test.dart';
import 'package:lists/src/domain/list_geometry.dart';

void main() {
  const geometry = ListGeometry(extent: 100);

  test('pads the list so the first and last items can reach the middle', () {
    expect(geometry.padding(600), 250);
    expect(geometry.padding(50), 0);
  });

  test("an item's distance to the middle is its place less the scroll", () {
    expect(geometry.distance(0, 0), 0);
    expect(geometry.distance(3, 100), 200);
    expect(geometry.distance(1, 250), -150);
  });

  test('level, full size and opaque in the middle', () {
    final pose = geometry.poseAt(0, 600);
    expect(pose['rotateX'], 0);
    expect(pose['scale'], 1);
    expect(pose['opacity'], 1);
    expect(pose['perspective'], geometry.perspective);
  });

  test(
    'tilts the other way on each side, and is smaller and fainter at the edge',
    () {
      final below = geometry.poseAt(300, 600);
      final above = geometry.poseAt(-300, 600);
      expect(below['rotateX'], -geometry.tilt);
      expect(above['rotateX'], geometry.tilt);
      expect(below['scale'], closeTo(geometry.edgeScale, 1e-9));
      expect(below['opacity'], closeTo(geometry.edgeOpacity, 1e-9));
    },
  );

  test('holds the edge pose beyond the edge', () {
    expect(geometry.poseAt(900, 600), geometry.poseAt(300, 600));
  });
}
