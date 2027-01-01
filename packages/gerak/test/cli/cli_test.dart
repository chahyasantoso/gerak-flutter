import 'dart:convert';
import 'dart:io';

import 'package:gerak/cli.dart';
import 'package:test/test.dart';

const _fixtures = 'test/cli/fixtures';

Future<({int code, String out, String err})> _run(
  Future<int> Function(
    List<String>, {
    required StringSink out,
    required StringSink err,
  })
  command,
  List<String> args,
) async {
  final out = StringBuffer();
  final err = StringBuffer();
  final code = await command(args, out: out, err: err);
  return (code: code, out: '$out', err: '$err');
}

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('gerak_cli_test_'));
  tearDown(() => temp.deleteSync(recursive: true));

  File copyAs(String fixture, String name) =>
      File('$_fixtures/$fixture').copySync('${temp.path}/$name');

  group('check', () {
    test('a clean motion exits 0 and prints the JSON report', () async {
      final result = await _run(checkCommand, [
        '$_fixtures/box_motion.dart',
        '$_fixtures/box_script.json',
      ]);
      expect(result.err, isEmpty);
      expect(result.code, 0);
      final report = jsonDecode(result.out) as Map<String, Object?>;
      expect(report['clean'], isTrue);
      expect(
        report.keys,
        containsAll(['errors', 'jumps', 'settledOff', 'frameRate']),
      );
    });

    test('--name picks another function, and a jump exits 1', () async {
      final result = await _run(checkCommand, [
        '$_fixtures/box_motion.dart',
        '$_fixtures/box_script.json',
        '--name',
        'jumpy',
        '--text',
      ]);
      expect(result.code, 1);
      expect(result.out, startsWith('not clean'));
      expect(result.out, contains('box position jumps'));
    });

    test('a missing function is a usage error that names --name', () async {
      final result = await _run(checkCommand, [
        '$_fixtures/box_motion.dart',
        '$_fixtures/box_script.json',
        '--name',
        'nothere',
      ]);
      expect(result.code, 2);
      expect(result.err, contains('no function named nothere'));
    });

    test('a motion that imports Flutter is refused with the reason', () async {
      final file = copyAs('flutter_motion.dart.txt', 'motion.dart');
      final result = await _run(checkCommand, [
        file.path,
        '$_fixtures/box_script.json',
      ]);
      expect(result.code, 2);
      expect(result.err, contains('imports Flutter'));
    });

    test(
      'a motion that does not compile exits 2 with the compiler message',
      () async {
        final file = copyAs('broken_motion.dart.txt', 'motion.dart');
        final result = await _run(checkCommand, [
          file.path,
          '$_fixtures/box_script.json',
        ]);
        expect(result.code, 2);
        expect(result.err, contains('did not compile'));
        expect(result.err, contains('undefinedThing'));
      },
    );

    test('a script that is not valid exits 2', () async {
      final script = File('${temp.path}/script.json')
        ..writeAsStringSync('{"bursts": 3}');
      final result = await _run(checkCommand, [
        '$_fixtures/box_motion.dart',
        script.path,
      ]);
      expect(result.code, 2);
      expect(result.err, contains('script.json'));
    });

    test('wrong arguments print the usage', () async {
      final result = await _run(checkCommand, ['only-one.dart']);
      expect(result.code, 2);
      expect(result.err, contains('usage: dart run gerak:check'));
    });
  });

  group('docs', () {
    test('prints a move with its signature and doc', () async {
      final result = await _run(docsCommand, ['springTo']);
      expect(result.code, 0);
      expect(result.out, contains('package:gerak/src/moves/springs.dart'));
      expect(result.out, contains('Move<SpringToParams>'));
      expect(result.out, contains('Springs each property'));
    });

    test(
      'prints a class with its members, and a member by Owner.member or alone',
      () async {
        final engine = await _run(docsCommand, ['Engine']);
        expect(engine.out, contains('Members:'));
        expect(engine.out, contains('Signal smooth('));
        final watch = await _run(docsCommand, ['Engine.watch']);
        expect(watch.out, startsWith('Engine.watch'));
        final alone = await _run(docsCommand, ['watch']);
        expect(alone.out, contains('Engine.watch'));
      },
    );

    test('an unknown name exits 1 with the closest names', () async {
      final result = await _run(docsCommand, ['sprngTo']);
      expect(result.code, 1);
      expect(result.err, contains('closest: springTo'));
    });

    test('no name lists names by file', () async {
      final result = await _run(docsCommand, []);
      expect(result.code, 0);
      expect(result.out, contains('package:gerak/src/moves/springs.dart\n'));
      expect(result.out, contains('  springTo  Springs each property'));
      expect(result.out, isNot(contains('  main')));
    });

    test('lists only what the public libraries export', () async {
      final result = await _run(docsCommand, []);
      expect(
        result.out,
        isNot(contains('package:gerak/src/core/element.dart')),
      );
      expect(result.out, isNot(contains('package:gerak/src/core/value.dart')));
      expect(result.out, contains('  createEngine  '));
      expect(result.out, isNot(contains('  CommandArgs')));
      expect(result.out, isNot(contains('.toString')));
    });

    test('every listed name and member has a doc comment', () async {
      final entries = await packageDocs(const ['gerak']);
      final bare = [
        for (final entry in entries) ...[
          if (entry.doc.isEmpty) entry.name,
          for (final member in entry.members)
            if (member.doc.isEmpty) member.name,
        ],
      ];
      expect(bare, isEmpty);
    });
  });

  group('docEntriesOf', () {
    test('reads functions with generics, variables, typedefs and multi-line members', () {
      const source = '''
/// Builds a chain.
Map<String, List<int>> rig<N>(int a) {
  return {};
}

/// A move.
final springTo = Move<SpringToParams>((t, s, p, w) => null);

/// A pose.
typedef Pose = Map<String, double>;

class Moved {
  /// Builds from the pose.
  final Widget Function(BuildContext context, Pose pose)?
  builder;

  /// Listens.
  void Function() onCall(void Function(Call call) listener);

  int _private() => 0;
}

void _hidden() {}
''';
      final entries = docEntriesOf(source);
      expect(
        [for (final e in entries) e.name],
        ['rig', 'springTo', 'Pose', 'Moved'],
      );
      expect(entries.first.signature, 'Map<String, List<int>> rig<N>(int a)');
      expect(entries[1].signature, 'final springTo = Move<SpringToParams>(…)');
      expect(
        [for (final m in entries.last.members) m.name],
        ['Moved.builder', 'Moved.onCall'],
      );
      expect(entries.last.members.first.doc, 'Builds from the pose.');
    });

    test(
      'publicExports follows show, hide and exports inside exported files',
      () {
        final exported = publicExports({
          'lib.dart':
              "export 'src/a.dart' show A, b;\nexport 'src/c.dart' hide C;",
          'more.dart': "export 'src/a.dart' show D;",
          'src/a.dart': '',
          'src/c.dart': "export 'inner.dart' show I;",
          'src/inner.dart': '',
          'src/hidden.dart': '',
        });
        expect(exported.keys.toSet(), {
          'src/a.dart',
          'src/c.dart',
          'src/inner.dart',
        });
        expect(exported['src/a.dart']!.allows('A'), isTrue);
        expect(exported['src/a.dart']!.allows('D'), isTrue);
        expect(exported['src/a.dart']!.allows('E'), isFalse);
        expect(exported['src/c.dart']!.allows('C'), isFalse);
        expect(exported['src/c.dart']!.allows('Z'), isTrue);
        expect(exported['src/inner.dart']!.allows('I'), isTrue);
      },
    );

    test('skips overrides, constructor tails and expression tails', () {
      const source = '''
class Lens {
  final double distance;

  const Lens(this.distance) : assert(distance > 0);

  @override
  String toString() => 'Lens';

  List<String> lines() => [
    'a',
  ].join(',');
}
''';
      final lens = docEntriesOf(source).single;
      expect(
        [for (final m in lens.members) m.name],
        ['Lens.distance', 'Lens.lines'],
      );
    });

    test(
      'closestNames prefers a prefix, then a substring, then edit distance',
      () {
        final names = ['springTo', 'spring', 'easeTo', 'shift'];
        expect(closestNames(names, 'spr').first, 'spring');
        expect(closestNames(names, 'to').take(2), ['easeTo', 'springTo']);
        expect(closestNames(names, 'shfit').first, 'shift');
      },
    );
  });

  group('skills', () {
    test(
      'installs the shipped skills, checks them, and replaces drift',
      () async {
        final dir = '${temp.path}/.claude/skills';
        final installed = await _run(skillsCommand, ['--dir', dir]);
        expect(installed.code, 0);
        expect(installed.out, contains('gerak/SKILL.md'));
        expect(installed.out, contains('gerak-check/SKILL.md'));
        expect(installed.out, contains('gerak-smooth/SKILL.md'));
        expect(
          installed.out,
          contains('gerak-smooth/references/phone-runs.md'),
        );
        expect(installed.out, contains('gerak-app/SKILL.md'));
        expect(installed.out, contains('gerak-states/SKILL.md'));
        expect(
          File('$dir/gerak/SKILL.md').readAsStringSync(),
          contains('name: gerak'),
        );

        expect((await _run(skillsCommand, ['--dir', dir, '--check'])).code, 0);

        File('$dir/gerak/SKILL.md').writeAsStringSync('changed');
        File('$dir/gerak-check/notes.md').writeAsStringSync('mine');
        Directory('$dir/other').createSync();
        File('$dir/other/SKILL.md').writeAsStringSync('another skill');
        final check = await _run(skillsCommand, ['--dir', dir, '--check']);
        expect(check.code, 1);
        expect(check.out, contains('differs gerak/SKILL.md'));
        expect(check.out, contains('extra gerak-check/notes.md'));
        expect(check.out, isNot(contains('other')));

        await _run(skillsCommand, ['--dir', dir]);
        expect((await _run(skillsCommand, ['--dir', dir, '--check'])).code, 0);
        expect(File('$dir/gerak-check/notes.md').existsSync(), isFalse);
        expect(File('$dir/other/SKILL.md').existsSync(), isTrue);
      },
    );

    test('every shipped skill has a name and a description', () async {
      final shipped = await shippedSkillsDir();
      expect(shipped, isNotNull);
      final skills = shipped!.listSync().whereType<Directory>().toList();
      expect(skills, hasLength(5));
      for (final skill in skills) {
        final text = File('${skill.path}/SKILL.md')
            .readAsStringSync()
            .replaceAll('\r\n', '\n');
        final name = skill.uri.pathSegments.where((s) => s.isNotEmpty).last;
        expect(text, startsWith('---\nname: $name\ndescription: '));
        for (final link in RegExp(
          r'\]\((references/[\w-]+\.md)\)',
        ).allMatches(text)) {
          expect(
            File('${skill.path}/${link.group(1)}').existsSync(),
            isTrue,
            reason: link.group(1),
          );
        }
      }
    });
  });
}
