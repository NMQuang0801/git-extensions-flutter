import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/execution_result.dart';

typedef ConsoleLogSink = void Function(String line);

/// BOUNDARY: ONLY place that may spawn `git` (or any process for git).
/// Fix encoding / hang / exit-code handling HERE — never in UI.
class GitExecutable {
  GitExecutable({
    required this.gitPath,
    required this.workingDirectory,
    this.onLog,
  });

  final String gitPath;
  final String workingDirectory;
  final ConsoleLogSink? onLog;

  Future<ExecutionResult> execute(
    List<String> arguments, {
    String? stdinData,
    bool throwOnError = false,
  }) async {
    onLog?.call('> $gitPath ${arguments.join(' ')}');

    final process = await Process.start(
      gitPath,
      arguments,
      workingDirectory: workingDirectory,
      runInShell: false,
      environment: {
        ...Platform.environment,
        'GIT_TERMINAL_PROMPT': '0',
        // macOS GUI often lacks C.UTF-8; keep UTF-8 without breaking locale.
        if (!Platform.isMacOS) 'LC_ALL': 'C.UTF-8',
        if (Platform.isMacOS) 'LC_ALL': 'en_US.UTF-8',
      },
    );

    if (stdinData != null) {
      process.stdin.write(stdinData);
      await process.stdin.close();
    } else {
      await process.stdin.close();
    }

    final stdoutFuture = process.stdout.transform(utf8.decoder).join();
    final stderrFuture = process.stderr.transform(utf8.decoder).join();
    final exitCode = await process.exitCode;
    final stdout = await stdoutFuture;
    final stderr = await stderrFuture;

    if (stdout.isNotEmpty) {
      onLog?.call(stdout.trimRight());
    }
    if (stderr.isNotEmpty) {
      onLog?.call(stderr.trimRight());
    }

    final result = ExecutionResult(
      command: gitPath,
      arguments: arguments,
      standardOutput: stdout,
      standardError: stderr,
      exitCode: exitCode,
    );

    if (throwOnError) {
      result.throwIfErrorExit();
    }
    return result;
  }

  Future<String> getOutput(List<String> arguments) async {
    final result = await execute(arguments, throwOnError: true);
    return result.standardOutput;
  }
}
