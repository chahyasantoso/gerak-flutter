import 'dart:io';

/// The exit code and text streams of a finished process.
final class ProcessOutput {
  /// Exit code returned by the process (0 on success).
  final int exitCode;

  /// Standard output text.
  final String stdout;

  /// Standard error text.
  final String stderr;

  /// Creates a process output record.
  const ProcessOutput({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });
}

/// Runs an external program. Only [SystemProcessRunner] touches `dart:io` [Process].
abstract interface class ProcessRunner {
  /// Runs [executable] with [arguments] and returns its output.
  Future<ProcessOutput> run(String executable, List<String> arguments);
}

/// Runs real processes via `dart:io` [Process.run].
final class SystemProcessRunner implements ProcessRunner {
  /// Creates a system process runner.
  const SystemProcessRunner();

  @override
  Future<ProcessOutput> run(String executable, List<String> arguments) async {
    final result = await Process.run(executable, arguments);
    return ProcessOutput(
      exitCode: result.exitCode,
      stdout: '${result.stdout}',
      stderr: '${result.stderr}',
    );
  }
}
