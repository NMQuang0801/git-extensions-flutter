import '../../domain/git_submodule.dart';

/// BOUNDARY: parse `git submodule status` lines.
/// e.g. `"  SHA path (branch)"` / `"-SHA path"` / `"USHA path"`.
class SubmoduleParser {
  static List<GitSubmodule> parse(String output) {
    if (output.trim().isEmpty) return const [];
    final result = <GitSubmodule>[];
    final re = RegExp(r'^([ U+-])([0-9a-f]+)\s+(\S+)(?:\s+\((.+)\))?');
    for (final line in output.split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) continue;
      final m = re.firstMatch(line);
      if (m == null) continue;
      final mark = m.group(1)!;
      final status = switch (mark) {
        '-' => SubmoduleStatus.uninitialized,
        'U' => SubmoduleStatus.conflict,
        ' ' || '+' => SubmoduleStatus.initialized,
        _ => SubmoduleStatus.unknown,
      };
      result.add(
        GitSubmodule(
          path: m.group(3)!,
          sha: m.group(2)!,
          status: status,
          branchHint: m.group(4),
        ),
      );
    }
    return result;
  }
}
