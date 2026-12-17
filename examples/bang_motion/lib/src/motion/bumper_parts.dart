import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/bumper_script.dart';

/// The nodes the bumper moves: one per part on screen. They outlive the timeline's builds, so the
/// widgets keep the same node however often a seek builds the scene again.
final class BumperParts {
  final GerakNode scene = GerakNode(name: 'scene');
  final GerakNode badge = GerakNode(name: 'badge');
  final List<GerakNode> letters = [
    for (final (i, char) in Script.letters.indexed)
      GerakNode(name: 'letter $i ($char)'),
  ];
  final GerakNode bar = GerakNode(name: 'bar');
  final GerakNode dot = GerakNode(name: 'dot');
  final List<GerakNode> pills = [
    for (final tag in Script.tags) GerakNode(name: 'pill $tag'),
  ];

  List<GerakNode> get all => [scene, badge, ...letters, bar, dot, ...pills];
}
