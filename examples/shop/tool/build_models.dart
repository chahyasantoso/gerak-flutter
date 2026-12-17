// Builds the toys' 3D models with Blender: runs each script in tool/blender (or the toys named)
// and writes assets/models/<toy>.glb.
//
//   dart run tool/build_models.dart          every toy
//   dart run tool/build_models.dart top      one toy
//
// It skips tool/blender/thumbs.py, which makes no model: it renders the toys' pictures in
// assets/thumbs from the models. Run it after a model or a colourway changes:
//
//   blender --background --factory-startup --python tool/blender/thumbs.py
//
// Blender comes from the BLENDER environment variable, or the usual install places.
import 'dart:io';

/// The scripts in tool/blender that make no model: the shared helpers and the toys' pictures.
const _notModels = {'toybox', 'thumbs'};

Future<void> main(List<String> args) async {
  final blender = _findBlender();
  if (blender == null) {
    stderr.writeln('No Blender found: set BLENDER to its executable.');
    exit(2);
  }
  final scripts =
      Directory('tool/blender')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.py'))
          .where((f) => !_notModels.contains(_nameOf(f)))
          .where((f) => args.isEmpty || args.any((name) => _nameOf(f) == name))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (scripts.isEmpty) {
    stderr.writeln('No toy scripts match ${args.join(', ')}.');
    exit(2);
  }
  var failed = 0;
  for (final script in scripts) {
    final result = await Process.run(blender, [
      '--background',
      '--factory-startup',
      '--python-exit-code',
      '1',
      '--python',
      script.path,
    ]);
    final lines = '${result.stdout}\n${result.stderr}'
        .split('\n')
        .where((line) => !line.startsWith('INFO ') && line.trim().isNotEmpty)
        .where((line) => !line.contains('| INFO:'));
    final ok = result.exitCode == 0;
    if (!ok) failed++;
    stdout.writeln('${ok ? 'ok  ' : 'FAIL'} ${_nameOf(script)}');
    for (final line in lines) {
      if (line.startsWith('Blender ') || line == 'Blender quit') continue;
      stdout.writeln('     $line');
    }
  }
  exit(failed == 0 ? 0 : 1);
}

String _nameOf(File script) =>
    script.uri.pathSegments.last.replaceAll('.py', '');

String? _findBlender() {
  final named = Platform.environment['BLENDER'];
  if (named != null && File(named).existsSync()) return named;
  final candidates = <String>[];
  if (Platform.isWindows) {
    final root = Directory(r'C:\Program Files\Blender Foundation');
    if (root.existsSync()) {
      final installs = root.listSync().whereType<Directory>().toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      candidates.addAll([for (final d in installs) '${d.path}\\blender.exe']);
    }
  } else if (Platform.isMacOS) {
    candidates.add('/Applications/Blender.app/Contents/MacOS/Blender');
  } else {
    candidates.addAll(['/usr/bin/blender', '/snap/bin/blender']);
  }
  for (final path in candidates) {
    if (File(path).existsSync()) return path;
  }
  final which = Process.runSync(Platform.isWindows ? 'where' : 'which', [
    'blender',
  ]);
  final found = '${which.stdout}'.trim().split('\n').first.trim();
  return found.isEmpty ? null : found;
}
