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

/// How many models [loadShopModels] loads, as the loading page counts them: the shelf, each toy,
/// and the present with its twin as one.
final shopModelCount = catalogue.length + 2;

/// Loads the shelf and every toy in the catalogue, from [bundle] or the app's assets, calling
/// [loadedOne] as each of the [shopModelCount] is in. Needs Flutter GPU. Each call makes new
/// models.
Future<ShopModels> loadShopModels({
  AssetBundle? bundle,
  void Function()? loadedOne,
}) async {
  final shelf = await loadShelf(bundle: bundle);
  loadedOne?.call();
  final toys = <String, ToyModel>{};
  for (final toy in catalogue) {
    toys[toy.id] = await loadToy(toy, bundle: bundle);
    loadedOne?.call();
  }
  final present = await loadPresent(bundle: bundle);
  final presentTwin = await loadPresent(bundle: bundle);
  loadedOne?.call();
  return ShopModels(shelf, toys, present: present, presentTwin: presentTwin);
}
