import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/motion/sack_stage.dart';

void main() {
  test(
    'a toy added while a present flies counts at once, the present as it lands',
    () {
      final badge = SackBadge(reduced: false);
      addTearDown(badge.dispose);

      // The first toy flies in as a present.
      badge.count(1, shown: false);
      expect(badge.shown.value, 0);

      // Two more taps meanwhile.
      badge
        ..count(2, shown: false)
        ..land(flying: 1);
      expect(badge.shown.value, 1);
      badge
        ..count(3, shown: false)
        ..land(flying: 1);
      expect(badge.shown.value, 2);

      // The present lands.
      badge.land();
      expect(badge.shown.value, 3);
      expect(badge.bumps.value, 3);
    },
  );
}
