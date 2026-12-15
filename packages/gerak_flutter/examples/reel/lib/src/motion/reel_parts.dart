import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/reel_script.dart';

/// The nodes the reel moves: one per part on screen. They outlive the timeline's builds, so the
/// widgets keep the same node however often a seek builds the scene again.
final class ReelParts {
  final List<GerakNode> letters = [
    for (final (i, char) in Script.letters.indexed)
      GerakNode(name: 'letter $i ($char)'),
  ];
  final GerakNode bar = GerakNode(name: 'bar');
  final GerakNode dot = GerakNode(name: 'dot');

  List<GerakNode> get all => [...letters, bar, dot];
}
