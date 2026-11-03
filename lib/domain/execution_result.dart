/// BOUNDARY: domain — result of one process run (usually git).
class ExecutionResult {
  const ExecutionResult({
    required this.command,
    required this.arguments,
    required this.standardOutput,
    required this.standardError,
    required this.exitCode,
  });

  final String command;
  final List<String> arguments;
  final String standardOutput;
  final String standardError;
  final int exitCode;

  bool get exitedSuccessfully => exitCode == 0;

  void throwIfErrorExit() {
    if (!exitedSuccessfully) {
      throw GitProcessException(
        command: command,
        arguments: arguments,
        exitCode: exitCode,
        stderr: standardError,
        stdout: standardOutput,
      );
    }
  }
}

class GitProcessException implements Exception {
  GitProcessException({
    required this.command,
    required this.arguments,
    required this.exitCode,
    required this.stderr,
    this.stdout = '',
  });

  final String command;
  final List<String> arguments;
  final int exitCode;
  final String stderr;
  final String stdout;

  @override
  String toString() =>
      'GitProcessException: $command ${arguments.join(' ')} '
      '(exit $exitCode)\n$stderr';
}
