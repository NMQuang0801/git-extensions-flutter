import '../../domain/git_stash.dart';

/// BOUNDARY: parse `git stash list` lines.
/// Format: stash@{0}: WIP on master: abc1234 message
class StashParser {
  static List<GitStash> parse(String output) {
    if (output.trim().isEmpty) return const [];
    final result = <GitStash>[];
    final re = RegExp(r'^stash@\{(\d+)\}:\s*(.*)$');
    for (final line in output.split(RegExp(r'\r?\n'))) {
      final m = re.firstMatch(line.trim());
      if (m == null) continue;
      final index = int.parse(m.group(1)!);
      final message = m.group(2)!.trim();
      String? branch;
      final on = RegExp(r'^(?:WIP on|On) ([^:]+):').firstMatch(message);
      if (on != null) branch = on.group(1);
      result.add(GitStash(index: index, message: message, branchHint: branch));
    }
    return result;
  }
}
