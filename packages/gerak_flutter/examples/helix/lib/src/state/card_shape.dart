import 'package:flutter/foundation.dart';

/// How the cards are drawn: flat panels, or bent round the helix.
enum CardShape { flat, curved }

/// The card shape in use; the Flat and Curved switch changes it.
final class CardShapeChoice extends ChangeNotifier {
  CardShape _shape;

  CardShapeChoice([this._shape = CardShape.curved]);

  CardShape get shape => _shape;

  void toggle() {
    _shape = _shape == CardShape.curved ? CardShape.flat : CardShape.curved;
    notifyListeners();
  }
}
