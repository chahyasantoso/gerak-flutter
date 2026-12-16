import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/domain/catalogue.dart';

/// The names of the nodes in the glTF binary at [path], read from its JSON chunk.
List<String> nodeNames(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  final length = data.getUint32(12, Endian.little);
  final json = utf8.decode(bytes.sublist(20, 20 + length));
  final nodes = (jsonDecode(json) as Map<String, Object?>)['nodes'] as List;
  return [for (final node in nodes) (node as Map)['name'] as String? ?? ''];
}

// A product page pins each feature's label to the model's "hotspot <label>" node, so every feature
// in the catalogue needs one in its toy's model, and the shelf needs its turntable.
void main() {
  for (final toy in catalogue) {
    test('${toy.id}: each feature has its hotspot in the model', () {
      final names = nodeNames('assets/models/${toy.id}.glb');
      for (final feature in toy.features) {
        expect(names, contains('hotspot ${feature.label}'));
      }
    });
  }

  test('the shelf has its turntable', () {
    expect(nodeNames('assets/models/shelf.glb'), contains('turntable'));
  });
}
