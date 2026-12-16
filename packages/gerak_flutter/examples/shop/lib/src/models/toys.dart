import 'package:flutter/services.dart' show AssetBundle;

import '../domain/catalogue.dart';
import 'digger.dart';
import 'rings.dart';
import 'robot.dart';
import 'top.dart';
import 'toy_glb.dart';
import 'toy_model.dart';
import 'train.dart';

/// What the app adds to each toy's Blender file in assets/models, by toy id.
const toySpecs = <String, ToySpec>{
  'digger': diggerSpec,
  'train': trainSpec,
  'top': topSpec,
  'rings': ringsSpec,
  'robot': robotSpec,
};

/// [toy]'s model from its Blender file, in its first colourway. Needs Flutter GPU, as every mesh
/// does.
Future<ToyModel> loadToy(Toy toy, {AssetBundle? bundle}) async {
  final spec = toySpecs[toy.id];
  if (spec == null) throw StateError('toy "${toy.id}" has no model');
  final model = await loadToyModel(toy.id, spec, bundle: bundle);
  return model..paintWith(toy.colourways.first.rgb);
}
