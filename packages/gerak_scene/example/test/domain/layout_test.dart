import 'package:blocks/src/domain/layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every layout gives every block a full, finite pose', () {
    for (final layout in Layout.values) {
      for (var i = 0; i < 6; i++) {
        final slot = slotOf(layout, i, 6);
        expect(
          slot.keys,
          unorderedEquals(['x', 'y', 'z', 'rotateX', 'rotateY', 'scale']),
        );
        expect(
          slot.values.every((v) => v.isFinite),
          isTrue,
          reason: '$layout $i',
        );
      }
    }
  });

  test('the ring spaces blocks evenly on a circle', () {
    for (var i = 0; i < 6; i++) {
      final slot = slotOf(Layout.ring, i, 6);
      final radius = slot['x']! * slot['x']! + slot['z']! * slot['z']!;
      expect(radius, closeTo(2.2 * 2.2, 1e-9));
      expect(slot['rotateY'], closeTo(-60.0 * i, 1e-9));
    }
  });

  test('the tower stacks upward and the wave runs left to right', () {
    for (var i = 1; i < 6; i++) {
      expect(
        slotOf(Layout.tower, i, 6)['y']!,
        greaterThan(slotOf(Layout.tower, i - 1, 6)['y']!),
      );
      expect(
        slotOf(Layout.wave, i, 6)['x']!,
        greaterThan(slotOf(Layout.wave, i - 1, 6)['x']!),
      );
    }
  });

  test('a picked slot is the slot, raised and grown', () {
    final slot = slotOf(Layout.wave, 2, 6);
    final picked = pickedSlotOf(Layout.wave, 2, 6);
    expect(picked['y'], closeTo(slot['y']! + 0.7, 1e-9));
    expect(picked['scale'], closeTo(slot['scale']! * 1.3, 1e-9));
    expect(picked['x'], slot['x']);
  });

  test('a block outside the list throws', () {
    expect(() => slotOf(Layout.ring, 6, 6), throwsRangeError);
    expect(() => slotOf(Layout.ring, -1, 6), throwsRangeError);
  });
}
