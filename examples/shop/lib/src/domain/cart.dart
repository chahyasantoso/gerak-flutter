import 'catalogue.dart';

/// The most of one line a cart holds.
const maxQuantity = 9;

/// One line of the cart: a toy in one colourway and size, and how many.
final class CartLine {
  final String toyId;
  final int colourway;
  final int size;
  final int quantity;

  const CartLine({
    required this.toyId,
    this.colourway = 0,
    this.size = 0,
    this.quantity = 1,
  });

  /// What makes two lines the same line: the toy, its colourway and its size.
  String get key => '$toyId/$colourway/$size';

  Toy get toy => toyById(toyId);

  /// The line's price, in rupiah.
  int get total => toy.priceFor(size) * quantity;

  CartLine withQuantity(int quantity) => CartLine(
    toyId: toyId,
    colourway: colourway,
    size: size,
    quantity: quantity,
  );

  @override
  bool operator ==(Object other) =>
      other is CartLine && other.key == key && other.quantity == quantity;

  @override
  int get hashCode => Object.hash(key, quantity);

  @override
  String toString() => 'CartLine($key x$quantity)';
}

/// The cart: its lines in the order they were first added. Every change returns a new cart.
final class Cart {
  final List<CartLine> lines;

  const Cart([this.lines = const []]);

  bool get isEmpty => lines.isEmpty;

  /// How many toys, counting each line's quantity.
  int get count => lines.fold(0, (sum, line) => sum + line.quantity);

  /// The price of everything, in rupiah.
  int get subtotal => lines.fold(0, (sum, line) => sum + line.total);

  /// The line with [key], or null.
  CartLine? lineOf(String key) {
    for (final line in lines) {
      if (line.key == key) return line;
    }
    return null;
  }

  /// Adds [line]: to the line that is the same toy, colourway and size if there is one (up to
  /// [maxQuantity]), or as a new line at the end.
  Cart add(CartLine line) {
    final same = lineOf(line.key);
    if (same == null) return Cart(List.unmodifiable([...lines, line]));
    return setQuantity(line.key, same.quantity + line.quantity);
  }

  /// Takes the line with [key] out; the same cart when there is none.
  Cart remove(String key) => lineOf(key) == null
      ? this
      : Cart(
          List.unmodifiable([
            for (final line in lines)
              if (line.key != key) line,
          ]),
        );

  /// Puts [line] back at [index], as it was before it was taken out; the same cart when it holds
  /// that line already.
  Cart restore(CartLine line, int index) => lineOf(line.key) != null
      ? this
      : Cart(
          List.unmodifiable(
            [...lines]..insert(index.clamp(0, lines.length), line),
          ),
        );

  /// Sets the quantity of the line with [key], at most [maxQuantity]; 0 or less takes it out.
  Cart setQuantity(String key, int quantity) {
    if (quantity <= 0) return remove(key);
    final capped = quantity > maxQuantity ? maxQuantity : quantity;
    final line = lineOf(key);
    if (line == null || line.quantity == capped) return this;
    return Cart(
      List.unmodifiable([
        for (final other in lines)
          other.key == key ? other.withQuantity(capped) : other,
      ]),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! Cart || other.lines.length != lines.length) return false;
    for (var i = 0; i < lines.length; i++) {
      if (other.lines[i] != lines[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(lines);
}
