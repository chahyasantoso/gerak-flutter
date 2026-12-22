import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import 'checkout_stage.dart';
import 'order_motion.dart';

/// What the order page draws on its canvas: sparks, the sack and Santa's sleigh.
sealed class OrderThing {}

/// A star or snowflake thrown up from where Place order was; [tint] picks its colour.
final class OrderSpark extends OrderThing {
  final int tint;
  OrderSpark(this.tint);
}

/// The sack of toys, which hops into the sleigh.
final class OrderSack extends OrderThing {}

/// Santa's sleigh, which swoops down for the sack.
final class OrderSleigh extends OrderThing {}

/// The order page: "Merry Christmas!" letter by letter, the order number rolling in, and the
/// sleigh that comes for the sack (`orderWith`). It opens over the checkout's sheet once the
/// order goes through, and goes with the checkout.
final class OrderStage {
  final Engine<Object?> engine;
  final bool reduced;

  final GerakNode panel = GerakNode(name: 'order panel');
  final GerakNode label = GerakNode(name: 'order label');
  final GerakNode note = GerakNode(name: 'order note');
  final GerakNode home = GerakNode(name: 'order home');

  /// The title's letters, each with its own node.
  final TextSplit title = splitText(orderTitle, name: 'order letter');

  /// The order number's characters, each with its own node; null before an order goes through.
  TextSplit? get number => _number;
  TextSplit? _number;

  /// Numbers of orders gone by. The engine lets go of their nodes on its next frame, so they are
  /// disposed only at the next order, or with the stage.
  final List<TextSplit> _retired = [];

  final OrderSack sack = OrderSack();
  final OrderSleigh sleigh = OrderSleigh();

  late final MotionInputs _motion;

  OrderStage({required this.engine, required this.reduced}) {
    _motion = orderWith<Object?>(
      motionScene<Object?>(engine, (name, _) => _node(name)),
      calm: reduced,
    );
  }

  Object _node(String name) {
    switch (name) {
      case 'order panel':
        return panel;
      case 'order label':
        return label;
      case 'order note':
        return note;
      case 'order home':
        return home;
      case 'order sack':
        return sack;
      case 'order sleigh':
        return sleigh;
    }
    final at = name.lastIndexOf(' ');
    final index = int.tryParse(name.substring(at + 1));
    final kind = name.substring(0, at < 0 ? 0 : at);
    final number = _number;
    return switch ((kind, index)) {
      ('order letter', final i?) when i < title.pieces.length =>
        title.pieces[i].node,
      ('order digit', final i?)
          when number != null && i < number.pieces.length =>
        number.pieces[i].node,
      ('order spark', final i?) => OrderSpark(i % 4),
      _ => throw ArgumentError('order stage: no node named "$name"'),
    };
  }

  /// The order went through as [order]: its page starts over the checkout laid out as [layout].
  void placed(String order, CheckoutLayout layout) {
    _motion['clear']!(0.0);
    _retire();
    _number = splitText(order, name: 'order digit');
    final size = orderPanelSize(layout);
    _motion['start']!(size.width, size.height, layout.bottom);
  }

  /// The checkout is gone, and its order page with it.
  void gone() {
    _motion['clear']!(0.0);
    _retire();
  }

  /// Puts the current number aside, and disposes those whose nodes the engine has let go of.
  void _retire() {
    for (final split in _retired) {
      split.dispose();
    }
    _retired.clear();
    final number = _number;
    if (number != null) _retired.add(number);
    _number = null;
  }

  void dispose() {
    _motion['clear']!(0.0);
    _number?.dispose();
    for (final split in _retired) {
      split.dispose();
    }
    title.dispose();
    for (final node in [panel, label, note, home]) {
      node.dispose();
    }
  }
}

/// The order page's size: the checkout's sheet below its header.
({double width, double height}) orderPanelSize(CheckoutLayout layout) => (
  width: layout.width,
  height: layout.height - layout.sheetTop - checkoutHeaderHeight,
);
