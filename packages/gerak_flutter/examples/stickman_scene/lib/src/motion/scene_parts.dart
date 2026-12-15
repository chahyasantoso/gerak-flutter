import 'package:gerak_flutter/gerak_flutter.dart';

/// The stickman's nodes: the rig at his hip, which carries everything, and one per limb, each
/// turning about its own joint inside the limb that carries it.
final class StickmanParts {
  final GerakNode rig = GerakNode(name: 'rig');
  final GerakNode torso = GerakNode(name: 'torso');
  final GerakNode head = GerakNode(name: 'head');
  final GerakNode scarf = GerakNode(name: 'scarf');
  final GerakNode frontThigh = GerakNode(name: 'front thigh');
  final GerakNode frontShin = GerakNode(name: 'front shin');
  final GerakNode backThigh = GerakNode(name: 'back thigh');
  final GerakNode backShin = GerakNode(name: 'back shin');
  final GerakNode frontUpperArm = GerakNode(name: 'front upper arm');
  final GerakNode frontForearm = GerakNode(name: 'front forearm');
  final GerakNode backUpperArm = GerakNode(name: 'back upper arm');
  final GerakNode backForearm = GerakNode(name: 'back forearm');

  /// Every node, the rig first.
  List<GerakNode> get all => [
    rig,
    torso,
    head,
    scarf,
    frontThigh,
    frontShin,
    backThigh,
    backShin,
    frontUpperArm,
    frontForearm,
    backUpperArm,
    backForearm,
  ];
}

/// The nodes the scene moves: one per part on screen. They outlive the timeline's builds, so the
/// widgets keep the same node however often a seek builds the scene again.
final class SceneParts {
  /// How many specks of dust puff up on landing.
  static const dustCount = 6;

  // The first scene, the night grid.
  final GerakNode label1 = GerakNode(name: 'label 1');
  final GerakNode caption1 = GerakNode(name: 'caption 1');
  final GerakNode portal = GerakNode(name: 'portal');
  final GerakNode leapTrail = GerakNode(name: 'leap trail');

  // The wipe between them, and the second scene, the golden horizon.
  final GerakNode wipe = GerakNode(name: 'wipe');
  final GerakNode scene2 = GerakNode(name: 'scene 2');
  final GerakNode sun = GerakNode(name: 'sun');
  final GerakNode label2 = GerakNode(name: 'label 2');
  final GerakNode caption2 = GerakNode(name: 'caption 2');
  final GerakNode ribbon = GerakNode(name: 'ribbon');
  final GerakNode comet = GerakNode(name: 'comet');

  // The stickman above both scenes, so he crosses the wipe, and the dust he kicks up.
  final StickmanParts man = StickmanParts();
  final List<GerakNode> dust = [
    for (var i = 0; i < dustCount; i++) GerakNode(name: 'dust $i'),
  ];

  /// The curtain back to the first scene.
  final GerakNode curtain = GerakNode(name: 'curtain');

  List<GerakNode> get all => [
    label1,
    caption1,
    portal,
    leapTrail,
    wipe,
    scene2,
    sun,
    label2,
    caption2,
    ribbon,
    comet,
    ...man.all,
    ...dust,
    curtain,
  ];
}
