import '../domain/shop_effect.dart';

/// What the controller hands each effect to; the stages implement it.
abstract interface class ShopMotion {
  void play(ShopEffect effect);
}
