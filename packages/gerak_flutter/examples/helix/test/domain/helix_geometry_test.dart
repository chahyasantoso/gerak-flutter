import 'package:flutter_test/flutter_test.dart';
import 'package:helix/src/domain/helix_geometry.dart';

void main() {
  const helix = HelixGeometry(
    radius: 200,
    step: 30,
    rise: 50,
    tilt: 0,
    reach: 4,
  );

  test('puts the front card at the centre, largest and fully shown', () {
    final pose = helix.poseAt(0);
    expect(pose['x'], 0);
    expect(pose['y'], 0);
    expect(pose['depth'], 0);
    expect(pose['rotateY'], 0);
    expect(pose['scale'], closeTo(1.12, 1e-9));
    expect(pose['opacity'], 1);
  });

  test('a quarter turn on is out at the side, facing out, and behind', () {
    final pose = helix.poseAt(3); // 3 items of 30 degrees
    expect(pose['x'], closeTo(200, 1e-9));
    expect(pose['depth'], closeTo(-200, 1e-9));
    expect(pose['rotateY'], 90);
    expect(pose['y'], -150); // later cards climb
  });

  test('half a turn on is straight behind, the deepest', () {
    final behind = helix.poseAt(6);
    expect(behind['x'], closeTo(0, 1e-9));
    expect(behind['depth'], closeTo(-400, 1e-9));
  });

  test('fades out toward reach, and shows nothing past it', () {
    expect(
      helix.poseAt(2)['opacity'],
      greaterThan(helix.poseAt(3)['opacity']!),
    );
    expect(helix.poseAt(4)['opacity'], 0);
    expect(helix.shows(3.9), isTrue);
    expect(helix.shows(-4), isFalse);
  });

  test('later cards sit higher: card 2 above card 1', () {
    expect(helix.poseAt(1)['y']!, lessThan(helix.poseAt(0)['y']!));
    expect(helix.poseAt(-1)['y']!, greaterThan(helix.poseAt(0)['y']!));
  });

  test('a lean lifts the coils behind and brings the top forward', () {
    const leaning = HelixGeometry(
      radius: 200,
      step: 30,
      rise: 50,
      tilt: 20,
      reach: 4,
    );
    final flat = helix.poseAt(1);
    final leant = leaning.poseAt(1);
    expect(leant['y'], lessThan(flat['y']!));
    expect(leant['depth'], greaterThan(flat['depth']!));
    // A card straight behind the front sits higher on screen than the front.
    expect(leaning.poseAt(6)['y']!, lessThan(helix.poseAt(6)['y']!));
    expect(leant['rotateX'], -20);
  });

  test('lists only the indices shown around a spin, inside the list', () {
    expect(helix.shownAround(0, 20), [0, 1, 2, 3]);
    expect(helix.shownAround(10, 20), [7, 8, 9, 10, 11, 12, 13]);
    expect(helix.shownAround(10.5, 20), [7, 8, 9, 10, 11, 12, 13, 14]);
    expect(helix.shownAround(19, 20), [16, 17, 18, 19]);
  });

  test('one turn holds 360 / step items', () {
    expect(helix.itemsPerTurn, 12);
  });

  test('a phase of a full turn comes back to the same pose', () {
    final at = helix.poseAt(1.5);
    final round = helix.poseAt(1.5, phase: 360);
    for (final key in ['x', 'y', 'depth', 'scale', 'opacity']) {
      expect(round[key], closeTo(at[key]!, 1e-9), reason: key);
    }
    // Half a turn puts the front card straight behind.
    expect(helix.poseAt(0, phase: 180)['depth'], closeTo(-400, 1e-9));
    expect(helix.poseAt(0, phase: 180)['scale'], 1);
  });
}
