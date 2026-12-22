import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show PausableTime;

/// Pauses its bound [PausableTime] signals while an ancestor [TickerMode] disables tickers
/// (such as offstage tabs or covered routes) and resumes only the ones it paused when tickers
/// are re-enabled or the scope leaves the tree.
class GerakTickerScope extends StatefulWidget {
  /// The pausable times governed by this scope.
  ///
  /// Only times that are running when [TickerMode] disables tickers are paused by this scope;
  /// any time already paused by the application remains paused when tickers resume.
  final List<PausableTime> times;

  /// The widget subtree below this scope.
  final Widget child;

  /// Binds [times] to the ambient [TickerMode] around [child].
  const GerakTickerScope({super.key, required this.times, required this.child});

  @override
  State<GerakTickerScope> createState() => _GerakTickerScopeState();
}

class _GerakTickerScopeState extends State<GerakTickerScope> {
  final Set<PausableTime> _pausedByScope = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(TickerMode.valuesOf(context).enabled);
  }

  @override
  void didUpdateWidget(GerakTickerScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _releaseRemovedTimes();
    _sync(TickerMode.getValuesNotifier(context).value.enabled);
  }

  @override
  void dispose() {
    _resumePausedByScope();
    super.dispose();
  }

  void _sync(bool enabled) {
    if (enabled) {
      _resumePausedByScope();
    } else {
      _pauseRunningTimes(widget.times);
    }
  }

  void _pauseRunningTimes(List<PausableTime> times) {
    for (final time in times) {
      if (time.running) {
        time.pause();
        _pausedByScope.add(time);
      }
    }
  }

  void _releaseRemovedTimes() {
    if (_pausedByScope.isEmpty) return;
    final activeTimes = widget.times.toSet();
    final removed = [
      for (final time in _pausedByScope)
        if (!activeTimes.contains(time)) time,
    ];
    for (final time in removed) {
      _pausedByScope.remove(time);
      time.resume();
    }
  }

  void _resumePausedByScope() {
    if (_pausedByScope.isEmpty) return;
    final toResume = _pausedByScope.toList(growable: false);
    _pausedByScope.clear();
    for (final time in toResume) {
      time.resume();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
