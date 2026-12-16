import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// [rgb] (0xRRGGBB), an sRGB colour as a swatch shows it, as a material's colour: opaque and in
/// linear light, as the renderer takes it, so the toy's paint matches its swatch.
vm.Vector4 colourOf(int rgb) => vm.Vector4(
  _linear((rgb >> 16) & 0xFF),
  _linear((rgb >> 8) & 0xFF),
  _linear(rgb & 0xFF),
  1,
);

double _linear(int channel) {
  final c = channel / 255;
  return c <= 0.04045
      ? c / 12.92
      : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

/// A new, unshared material of colour [rgb]: painted wood or plastic by default.
PhysicallyBasedMaterial toyMaterial(
  int rgb, {
  double roughness = 0.5,
  double metallic = 0.0,
}) => PhysicallyBasedMaterial()
  ..baseColorFactor = colourOf(rgb)
  ..roughnessFactor = roughness
  ..metallicFactor = metallic;

/// A node named [name] showing [geometry] in [material], placed at [at] and turned by [turn].
Node shape(
  String name,
  Geometry geometry,
  Material material, {
  vm.Vector3? at,
  vm.Quaternion? turn,
}) {
  final node = Node(name: name, mesh: Mesh(geometry, material));
  if (at != null) node.position = at;
  if (turn != null) node.rotation = turn;
  return node;
}

/// A turn of [degrees] about [axis].
vm.Quaternion turnAbout(vm.Vector3 axis, double degrees) =>
    vm.Quaternion.axisAngle(axis.normalized(), degrees * vm.degrees2Radians);
