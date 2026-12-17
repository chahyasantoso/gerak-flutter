// Loads the present's model through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/models/materials.dart';
import 'package:shop/src/models/present_model.dart';

import '../support/shop_tests.dart';
import '../support/toys.dart';

void main() {
  final noGpu = setUpGpu();
  testWidgets(
    'the present has a box, a lid with the bow on it, and takes a colour',
    (tester) async {
      if (noGpu() case final missing?) {
        return markTestSkipped('needs Flutter GPU: $missing');
      }
      final present = (await tester.runAsync(
        () => loadPresent(bundle: DiskBundle()),
      ))!;
      expect(present.box.name, 'box');
      expect(present.lid.name, 'lid');
      expect(present.bow.name, 'bow');
      bool under(Node node, Node parent) {
        for (Node? up = node.parent; up != null; up = up.parent) {
          if (identical(up, parent)) return true;
        }
        return false;
      }

      expect(
        under(present.bow, present.lid),
        isTrue,
        reason: 'the bow rides on the lid',
      );
      expect(
        under(present.lid, present.box),
        isFalse,
        reason: 'the lid comes off',
      );
      // The box and the lid take the paint; the ribbon and the bow stay gold.
      expect(present.paint, isNotEmpty);
      present.paintWith(0x2E7D4F);
      final green = colourOf(0x2E7D4F);
      for (final material in present.paint) {
        expect(material.baseColorFactor.r, closeTo(green.r, 1e-6));
        expect(material.baseColorFactor.g, closeTo(green.g, 1e-6));
        expect(material.baseColorFactor.b, closeTo(green.b, 1e-6));
      }
    },
  );
}
