import 'dart:io';

/// BOUNDARY: resolve path to git binary. Settings override lives here later.
class GitPathResolver {
  static Future<String?> detect() async {
    final cmd = Platform.isWindows ? 'where' : 'which';
    try {
      final result = await Process.run(cmd, ['git'], runInShell: true);
      if (result.exitCode != 0) return null;
      final line = (result.stdout as String)
          .split(RegExp(r'\r?\n'))
          .map((e) => e.trim())
          .firstWhere((e) => e.isNotEmpty, orElse: () => '');
      return line.isEmpty ? null : line;
    } catch (_) {
      return null;
    }
  }
}
