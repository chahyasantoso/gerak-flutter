/// One item of the list: a stable [id] and the text it shows.
final class ListItem {
  final int id;
  final String title;

  const ListItem(this.id, this.title);

  /// Item [id] with a title from a fixed list, so a run of the demo is the same every time.
  factory ListItem.numbered(int id) =>
      ListItem(id, _titles[(id - 1) % _titles.length]);

  @override
  bool operator ==(Object other) =>
      other is ListItem && other.id == id && other.title == title;

  @override
  int get hashCode => Object.hash(id, title);

  @override
  String toString() => 'ListItem($id, $title)';
}

const _titles = [
  'Water the plants',
  'Call the bank',
  'Book the dentist',
  'Buy rice',
  'Fix the bike light',
  'Send the invoice',
  'Back up the laptop',
  'Return the library books',
  'Pay the internet bill',
  'Clean the fan',
  'Reply to the landlord',
  'Charge the power bank',
  'Plan the weekend',
  'Renew the passport',
  'Sort the photos',
  'Order printer ink',
];
