// What a toy's model may cost: the pieces a toy at rest is drawn in are its materials, as
// `JoinedPieces` joins those that share one.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/models/toy_glb.dart';

/// The names of the materials in the glTF binary [bytes].
List<String> _materialsOf(Uint8List bytes) {
  final length = ByteData.sublistView(bytes).getUint32(12, Endian.little);
  final gltf = jsonDecode(
    utf8.decode(Uint8List.sublistView(bytes, 20, 20 + length)),
  ) as Map<String, Object?>;
  return [
    for (final material in gltf['materials']! as List<Object?>)
      (material! as Map<String, Object?>)['name']! as String,
  ];
}

void main() {
  for (final toy in catalogue) {
    test(
      '${toy.id} has its paint and one palette for all its other colours',
      () {
        final bytes = File(modelAsset(toy.id)).readAsBytesSync();
        expect(
          _materialsOf(bytes),
          unorderedEquals(['paint', '${toy.id} palette']),
        );
      },
    );
  }
}
