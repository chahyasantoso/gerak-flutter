import 'flavour.dart';

/// One cookie: a serial number that stays its identity, and its flavour.
final class Cookie {
  final int id;
  final Flavour flavour;

  const Cookie({required this.id, required this.flavour});

  @override
  bool operator ==(Object other) =>
      other is Cookie && other.id == id && other.flavour == flavour;

  @override
  int get hashCode => Object.hash(id, flavour);

  @override
  String toString() => 'Cookie($id, ${flavour.name})';
}
