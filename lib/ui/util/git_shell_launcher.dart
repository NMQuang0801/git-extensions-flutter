import 'dart:io';

import 'package:path/path.dart' as p;

/// BOUNDARY: locate and launch Git Bash / Git CMD / system terminal.
/// Does not run git commands — only opens an interactive shell in the repo.
class GitShellLauncher {
  static String? gitBashPath(String gitExePath) {
    for (final candidate in _windowsShellCandidates(gitExePath, 'git-bash.exe')) {
      if (File(candidate).existsSync()) return candidate;
    }
    return null;
  }

  static String? gitCmdPath(String gitExePath) {
    for (final candidate in _windowsShellCandidates(gitExePath, 'git-cmd.exe')) {
      if (File(candidate).existsSync()) return candidate;
    }
    return null;
  }

  static List<String> _windowsShellCandidates(String gitExePath, String exe) {
    final gitFile = File(gitExePath);
    final cmdDir = gitFile.parent.path;
    final gitRoot = p.basename(cmdDir).toLowerCase() == 'cmd'
        ? gitFile.parent.parent.path
        : cmdDir;
    return [
      p.join(gitRoot, exe),
      p.join(cmdDir, exe),
      p.join(r'C:\Program Files\Git', exe),
      p.join(r'C:\Program Files (x86)\Git', exe),
    ];
  }

  static Future<void> openDefault({
    required String gitPath,
    required String workingDir,
  }) async {
    if (Platform.isWindows) {
      final bash = gitBashPath(gitPath);
      if (bash != null) {
        await openGitBash(gitPath: gitPath, workingDir: workingDir);
        return;
      }
      final cmd = gitCmdPath(gitPath);
      if (cmd != null) {
        await openGitCmd(gitPath: gitPath, workingDir: workingDir);
        return;
      }
    }
    await openSystemTerminal(workingDir: workingDir);
  }

  static Future<void> openGitBash({
    required String gitPath,
    required String workingDir,
  }) async {
    final bash = gitBashPath(gitPath);
    if (bash == null) {
      throw StateError('git-bash.exe was not found next to Git.');
    }
    await Process.start(
      bash,
      ['--cd=$workingDir'],
      workingDirectory: workingDir,
      mode: ProcessStartMode.detached,
    );
  }

  static Future<void> openGitCmd({
    required String gitPath,
    required String workingDir,
  }) async {
    final cmd = gitCmdPath(gitPath);
    if (cmd == null) {
      throw StateError('git-cmd.exe was not found next to Git.');
    }
    await Process.start(
      cmd,
      const [],
      workingDirectory: workingDir,
      mode: ProcessStartMode.detached,
    );
  }

  static Future<void> openSystemTerminal({required String workingDir}) async {
    if (Platform.isMacOS) {
      await Process.start(
        'open',
        ['-a', 'Terminal', workingDir],
        mode: ProcessStartMode.detached,
      );
      return;
    }
    if (Platform.isWindows) {
      await Process.start(
        'cmd.exe',
        ['/c', 'start', 'cmd.exe', '/K', 'cd /d $workingDir'],
        workingDirectory: workingDir,
        mode: ProcessStartMode.detached,
      );
      return;
    }
    await Process.start(
      'x-terminal-emulator',
      const [],
      workingDirectory: workingDir,
      mode: ProcessStartMode.detached,
    );
  }
}
