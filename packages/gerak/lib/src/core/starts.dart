/// An item kept with the time it starts.
final class StartEntry<T> {
  final double at;
  final T item;
  const StartEntry(this.at, this.item);
}

/// Items kept by the time they start, so the earliest is read in constant time.
final class Starts<T> {
  final List<StartEntry<T>> _heap = [];

  bool _before(int a, int b) =>
      a < _heap.length && b < _heap.length && _heap[a].at < _heap[b].at;

  void _swap(int a, int b) {
    final first = _heap[a];
    _heap[a] = _heap[b];
    _heap[b] = first;
  }

  void _siftDown(int start) {
    var i = start;
    while (true) {
      final left = 2 * i + 1;
      final right = left + 1;
      var least = i;
      if (_before(left, least)) least = left;
      if (_before(right, least)) least = right;
      if (least == i) return;
      _swap(i, least);
      i = least;
    }
  }

  void push(double at, T item) {
    _heap.add(StartEntry(at, item));
    var i = _heap.length - 1;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      if (!_before(i, parent)) break;
      _swap(i, parent);
      i = parent;
    }
  }

  /// The earliest item and its time, or null when none is kept.
  StartEntry<T>? first() => _heap.isEmpty ? null : _heap[0];

  /// Forgets the earliest item.
  void shift() {
    if (_heap.isEmpty) return;
    final last = _heap.removeLast();
    if (_heap.isEmpty) return;
    _heap[0] = last;
    _siftDown(0);
  }

  /// Drops every entry of [item] and restores the heap.
  void forget(T item) {
    final before = _heap.length;
    _heap.removeWhere((entry) => identical(entry.item, item));
    if (_heap.length == before) return;
    for (var i = (_heap.length >> 1) - 1; i >= 0; i -= 1) {
      _siftDown(i);
    }
  }
}
