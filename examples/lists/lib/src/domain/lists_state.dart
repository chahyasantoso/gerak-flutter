import 'list_item.dart';

/// The three ways the demo shows the same items.
enum Section {
  /// A plain `ListView` whose items spring in when built and are thrown out when deleted.
  animated('Animated', 'Items in and out'),

  /// A `ListView` whose items tilt, shrink and fade by their distance to the middle.
  coverFlow('Cover flow', 'Poses from scrolling'),

  /// The items on a 3D helix, turned by a real scroll view.
  helix('Helix', 'Native scroll physics');

  final String label;
  final String title;

  const Section(this.label, this.title);
}

/// Everything the demo's state machine holds: the section shown, the items in order, the items on
/// their way out, and the id the next new item gets.
final class ListsState {
  final Section section;
  final List<ListItem> items;

  /// Items thrown out but not gone yet: they stay in [items], and take no taps, until their exit
  /// ends.
  final Set<int> leaving;
  final int nextId;

  const ListsState({
    required this.section,
    required this.items,
    this.leaving = const {},
    required this.nextId,
  });

  /// [count] items numbered from 1, in the first section.
  factory ListsState.initial({int count = 12}) => ListsState(
    section: Section.animated,
    items: [for (var id = 1; id <= count; id++) ListItem.numbered(id)],
    nextId: count + 1,
  );

  int indexOf(int id) => items.indexWhere((item) => item.id == id);

  /// The ids of the items after [index], in order.
  List<int> idsAfter(int index) => [
    for (final item in items.skip(index + 1)) item.id,
  ];

  ListsState copyWith({
    Section? section,
    List<ListItem>? items,
    Set<int>? leaving,
    int? nextId,
  }) => ListsState(
    section: section ?? this.section,
    items: items ?? this.items,
    leaving: leaving ?? this.leaving,
    nextId: nextId ?? this.nextId,
  );
}
