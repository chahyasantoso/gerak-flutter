import 'package:gerak/gerak.dart';

/// One writer that forwards every write, cut, detach, flush and dispose to each of [writers] in order.
Writer<N> composeWriters<N>(List<Writer<N>> writers) => _Composed(writers);

final class _Composed<N> extends Writer<N> {
  final List<Writer<N>> writers;
  bool _disposed = false;

  @override
  bool get disposed => _disposed;
  _Composed(this.writers);

  @override
  void write(N node, Pose pose) {
    if (_disposed) throw StateError('gerak: write after dispose');
    for (final writer in writers) {
      writer.write(node, pose);
    }
  }

  @override
  void cut(N node) {
    for (final writer in writers) {
      writer.cut(node);
    }
  }

  @override
  void leaving(N node) {
    for (final writer in writers) {
      writer.leaving(node);
    }
  }

  @override
  void detach(N node, {bool keep = false}) {
    for (final writer in writers) {
      writer.detach(node, keep: keep);
    }
  }

  @override
  void flush() {
    for (final writer in writers) {
      writer.flush();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final writer in writers.toSet()) {
      writer.dispose();
    }
  }
}

/// One writer for nodes of two kinds: an [A] goes to [a], a [B] to [b], anything else throws.
/// Flush and dispose reach [a] then [b].
Writer<Object> routeWriters<A extends Object, B extends Object>(
  Writer<A> a,
  Writer<B> b,
) => _Routed(a, b);

final class _Routed<A extends Object, B extends Object> extends Writer<Object> {
  final Writer<A> a;
  final Writer<B> b;
  bool _disposed = false;

  @override
  bool get disposed => _disposed;
  _Routed(this.a, this.b);

  Never _unknown(Object node) => throw ArgumentError.value(
    node,
    'node',
    'gerak: no writer takes a ${node.runtimeType}',
  );

  @override
  void write(Object node, Pose pose) {
    if (_disposed) throw StateError('gerak: write after dispose');
    switch (node) {
      case final A node:
        a.write(node, pose);
      case final B node:
        b.write(node, pose);
      default:
        _unknown(node);
    }
  }

  @override
  void cut(Object node) {
    switch (node) {
      case final A node:
        a.cut(node);
      case final B node:
        b.cut(node);
      default:
        _unknown(node);
    }
  }

  @override
  void leaving(Object node) {
    switch (node) {
      case final A node:
        a.leaving(node);
      case final B node:
        b.leaving(node);
      default:
        _unknown(node);
    }
  }

  @override
  void detach(Object node, {bool keep = false}) {
    switch (node) {
      case final A node:
        a.detach(node, keep: keep);
      case final B node:
        b.detach(node, keep: keep);
      default:
        _unknown(node);
    }
  }

  @override
  void flush() {
    a.flush();
    b.flush();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    a.dispose();
    if (!identical(a, b)) b.dispose();
  }
}
