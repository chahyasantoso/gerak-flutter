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

/// A size a toy comes in, and what it adds to the price, in rupiah.
final class ToySize {
  final String name;
  final int extra;
  const ToySize(this.name, this.extra);
}

/// A spot on a toy that the product page labels and explains: [label] is the name its model gives
/// the spot (a "hotspot <label>" node, see lib/src/models/toy_glb.dart), [detail] a line about it.
final class ToyFeature {
  final String label;
  final String detail;
  const ToyFeature(this.label, this.detail);
}

/// A toy on sale. Prices are in whole rupiah.
final class Toy {
  final String id;
  final String name;
  final ToyCategory category;
  final int price;
  final String ages;
  final String blurb;
  final List<Colourway> colourways;
  final List<ToySize> sizes;

  /// The spots its product page labels, in the order the page lists them.
  final List<ToyFeature> features;

  const Toy({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.ages,
    required this.blurb,
    required this.colourways,
    required this.sizes,
    required this.features,
  });

  /// The price of one in size [size], in rupiah.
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
    price: 349000,
    ages: '3+',
    blurb: 'A chunky digger that scoops and tips. Tap the snow beside it to dig there.',
    colourways: [
      Colourway('Sunflower', 0xF2B632),
      Colourway('Tomato', 0xE5533D),
      Colourway('Sky', 0x4A90D9),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 79000)],
    features: [
      ToyFeature(
        'Boom',
        'A long boom on real joints: it bends at the elbow and at the wrist.',
      ),
      ToyFeature(
        'Bucket',
        'Toothed and deep, it scoops a load of snow and tips it out again.',
      ),
      ToyFeature(
        'Tracks',
        'Chunky rubber tracks that grip a snowy floor and turn on the spot.',
      ),
    ],
  ),
  Toy(
    id: 'train',
    name: 'Figure-Eight Train',
    category: ToyCategory.vehicles,
    price: 429000,
    ages: '3+',
    blurb: 'A wooden engine that loops its own figure-eight track, puffing as it goes.',
    colourways: [
      Colourway('Cherry', 0xC8323C),
      Colourway('Forest', 0x2E7D4F),
      Colourway('Navy', 0x2B4C7E),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 99000)],
    features: [
      ToyFeature('Chimney', 'Puffs a little cloud of steam as it goes round.'),
      ToyFeature(
        'Wooden wheels',
        'Beech wheels on steel axles: smooth, quiet and hard to wear out.',
      ),
      ToyFeature(
        'Figure-eight track',
        'Its own track in one piece, crossing over itself on a bridge.',
      ),
    ],
  ),
  Toy(
    id: 'top',
    name: 'Whirl Top',
    category: ToyCategory.classics,
    price: 129000,
    ages: '3+',
    blurb: 'Give it a twist: it hums, leans and wobbles before it settles.',
    colourways: [
      Colourway('Coral', 0xF27B5B),
      Colourway('Teal', 0x2BA39A),
      Colourway('Plum', 0x8A4F9E),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 39000)],
    features: [
      ToyFeature(
        'Twist handle',
        'A turned handle just right for small fingers to twist.',
      ),
      ToyFeature(
        'Painted beech',
        'Solid beech, painted by hand in bright bands.',
      ),
      ToyFeature(
        'Steel tip',
        'A hard steel point that spins for a long time on any table.',
      ),
    ],
  ),
  Toy(
    id: 'rings',
    name: 'Stacking Rings',
    category: ToyCategory.classics,
    price: 189000,
    ages: '1+',
    blurb:
        'Five soft rings to stack, topple and stack again, on a weighted base.',
    colourways: [
      Colourway('Rainbow', 0xF2B632),
      Colourway('Pastel', 0xF3B6C8),
      Colourway('Ocean', 0x3C8DBC),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 59000)],
    features: [
      ToyFeature('Wobbly cap', 'A round cap that rocks on top of the peg.'),
      ToyFeature(
        'Soft rings',
        'Five soft rings that never hurt when the tower falls.',
      ),
      ToyFeature(
        'Weighted base',
        'A heavy base, so the tower stays up when it is bumped.',
      ),
    ],
  ),
  Toy(
    id: 'robot',
    name: 'Wind-up Robot',
    category: ToyCategory.windUps,
    price: 249000,
    ages: '6+',
    blurb:
        'Turn the key and it marches round, jumps and reaches for snowflakes.',
    colourways: [
      Colourway('Silver', 0xB8C2CC),
      Colourway('Mint', 0x8FD6B8),
      Colourway('Tangerine', 0xF39237),
    ],
    sizes: [ToySize('Standard', 0), ToySize('Large', 59000)],
    features: [
      ToyFeature(
        'Wind-up key',
        'Turn it a few times and let go: no batteries needed.',
      ),
      ToyFeature(
        'Blinking eyes',
        'Two round eyes that look about as it walks.',
      ),
      ToyFeature(
        'Waddling legs',
        'Legs on little cranks that waddle it along.',
      ),
    ],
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

/// [rupiah] as Indonesia writes it, with a dot between each three digits: "Rp349.000".
String formatPrice(int rupiah) {
  final digits = '${rupiah.abs()}';
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write('.');
    grouped.write(digits[i]);
  }
  return '${rupiah < 0 ? '-' : ''}Rp$grouped';
}
