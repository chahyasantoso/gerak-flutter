import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

/// One documented declaration: `name` or `Owner.member`, where it is, its signature and its doc.
final class DocEntry {
  final String name;

  /// The package and the file, such as `package:gerak/src/moves/springs.dart`.
  final String library;
  final String signature;
  final String doc;

  /// For a class, enum or extension: its documented members, in source order.
  final List<DocEntry> members;

  const DocEntry({
    required this.name,
    required this.library,
    required this.signature,
    required this.doc,
    this.members = const [],
  });

  /// The member's own name: `run` for `Element.run`.
  String get shortName => name.substring(name.lastIndexOf('.') + 1);

  /// The first sentence of the doc.
  String get summary {
    final flat = doc.replaceAll('\n', ' ').trim();
    final end = flat.indexOf(RegExp(r'\.(\s|$)'));
    return end < 0 ? flat : flat.substring(0, end + 1);
  }

  @override
  String toString() {
    final out = StringBuffer()
      ..writeln('$name  ($library)')
      ..writeln()
      ..writeln(_indent(signature))
      ..writeln();
    if (doc.isNotEmpty) out.writeln(doc);
    if (members.isNotEmpty) {
      out
        ..writeln()
        ..writeln('Members:');
      for (final member in members) {
        out.writeln('  ${member.signature}');
        if (member.doc.isNotEmpty) out.writeln('      ${member.summary}');
      }
    }
    return out.toString().trimRight();
  }
}

String _indent(String text) =>
    text.split('\n').map((line) => '  $line').join('\n');

final _ownerDeclaration = RegExp(
  r'^(?:(?:abstract|final|sealed|base|interface|mixin)\s+)*'
  r'(class|mixin|enum|extension type|extension)\s+(\w+)',
);
final _typedef = RegExp(r'^typedef\s+(\w+)');
final _getter = RegExp(r'\bget\s+(\w+)');
final _identifierAtEnd = RegExp(r'(\w+)\s*$');

/// [text] with a trailing type argument list, such as `<N>` or `<K, List<V>>`, taken off.
String _withoutTrailingGenerics(String text) {
  final end = text.trimRight();
  if (!end.endsWith('>')) return end;
  var depth = 0;
  for (var i = end.length - 1; i >= 0; i -= 1) {
    if (end[i] == '>') depth += 1;
    if (end[i] == '<') {
      depth -= 1;
      if (depth == 0) return end.substring(0, i).trimRight();
    }
  }
  return end;
}

/// The name of a function, method or constructor: the identifier before its parameter list,
/// skipping the parentheses of a `Function(...)` type.
String? _nameBeforeParameters(String line) {
  for (var i = line.indexOf('('); i >= 0; i = line.indexOf('(', i + 1)) {
    final before = _withoutTrailingGenerics(line.substring(0, i));
    final name = _identifierAtEnd.firstMatch(before)?.group(1);
    if (name == null) return null;
    if (name != 'Function') return name;
  }
  return null;
}

/// The name a declaration line declares, or null for one this parser skips.
String? _declaredName(String line) {
  final owner = _ownerDeclaration.firstMatch(line);
  if (owner != null) return owner.group(2);
  final typedef = _typedef.firstMatch(line);
  if (typedef != null) return typedef.group(1);
  final getter = _getter.firstMatch(line);
  if (getter != null && !line.contains('(')) return getter.group(1);
  final paren = line.indexOf('(');
  final equals = line.indexOf('=');
  final semicolon = line.indexOf(';');
  // A variable: `final springTo = Move(`, `const double x = 1;`, `final Pose to;`.
  final valueEnd = [equals, semicolon]
      .where((i) => i >= 0 && (paren < 0 || i < paren))
      .fold<int>(-1, (a, b) => a < 0 ? b : math.min(a, b));
  if (valueEnd >= 0) {
    return _identifierAtEnd
        .firstMatch(_withoutTrailingGenerics(line.substring(0, valueEnd)))
        ?.group(1);
  }
  // A function, method or constructor: the last identifier before its parameter list.
  if (paren >= 0) return _nameBeforeParameters(line);
  return null;
}

/// The declaration from [lines] starting at [start]: up to its body, initializer or end.
String _signatureFrom(List<String> lines, int start) {
  final parts = <String>[];
  var depth = 0;
  for (var i = start; i < lines.length && parts.length < 12; i += 1) {
    var line = lines[i].trimRight();
    final body = line.indexOf(RegExp(r'\s\{\s*$|=>|\s=\s'));
    var ends = false;
    if (body >= 0 && depth + _balance(line.substring(0, body)) <= 0) {
      line = line.substring(0, body).trimRight();
      ends = true;
    }
    if (line.endsWith(';')) ends = true;
    parts.add(i == start ? line.trimLeft() : line);
    depth += _balance(line);
    if (ends || (depth <= 0 && line.endsWith('{'))) break;
  }
  var text = parts.join('\n');
  // A move or other value made by a call: show what makes it, as `final springTo = Move<P>(…)`.
  final made = RegExp(
    r'^((?:final|const|var)\s+(?:[\w<>?, ]+\s+)?\w+\s*=\s*\w+(?:<[^(]*>)?)\(',
  ).firstMatch(lines[start].trim());
  if (made != null) return '${made.group(1)}(…)';
  if (text.endsWith('{')) text = text.substring(0, text.length - 1).trimRight();
  return text;
}

int _balance(String text) {
  var depth = 0;
  for (final char in text.split('')) {
    if (char == '(' || char == '[' || char == '{') depth += 1;
    if (char == ')' || char == ']' || char == '}') depth -= 1;
  }
  return depth;
}

/// The documented declarations of one Dart source file: top-level ones, and the members of each
/// class, enum or extension. Private names are left out.
List<DocEntry> docEntriesOf(String source, {String library = ''}) {
  final lines = source.split(RegExp(r'\r?\n'));
  final entries = <DocEntry>[];
  String? owner;
  List<DocEntry>? ownerMembers;
  var ownerIndex = -1;
  var doc = <String>[];

  void closeOwner() {
    if (owner != null && ownerIndex >= 0) {
      final open = entries[ownerIndex];
      entries[ownerIndex] = DocEntry(
        name: open.name,
        library: open.library,
        signature: open.signature,
        doc: open.doc,
        members: ownerMembers ?? const [],
      );
    }
    owner = null;
    ownerMembers = null;
    ownerIndex = -1;
  }

  for (var i = 0; i < lines.length; i += 1) {
    final line = lines[i];
    final trimmed = line.trimLeft();
    final indent = line.length - trimmed.length;
    if (trimmed.startsWith('///')) {
      doc.add(
        trimmed.length > 3 && trimmed[3] == ' '
            ? trimmed.substring(4)
            : trimmed.substring(3),
      );
      continue;
    }
    if (trimmed.startsWith('@')) continue;
    if (indent == 0 && line.startsWith('}')) {
      closeOwner();
      doc = [];
      continue;
    }
    if (trimmed.isEmpty || trimmed.startsWith('//')) {
      if (trimmed.isEmpty) doc = [];
      continue;
    }
    final topLevel = indent == 0;
    if (!topLevel && (owner == null || indent != 2)) {
      doc = [];
      continue;
    }
    // A long type can push the name onto the next line: `final Widget Function(…)?` then `builder;`.
    var startLine = i;
    var name = _declaredName(trimmed);
    if (name == null &&
        !trimmed.endsWith(';') &&
        !trimmed.endsWith('{') &&
        i + 1 < lines.length &&
        RegExp(r'^\s*\w+;$').hasMatch(lines[i + 1])) {
      name = lines[i + 1].trim().replaceAll(';', '');
      startLine = i;
      i += 1;
    }
    final ownerMatch = topLevel ? _ownerDeclaration.firstMatch(trimmed) : null;
    if (topLevel) closeOwner();
    if (name != null &&
        name != 'main' &&
        !name.startsWith('_') &&
        !trimmed.startsWith('import ') &&
        !trimmed.startsWith('export ') &&
        !trimmed.startsWith('part ') &&
        !trimmed.startsWith('library')) {
      final isOwnConstructor = !topLevel && name == owner;
      final entry = DocEntry(
        name: topLevel || isOwnConstructor ? name : '$owner.$name',
        library: library,
        signature: _signatureFrom(lines, startLine),
        doc: doc.join('\n').trim(),
      );
      if (topLevel) {
        entries.add(entry);
        if (ownerMatch != null && !trimmed.endsWith(';')) {
          owner = name;
          ownerMembers = [];
          ownerIndex = entries.length - 1;
        }
      } else if (!isOwnConstructor && (entry.doc.isNotEmpty || owner != null)) {
        if (!(ownerMembers ?? []).any((m) => m.name == entry.name)) {
          ownerMembers?.add(entry);
        }
      }
    }
    doc = [];
  }
  closeOwner();
  return entries;
}

/// Every documented declaration in the `lib` folder of each of [packages] that this program can
/// resolve, in file order.
Future<List<DocEntry>> packageDocs(List<String> packages) async {
  final entries = <DocEntry>[];
  for (final package in packages) {
    final libUri = await Isolate.resolvePackageUri(
      Uri.parse('package:$package/'),
    );
    if (libUri == null) continue;
    final dir = Directory.fromUri(libUri);
    if (!dir.existsSync()) continue;
    final files =
        dir
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final relative = file.uri.path.substring(dir.uri.path.length);
      entries.addAll(
        docEntriesOf(
          file.readAsStringSync(),
          library: 'package:$package/$relative',
        ),
      );
    }
  }
  return entries;
}

/// The entries named [wanted]: `name`, `Owner.member`, or a member's own name, top-level first.
List<DocEntry> findDocs(List<DocEntry> entries, String wanted) {
  final exact = <DocEntry>[];
  final byMember = <DocEntry>[];
  for (final entry in entries) {
    if (entry.name == wanted) exact.add(entry);
    for (final member in entry.members) {
      if (member.name == wanted) {
        exact.add(member);
      } else if (!wanted.contains('.') && member.shortName == wanted) {
        byMember.add(member);
      }
    }
  }
  return [...exact, ...byMember];
}

int _levenshtein(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i += 1) {
    final curr = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j += 1) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      curr[j] = math.min(
        math.min(prev[j] + 1, curr[j - 1] + 1),
        prev[j - 1] + cost,
      );
    }
    prev = curr;
  }
  return prev[b.length];
}

/// The [count] names closest to [wanted]: by prefix, then by substring, then by edit distance.
List<String> closestNames(
  Iterable<String> names,
  String wanted, {
  int count = 3,
}) {
  final needle = wanted.toLowerCase();
  final scored =
      [
        for (final name in {...names})
          (
            name: name,
            tier: name.toLowerCase().startsWith(needle)
                ? 0
                : name.toLowerCase().contains(needle)
                ? 1
                : 2,
            distance: _levenshtein(name.toLowerCase(), needle),
          ),
      ]..sort((a, b) {
        final byTier = a.tier.compareTo(b.tier);
        if (byTier != 0) return byTier;
        final byDistance = a.distance.compareTo(b.distance);
        return byDistance != 0 ? byDistance : a.name.compareTo(b.name);
      });
  return [for (final item in scored.take(count)) item.name];
}
