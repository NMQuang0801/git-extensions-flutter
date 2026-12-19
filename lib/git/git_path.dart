import 'dart:io';

/// BOUNDARY: resolve path to git binary. Settings override lives here later.
/// macOS GUI apps often miss Homebrew on PATH — search known locations.
class GitPathResolver {
  static Future<String?> detect() async {
    final fromPath = await _fromWhich();
    if (fromPath != null) return fromPath;

    final candidates = <String>[
      if (Platform.isWindows) ...[
        r'C:\Program Files\Git\cmd\git.exe',
        r'C:\Program Files (x86)\Git\cmd\git.exe',
      ] else ...[
        '/usr/bin/git',
        '/opt/homebrew/bin/git',
        '/usr/local/bin/git',
        '/opt/local/bin/git',
      ],
    ];
    for (final c in candidates) {
      if (await File(c).exists()) return c;
    }
    return null;
  }

  static Future<String?> _fromWhich() async {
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
