import 'dart:io';

import 'package:git_extensions_flutter/git/executable.dart';
import 'package:git_extensions_flutter/git/git_path.dart';
import 'package:git_extensions_flutter/git/module.dart';

/// BOUNDARY: integration-test fixture only. Creates isolated repos under temp.
class TempGitRepo {
  TempGitRepo._(this.dir, this.gitPath, this.module);

  final Directory dir;
  final String gitPath;
  final GitModule module;

  String get path => dir.path;

  static Future<String> requireGit() async {
    final git = await GitPathResolver.detect();
    if (git == null) {
      throw StateError('git not found on PATH — required for integration tests');
    }
    return git;
  }

  static Future<TempGitRepo> create({String prefix = 'ge_flutter_'}) async {
    final gitPath = await requireGit();
    final dir = await Directory.systemTemp.createTemp(prefix);
    final exe = GitExecutable(gitPath: gitPath, workingDirectory: dir.path);
    final module = GitModule(exe);
    await module.executable.execute(['init'], throwOnError: true);
    await module.executable.execute(
      ['config', 'user.email', 'test@example.com'],
      throwOnError: true,
    );
    await module.executable.execute(
      ['config', 'user.name', 'Test User'],
      throwOnError: true,
    );
    await module.executable.execute(
      ['config', 'commit.gpgsign', 'false'],
      throwOnError: true,
    );
    // Keep branch name stable across git versions.
    await module.executable.execute(
      ['checkout', '-B', 'master'],
      throwOnError: false,
    );
    return TempGitRepo._(dir, gitPath, module);
  }

  /// Bind to an existing working tree. [dispose] still deletes [path].
  static Future<TempGitRepo> openExisting({
    required String gitPath,
    required String path,
  }) async {
    final dir = Directory(path);
    final exe = GitExecutable(gitPath: gitPath, workingDirectory: dir.path);
    return TempGitRepo._(dir, gitPath, GitModule(exe));
  }

  Future<void> writeFile(String relative, String content) async {
    final file = File('${dir.path}${Platform.pathSeparator}$relative');
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  Future<void> commitAll(String message) async {
    await module.stage(['.']);
    await module.commit(message: message);
  }

  Future<void> dispose() async {
    try {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }
}
