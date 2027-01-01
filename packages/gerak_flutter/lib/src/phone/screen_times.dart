/// Pictures shown on the screen for one SurfaceFlinger layer.
final class ShownPictures {
  /// Screen refresh period.
  final Duration refresh;

  /// Actual present times, sorted ascending, with no duplicates.
  final List<Duration> times;

  /// Creates a set of shown pictures.
  const ShownPictures({required this.refresh, required this.times});
}

/// Sentinel value SurfaceFlinger writes for a picture that has not been shown yet.
const _pendingPresentNs = 9223372036854775807;

/// Extracts layer names belonging to [app] from `dumpsys SurfaceFlinger --list`.
List<String> parseAppLayers(String output, String app) {
  final marker = '$app/';
  final layers = <String>[];
  for (final rawLine in _splitLines(output)) {
    var line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('RequestedLayerState{')) {
      line = line.substring('RequestedLayerState{'.length);
    }
    final parentIndex = line.indexOf(' parentId');
    if (parentIndex != -1) {
      line = line.substring(0, parentIndex);
    }
    final braceIndex = line.indexOf('}');
    if (braceIndex != -1) {
      line = line.substring(0, braceIndex);
    }
    line = line.trim();
    if (line.contains(marker)) {
      layers.add(line);
    }
  }
  return layers;
}

/// Parses `dumpsys SurfaceFlinger --latency` output into [ShownPictures].
ShownPictures parseLatency(String output) {
  final lines = _splitLines(output);
  Duration? refresh;
  final seen = <Duration>{};

  for (final rawLine in lines) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (refresh == null) {
      final periodNs = int.tryParse(line);
      if (periodNs == null || periodNs <= 0) continue;
      refresh = Duration(microseconds: (periodNs / 1000).round());
      continue;
    }
    final parts = line.split('\t');
    if (parts.length < 3) continue;
    final actualNs = int.tryParse(parts[1].trim());
    if (actualNs == null || actualNs <= 0 || actualNs == _pendingPresentNs) {
      continue;
    }
    seen.add(Duration(microseconds: (actualNs / 1000).round()));
  }

  final times = seen.toList()..sort();
  return ShownPictures(refresh: refresh ?? Duration.zero, times: times);
}

/// Joins several reads of actual present times without duplicates, optionally from [from] on.
List<Duration> mergeShownTimes(
  Iterable<List<Duration>> reads, {
  Duration? from,
}) {
  final seen = <Duration>{};
  for (final read in reads) {
    for (final time in read) {
      if (from != null && time < from) continue;
      seen.add(time);
    }
  }
  return seen.toList()..sort();
}

List<String> _splitLines(String text) =>
    text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
