import 'cart.dart';

/// The steps of checking out, in order.
enum CheckoutStep { delivery, payment, review }

/// How the sack travels to the door, and what that costs in rupiah.
enum Delivery {
  sleigh(title: 'Sleigh express', when: 'By Christmas Eve', price: 59000),
  reindeer(title: 'Reindeer post', when: 'In 5 to 7 days', price: 0);

  /// The delivery's name, as it is shown; not to be mixed up with the enum's own `name`.
  final String title;
  final String when;
  final int price;

  const Delivery({
    required this.title,
    required this.when,
    required this.price,
  });
}

/// How the order is paid: by card, or with QRIS, the QR code any Indonesian bank or e-wallet
/// app pays.
enum PayBy {
  card(title: 'Card', detail: 'Visa, Mastercard'),
  qris(title: 'QRIS', detail: 'Bank or e-wallet');

  final String title;
  final String detail;

  const PayBy({required this.title, required this.detail});
}

/// What gift wrap adds, in rupiah.
const giftWrapPrice = 25000;

/// The longest gift note, in letters.
const giftNoteLength = 120;

/// How long placing an order takes, in ms. There is no shop behind it: it only waits.
const placingMs = 1200;

/// A card number that passes the check, for the field's hint.
const testCardNumber = '4242424242424242';

/// A field of the checkout's form, on its [step].
enum Field {
  name(CheckoutStep.delivery),
  address(CheckoutStep.delivery),
  town(CheckoutStep.delivery),
  postcode(CheckoutStep.delivery),
  giftNote(CheckoutStep.delivery),
  cardNumber(CheckoutStep.payment),
  cardName(CheckoutStep.payment),
  expiry(CheckoutStep.payment),
  cvv(CheckoutStep.payment);

  final CheckoutStep step;

  const Field(this.step);
}

/// What the person checking out filled in and chose.
final class CheckoutForm {
  /// Each field's text; a field left out is empty.
  final Map<Field, String> values;
  final Delivery delivery;
  final bool giftWrap;
  final PayBy payBy;

  const CheckoutForm({
    this.values = const {},
    this.delivery = Delivery.sleigh,
    this.giftWrap = false,
    this.payBy = PayBy.card,
  });

  /// The text of [field].
  String operator [](Field field) => values[field] ?? '';

  CheckoutForm withValue(Field field, String value) =>
      copyWith(values: {...values, field: value});

  CheckoutForm copyWith({
    Map<Field, String>? values,
    Delivery? delivery,
    bool? giftWrap,
    PayBy? payBy,
  }) => CheckoutForm(
    values: values ?? this.values,
    delivery: delivery ?? this.delivery,
    giftWrap: giftWrap ?? this.giftWrap,
    payBy: payBy ?? this.payBy,
  );

  /// The fields [step] asks for: the gift note only with gift wrap, and the card's only when it
  /// pays.
  List<Field> fieldsOf(CheckoutStep step) => [
    for (final field in Field.values)
      if (field.step == step &&
          (field != Field.giftNote || giftWrap) &&
          (field.step != CheckoutStep.payment || payBy == PayBy.card))
        field,
  ];

  @override
  bool operator ==(Object other) =>
      other is CheckoutForm &&
      other.delivery == delivery &&
      other.giftWrap == giftWrap &&
      other.payBy == payBy &&
      Field.values.every((field) => other[field] == this[field]);

  @override
  int get hashCode => Object.hash(
    delivery,
    giftWrap,
    payBy,
    Object.hashAll(Field.values.map((f) => this[f])),
  );

  @override
  String toString() =>
      'CheckoutForm(${delivery.name}, giftWrap: $giftWrap, ${payBy.name}, $values)';
}

/// What is wrong with [value] in [field], in words for the person filling it in; null when it is
/// fine. A card's expiry is checked against [today]: a card works to the end of its month.
String? problemOf(Field field, String value, {required DateTime today}) {
  final text = value.trim();
  switch (field) {
    case Field.name:
      return text.isEmpty ? 'Enter your name' : null;
    case Field.address:
      return text.isEmpty ? 'Enter the street and number' : null;
    case Field.town:
      return text.isEmpty ? 'Enter your town' : null;
    case Field.postcode:
      if (text.isEmpty) return 'Enter your postcode';
      return RegExp(r'^[A-Za-z0-9][A-Za-z0-9 -]{1,8}[A-Za-z0-9]$')
              .hasMatch(text)
          ? null
          : 'Use letters and digits';
    case Field.giftNote:
      return text.length > giftNoteLength
          ? 'At most $giftNoteLength letters'
          : null;
    case Field.cardNumber:
      final digits = digitsOf(text);
      if (digits.isEmpty) return 'Enter the card number';
      if (digits.length != 16) return 'A card number has 16 digits';
      return luhn(digits) ? null : 'Check the card number';
    case Field.cardName:
      return text.isEmpty ? 'Enter the name on the card' : null;
    case Field.expiry:
      if (text.isEmpty) return 'Enter the expiry date';
      final match = RegExp(r'^(\d{2})\s*/\s*(\d{2})$').firstMatch(text);
      if (match == null) return 'Use MM/YY';
      final month = int.parse(match[1]!);
      final year = 2000 + int.parse(match[2]!);
      if (month < 1 || month > 12) return 'Use MM/YY';
      if (year < today.year || (year == today.year && month < today.month)) {
        return 'This card has expired';
      }
      return null;
    case Field.cvv:
      if (text.isEmpty) return 'Enter the CVV';
      return RegExp(r'^\d{3}$').hasMatch(text) ? null : 'Enter 3 digits';
  }
}

/// The fields of [step] that are wrong, in the form's order, each with what is wrong with it.
Map<Field, String> problemsOf(
  CheckoutForm form,
  CheckoutStep step, {
  required DateTime today,
}) => {
  for (final field in form.fieldsOf(step))
    field: ?problemOf(field, form[field], today: today),
};

/// The furthest step [form] lets the person go to: the first one with something wrong in it, or
/// the last.
CheckoutStep furthestStep(CheckoutForm form, {required DateTime today}) =>
    CheckoutStep.values.firstWhere(
      (step) => problemsOf(form, step, today: today).isNotEmpty,
      orElse: () => CheckoutStep.values.last,
    );

/// What the order costs in rupiah: the sack's toys, the delivery and the gift wrap.
int totalOf(Cart cart, CheckoutForm form) =>
    cart.subtotal + form.delivery.price + (form.giftWrap ? giftWrapPrice : 0);

/// The digits in [text].
String digitsOf(String text) => text.replaceAll(RegExp(r'\D'), '');

/// Whether [digits] pass the check every card number passes (Luhn's): every second digit from the
/// right doubled, the digits of it all summed, and the sum a whole number of tens.
bool luhn(String digits) {
  if (digits.isEmpty || digitsOf(digits) != digits) return false;
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    var digit = digits.codeUnitAt(digits.length - 1 - i) - 0x30;
    if (i.isOdd) {
      digit *= 2;
      if (digit > 9) digit -= 9;
    }
    sum += digit;
  }
  return sum % 10 == 0;
}

/// [digits] in groups of four, as a card shows them.
String cardGroups(String digits) => [
  for (var i = 0; i < digits.length; i += 4)
    digits.substring(i, i + 4 > digits.length ? digits.length : i + 4),
].join(' ');

/// A made-up order number, "TB-" and six letters and digits worked out from the sack and the
/// name, so the same order always has the same number.
String orderNumberOf(Cart cart, CheckoutForm form) {
  const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final key =
      '${cart.lines.map((line) => '${line.key}x${line.quantity}').join(',')}'
      '|${form[Field.name].trim().toLowerCase()}|${form.delivery.name}|${form.giftWrap}';
  // FNV-1a, 32 bits: the same in every Dart, unlike String.hashCode.
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  final out = StringBuffer('TB-');
  for (var i = 0; i < 6; i++) {
    out.write(letters[hash % letters.length]);
    hash = (hash ~/ letters.length) ^ (i * 0x9E37);
  }
  return out.toString();
}

/// Checking out: the step it is on, the form, the problems shown, and the order once placed.
final class Checkout {
  final CheckoutStep step;
  final CheckoutForm form;

  /// The problems shown: a step's problems show once the person tries to go past it, and each
  /// goes as soon as its field is fixed.
  final Map<Field, String> problems;

  /// The day a card's expiry is checked against.
  final DateTime today;

  /// Whether the order's QRIS code shows, waiting to be paid.
  final bool scanning;

  /// Whether the order is being placed: by card, or once its QRIS code is paid.
  final bool placing;

  /// The order's number once it is placed; null before.
  final String? order;

  const Checkout({
    required this.today,
    this.step = CheckoutStep.delivery,
    this.form = const CheckoutForm(),
    this.problems = const {},
    this.scanning = false,
    this.placing = false,
    this.order,
  });

  Checkout copyWith({
    CheckoutStep? step,
    CheckoutForm? form,
    Map<Field, String>? problems,
    bool? scanning,
    bool? placing,
    String? order,
  }) => Checkout(
    today: today,
    step: step ?? this.step,
    form: form ?? this.form,
    problems: problems ?? this.problems,
    scanning: scanning ?? this.scanning,
    placing: placing ?? this.placing,
    order: order ?? this.order,
  );

  @override
  bool operator ==(Object other) =>
      other is Checkout &&
      other.step == step &&
      other.form == form &&
      other.today == today &&
      other.scanning == scanning &&
      other.placing == placing &&
      other.order == order &&
      other.problems.length == problems.length &&
      problems.entries.every((e) => other.problems[e.key] == e.value);

  @override
  int get hashCode => Object.hash(
    step,
    form,
    today,
    scanning,
    placing,
    order,
    Object.hashAllUnordered(problems.entries.map((e) => (e.key, e.value))),
  );

  @override
  String toString() =>
      'Checkout(${step.name}, $form, problems: $problems, scanning: $scanning, placing: $placing, order: $order)';
}
