import 'package:flutter/widgets.dart';

import '../motion/product_stage.dart' show cardNameSize;
import 'look.dart';

// The shop's type, as its home page sets it: Fraunces (the serif) for page titles, toy names and
// money; its italic for the friendly line under a title; small spaced capitals for labels, as the
// topic index has. Roboto, the theme's own, stays for buttons, fields, choices and body text.

/// A page's title: "Your sack", "Checkout".
TextStyle titleStyle(Color colour, {double size = 26}) => TextStyle(
  fontFamily: serif,
  fontSize: size,
  fontWeight: FontWeight.w600,
  letterSpacing: -0.02 * size,
  height: 1.1,
  color: colour,
);

/// The friendly line under a title: "2 toys for Christmas".
TextStyle lineStyle(Color colour, {double size = 14}) => TextStyle(
  fontFamily: serif,
  fontStyle: FontStyle.italic,
  fontSize: size,
  height: 1.3,
  color: colour,
);

/// A toy's name, or another name in a list.
TextStyle nameStyle(Color colour, {double size = 16}) => TextStyle(
  fontFamily: serif,
  fontSize: size,
  fontWeight: FontWeight.w600,
  letterSpacing: -0.2,
  height: 1.2,
  color: colour,
);

/// A toy's name on its page of the shop front.
TextStyle cardNameStyle(Color colour) => TextStyle(
  fontFamily: serif,
  fontSize: cardNameSize,
  fontWeight: FontWeight.w600,
  letterSpacing: -0.4,
  height: 1.15,
  color: colour,
);

/// Money, its digits all one width, so a rolling price keeps its place.
TextStyle moneyStyle(Color colour, {double size = 16}) => TextStyle(
  fontFamily: serif,
  fontSize: size,
  fontWeight: FontWeight.w600,
  height: 1.2,
  color: colour,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The sack's subtotal and the checkout's total, which lifts out of it: the same, so the flight
/// lands on a match.
TextStyle totalStyle(Color colour) => moneyStyle(colour, size: 23);

/// A label's small spaced capitals; the words are written in capitals ([Label] does it).
TextStyle labelStyle(Color colour, {double size = 12}) => TextStyle(
  fontSize: size,
  fontWeight: FontWeight.w600,
  letterSpacing: 1.8,
  color: colour,
);

/// A label in small spaced capitals: "SUBTOTAL", "WHERE IT GOES". It is read out as [text] is
/// written, not spelt out; [header] marks a section's heading for screen readers.
class Label extends StatelessWidget {
  final String text;
  final Color colour;
  final double size;
  final bool header;
  final TextAlign? textAlign;

  const Label(
    this.text, {
    super.key,
    required this.colour,
    this.size = 12,
    this.header = false,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    header: header,
    label: text,
    excludeSemantics: true,
    child: Text(
      text.toUpperCase(),
      textAlign: textAlign,
      style: labelStyle(colour, size: size),
    ),
  );
}
