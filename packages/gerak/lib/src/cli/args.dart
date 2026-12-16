/// The words and flags of a command line: `--name value`, or a bare `--flag` when it is in
/// [booleans].
final class CommandArgs {
  final List<String> words;
  final Map<String, String> values;
  final Set<String> flags;

  CommandArgs._(this.words, this.values, this.flags);

  factory CommandArgs.parse(
    List<String> args, {
    Set<String> booleans = const {},
  }) {
    final words = <String>[];
    final values = <String, String>{};
    final flags = <String>{};
    for (var i = 0; i < args.length; i += 1) {
      final word = args[i];
      if (!word.startsWith('--')) {
        words.add(word);
        continue;
      }
      final name = word.substring(2);
      if (booleans.contains(name)) {
        flags.add(name);
        continue;
      }
      if (i + 1 >= args.length || args[i + 1].startsWith('--')) {
        throw UsageError('--$name needs a value');
      }
      values[name] = args[i + 1];
      i += 1;
    }
    return CommandArgs._(words, values, flags);
  }

  /// The number after `--name`, above 0, or [otherwise] when it is not given.
  double number(String name, double otherwise) {
    final given = values[name];
    if (given == null) return otherwise;
    final value = double.tryParse(given);
    if (value == null || !value.isFinite || value <= 0) {
      throw UsageError('--$name must be a number above 0');
    }
    return value;
  }
}

/// A command line this command can't read; the command prints it with its usage and exits 2.
final class UsageError implements Exception {
  /// What was wrong with the command line, such as `unknown flag --x`.
  final String message;
  const UsageError(this.message);

  @override
  String toString() => message;
}
