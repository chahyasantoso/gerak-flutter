import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../motion/shop_stage.dart';

/// Compact opt-in frame-timing and 3D render HUD shown when compiled with
/// `--dart-define=PERF_HUD=true`.
class PerfHud extends StatefulWidget {
  const PerfHud({super.key});

  @override
  State<PerfHud> createState() => _PerfHudState();
}

class _PerfHudState extends State<PerfHud> {
  final Stopwatch _window = Stopwatch();
  final List<double> _buildsMs = [];
  final List<double> _rastersMs = [];

  double _fps = 0;
  double _avgBuildMs = 0;
  double _p95BuildMs = 0;
  double _avgRasterMs = 0;
  double _p95RasterMs = 0;

  @override
  void initState() {
    super.initState();
    _window.start();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!mounted) return;
    for (final timing in timings) {
      _buildsMs.add(timing.buildDuration.inMicroseconds / 1000.0);
      _rastersMs.add(timing.rasterDuration.inMicroseconds / 1000.0);
    }
    final elapsedMs = _window.elapsedMilliseconds;
    if (elapsedMs < 500 || _buildsMs.isEmpty) return;

    final fps = _buildsMs.length * 1000.0 / elapsedMs;
    final buildStats = _summarize(_buildsMs);
    final rasterStats = _summarize(_rastersMs);
    _buildsMs.clear();
    _rastersMs.clear();
    _window
      ..reset()
      ..start();

    setState(() {
      _fps = fps;
      _avgBuildMs = buildStats.avg;
      _p95BuildMs = buildStats.p95;
      _avgRasterMs = rasterStats.avg;
      _p95RasterMs = rasterStats.p95;
    });
  }

  static ({double avg, double p95}) _summarize(List<double> samples) {
    if (samples.isEmpty) return (avg: 0, p95: 0);
    var sum = 0.0;
    for (final value in samples) {
      sum += value;
    }
    final sorted = List<double>.of(samples)..sort();
    final idx = ((sorted.length - 1) * 0.95).round().clamp(
      0,
      sorted.length - 1,
    );
    return (avg: sum / sorted.length, p95: sorted[idx]);
  }

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<ShopStage>();
    final displayHz = View.of(context).display.refreshRate;
    final shelf = stage.scene;
    final shelfStats = shelf?.renderStats.latest;
    final shelfCounters = shelfStats?.counters;
    final shelfTris = shelfCounters == null ? 0 : shelfCounters.vertices ~/ 3;
    final stand = stage.standScene;
    final standStats = stage.standTicking.value
        ? stand?.renderStats.latest
        : null;
    final standCounters = standStats?.counters;

    final fpsLabel = _fps > 0 ? _fps.toStringAsFixed(0) : '--';
    final rateLabel = displayHz > 0
        ? '$fpsLabel/${displayHz.round()}Hz'
        : '$fpsLabel FPS';
    final maxFps = stage.shelfMaxFps.value;
    final pacing = !stage.shelfTicking.value
        ? 'paused'
        : maxFps == null
        ? 'live'
        : '${maxFps.toStringAsFixed(0)}fps';

    final buffer = StringBuffer()
      ..write(
        '$rateLabel  ui ${_avgBuildMs.toStringAsFixed(1)}/${_p95BuildMs.toStringAsFixed(1)}ms'
        '  gpu ${_avgRasterMs.toStringAsFixed(1)}/${_p95RasterMs.toStringAsFixed(1)}ms',
      );
    if (shelf != null) {
      final shelfCpuMs = (shelfStats?.cpuMicros ?? 0) / 1000.0;
      buffer.write(
        '\n3D:${shelfCounters?.draws ?? 0}d ${(shelfTris / 1000).toStringAsFixed(1)}k'
        '  cpu:${shelfCpuMs.toStringAsFixed(1)}ms'
        '  x${shelf.adaptiveRenderScale.toStringAsFixed(2)}'
        '  ${shelf.effectiveAntiAliasingMode.name}'
        '  pace:${shelf.pacedFrameCount} ($pacing)',
      );
    }
    if (stage.standTicking.value && stand != null) {
      final standCpuMs = (standStats?.cpuMicros ?? 0) / 1000.0;
      buffer.write(
        '\nStand:${standCounters?.draws ?? 0}d'
        '  cpu:${standCpuMs.toStringAsFixed(1)}ms'
        '  x${stand.adaptiveRenderScale.toStringAsFixed(2)}'
        '  ${stand.effectiveAntiAliasingMode.name}'
        '  pace:${stand.pacedFrameCount}',
      );
    }

    return Positioned(
      left: 8,
      top: 8,
      child: SafeArea(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xBB0D1321),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: Text(
                  buffer.toString(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    height: 1.25,
                    color: Color(0xFFE8F5E9),
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
