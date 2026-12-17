import 'package:flutter/services.dart' show AssetBundle;

import '../domain/catalogue.dart';
import 'present_model.dart';
import 'shelf_model.dart';
import 'toy_model.dart';
import 'toys.dart';

/// Every 3D model the shop shows: the Christmas shelf, each toy by id, and the present a toy goes
/// into the sack in, twice: one on the turntable, and its twin that flies over the page.
final class ShopModels {
  final ShelfModel shelf;
  final Map<String, ToyModel> toys;
  final PresentModel? present;
  final PresentModel? presentTwin;

  const ShopModels(this.shelf, this.toys, {this.present, this.presentTwin});
}

/// Loads the shelf and every toy in the catalogue, from [bundle] or the app's assets. Needs
/// Flutter GPU. Each call makes new models.
Future<ShopModels> loadShopModels({AssetBundle? bundle}) async {
  final shelf = await loadShelf(bundle: bundle);
  final toys = <String, ToyModel>{};
  for (final toy in catalogue) {
    toys[toy.id] = await loadToy(toy, bundle: bundle);
  }
  return ShopModels(
    shelf,
    toys,
    present: await loadPresent(bundle: bundle),
    presentTwin: await loadPresent(bundle: bundle),
  );
}
