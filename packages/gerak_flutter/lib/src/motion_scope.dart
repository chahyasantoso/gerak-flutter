import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Engine, MotionPolicy;

/// Syncs [engine]'s [MotionPolicy] with the ambient [MediaQueryData.disableAnimations] setting, or
/// applies an explicit [policy] override.
///
/// Place this above the widgets driven by [engine] so platform reduced-motion changes update
/// [Engine.policy] live without wiring `MediaQuery` manually.
class GerakMotionScope extends StatefulWidget {
  /// The engine whose [Engine.policy] is kept in sync.
  final Engine<Object?> engine;

  /// Optional explicit policy override; when null, follows
  /// `MediaQuery.maybeDisableAnimationsOf(context) ?? false`.
  final MotionPolicy? policy;

  /// The widget subtree below this scope.
  final Widget child;

  /// Creates a scope that keeps [engine]'s [MotionPolicy] in sync with [policy] or the ambient
  /// reduced-motion preference.
  const GerakMotionScope({
    super.key,
    required this.engine,
    this.policy,
    required this.child,
  });

  @override
  State<GerakMotionScope> createState() => _GerakMotionScopeState();
}

class _GerakMotionScopeState extends State<GerakMotionScope> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(GerakMotionScope old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final effective =
        widget.policy ??
        ((MediaQuery.maybeDisableAnimationsOf(context) ?? false)
            ? MotionPolicy.reduced
            : MotionPolicy.full);
    if (widget.engine.policy != effective) {
      widget.engine.policy = effective;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
