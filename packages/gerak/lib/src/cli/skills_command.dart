import 'dart:io';
import 'dart:isolate';

import 'args.dart';

/// The usage text `dart run gerak:skills` prints with a usage error.
const skillsUsage =
    '''usage: dart run gerak:skills [--dir .claude/skills] [--check]
  Installs the gerak agent skills into --dir (default .claude/skills), replacing the shipped
  skill folders byte for byte and leaving other folders alone.
  --check   change nothing; list each file that is missing, differs or extra, and exit 1 if any''';

/// The `skills` folder shipped with package:gerak.
Future<Directory?> shippedSkillsDir() async {
  final lib = await Isolate.resolvePackageUri(Uri.parse('package:gerak/'));
  if (lib == null) return null;
  final dir = Directory.fromUri(lib.resolve('../skills/'));
  return dir.existsSync() ? dir : null;
}

Map<String, File> _filesUnder(Directory root) {
  final files = <String, File>{};
  if (!root.existsSync()) return files;
  final base = root.absolute.uri.path;
  for (final entity in root.listSync(recursive: true)) {
    if (entity is File) {
      files[entity.absolute.uri.path.substring(base.length)] = entity;
    }
  }
  return files;
}

bool _sameBytes(File a, File b) {
  final x = a.readAsBytesSync();
  final y = b.readAsBytesSync();
  if (x.length != y.length) return false;
  for (var i = 0; i < x.length; i += 1) {
    if (x[i] != y[i]) return false;
  }
  return true;
}

/// Copies the gerak and gerak-check skills shipped with the package into a skills folder, or with
/// `--check` reports whether the installed copies still match. Returns the exit code.
Future<int> skillsCommand(
  List<String> args, {
  required StringSink out,
  required StringSink err,
  Directory? shipped,
}) async {
  final CommandArgs parsed;
  try {
    parsed = CommandArgs.parse(args, booleans: {'check'});
  } on UsageError catch (error) {
    err
      ..writeln('gerak skills: $error')
      ..writeln(skillsUsage);
    return 2;
  }
  if (parsed.words.isNotEmpty) {
    err.writeln(skillsUsage);
    return 2;
  }
  final source = shipped ?? await shippedSkillsDir();
  if (source == null) {
    err.writeln(
      'gerak skills: could not find the skills shipped with package:gerak',
    );
    return 2;
  }
  final target = Directory(parsed.values['dir'] ?? '.claude/skills');
  final shippedFiles = _filesUnder(source);
  final skillNames = {
    for (final path in shippedFiles.keys) path.split('/').first,
  };
  final installed = {
    for (final MapEntry(:key, :value) in _filesUnder(target).entries)
      if (skillNames.contains(key.split('/').first)) key: value,
  };
  final extra =
      installed.keys.where((path) => !shippedFiles.containsKey(path)).toList()
        ..sort();
  if (parsed.flags.contains('check')) {
    final lines = <String>[];
    for (final path in shippedFiles.keys.toList()..sort()) {
      final there = installed[path];
      if (there == null) {
        lines.add('missing $path');
      } else if (!_sameBytes(there, shippedFiles[path]!)) {
        lines.add('differs $path');
      }
    }
    lines.addAll(extra.map((path) => 'extra $path'));
    lines.forEach(out.writeln);
    return lines.isEmpty ? 0 : 1;
  }
  for (final path in extra) {
    installed[path]!.deleteSync();
  }
  for (final path in shippedFiles.keys.toList()..sort()) {
    final file = File('${target.path}/$path');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(shippedFiles[path]!.readAsBytesSync());
    out.writeln('wrote ${file.path}');
  }
  return 0;
}
