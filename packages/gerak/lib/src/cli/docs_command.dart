import '../tools/docs.dart';
import 'args.dart';

/// The usage text `dart run gerak:docs` prints with a usage error.
const docsUsage = '''usage: dart run gerak:docs [name]
  name   an export (springTo), a class (Engine), or a member (Element.run or run)
  With no name, lists every documented name by file.''';

/// Prints the doc comment and signature of [args]' name, or lists the names. Returns the exit
/// code: 0 found, 1 no such name, 2 a usage error.
Future<int> docsCommand(
  List<String> args, {
  required StringSink out,
  required StringSink err,
  List<String> packages = const ['gerak', 'gerak_flutter', 'gerak_scene'],
}) async {
  final CommandArgs parsed;
  try {
    parsed = CommandArgs.parse(args);
  } on UsageError catch (error) {
    err
      ..writeln('gerak docs: $error')
      ..writeln(docsUsage);
    return 2;
  }
  if (parsed.words.length > 1) {
    err.writeln(docsUsage);
    return 2;
  }
  final entries = await packageDocs(packages);
  if (parsed.words.isEmpty) {
    String? library;
    for (final entry in entries) {
      if (entry.library != library) {
        library = entry.library;
        out.writeln(library);
      }
      out.writeln(
        '  ${entry.name}${entry.doc.isEmpty ? '' : '  ${entry.summary}'}',
      );
    }
    return 0;
  }
  final wanted = parsed.words.single;
  final found = findDocs(entries, wanted);
  if (found.isNotEmpty) {
    out.writeln(found.map((entry) => entry.toString()).join('\n\n'));
    return 0;
  }
  final names = [
    for (final entry in entries) ...[
      entry.name,
      for (final member in entry.members) member.name,
    ],
  ];
  err.writeln(
    'gerak docs: no entry for $wanted; closest: '
    '${closestNames(names, wanted).join(', ')}',
  );
  return 1;
}
