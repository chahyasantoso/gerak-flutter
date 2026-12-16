/// What a toy is filed under; the shop's chips filter by it.
enum ToyCategory {
  vehicles('Vehicles'),
  classics('Classics'),
  windUps('Wind-ups');

  final String label;
  const ToyCategory(this.label);
}

/// One paint a toy comes in: its name and its colour as 0xRRGGBB.
final class Colourway {
  final String name;
  final int rgb;
  const Colourway(this.name, this.rgb);
}

/// A size a toy comes in, and what it adds to the price, in cents.
final class ToySize {
  final String name;
  final int extra;
  const ToySize(this.name, this.extra);
}

/// A toy on sale. Prices are in cents.
final class Toy {
  final String id;
  final String name;
  final ToyCategory category;
  final int price;
  final String ages;
  final String blurb;
  final List<Colourway> colourways;
  final List<ToySize> sizes;

  const Toy({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.ages,
    required this.blurb,
    required this.colourways,
    required this.sizes,
  });

  /// The price of one in size [size], in cents.
  int priceFor(int size) => price + sizes[size].extra;

  @override
  String toString() => 'Toy($id)';
}

/// Every toy, in shelf order. Each category's toys sit next to each other, so the toys a filter
/// shows always stand side by side on the shelf.
const catalogue = <Toy>[
  Toy(
    id: 'digger',
    name: 'Dig-It Digger',
    category: ToyCategory.vehicles,
    price: 3400,
    ages: '3+',
    blurb: 'A chunky digger that scoops and tips. Tap the snow beside it to dig there.',
    colourways: [
      Colourway('Sunflower', 0xF2B632),
      Colourway('Tomato', 0xE5533D),
      Colourway('Sky', 0x4A90D9),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 800)],
  ),
  Toy(
    id: 'train',
    name: 'Figure-Eight Train',
    category: ToyCategory.vehicles,
    price: 4200,
    ages: '3+',
    blurb: 'A wooden engine that loops its own figure-eight track, puffing as it goes.',
    colourways: [
      Colourway('Cherry', 0xC8323C),
      Colourway('Forest', 0x2E7D4F),
      Colourway('Navy', 0x2B4C7E),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 1000)],
  ),
  Toy(
    id: 'top',
    name: 'Whirl Top',
    category: ToyCategory.classics,
    price: 1200,
    ages: '3+',
    blurb: 'Give it a twist: it hums, leans and wobbles before it settles.',
    colourways: [
      Colourway('Coral', 0xF27B5B),
      Colourway('Teal', 0x2BA39A),
      Colourway('Plum', 0x8A4F9E),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 400)],
  ),
  Toy(
    id: 'rings',
    name: 'Stacking Rings',
    category: ToyCategory.classics,
    price: 1800,
    ages: '1+',
    blurb:
        'Five soft rings to stack, topple and stack again, on a weighted base.',
    colourways: [
      Colourway('Rainbow', 0xF2B632),
      Colourway('Pastel', 0xF3B6C8),
      Colourway('Ocean', 0x3C8DBC),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 600)],
  ),
  Toy(
    id: 'robot',
    name: 'Wind-up Robot',
    category: ToyCategory.windUps,
    price: 2400,
    ages: '6+',
    blurb:
        'Turn the key and it marches round, jumps and reaches for snowflakes.',
    colourways: [
      Colourway('Silver', 0xB8C2CC),
      Colourway('Mint', 0x8FD6B8),
      Colourway('Tangerine', 0xF39237),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 600)],
  ),
];

/// The toy with [id]; throws a [StateError] for an id the catalogue does not have.
Toy toyById(String id) => catalogue.firstWhere(
  (toy) => toy.id == id,
  orElse: () => throw StateError('no toy "$id" in the catalogue'),
);

/// The toys a filter shows, in shelf order: every toy for null.
List<Toy> toysIn(ToyCategory? category) => category == null
    ? catalogue
    : [
        for (final toy in catalogue)
          if (toy.category == category) toy,
      ];

/// [cents] as dollars, as "$34.00".
String formatPrice(int cents) {
  final whole = cents ~/ 100;
  final part = (cents % 100).toString().padLeft(2, '0');
  return '\$$whole.$part';
}
