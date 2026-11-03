import '../../domain/conflict_file.dart';
import '../../domain/git_item_status.dart';

/// BOUNDARY: derive conflict files from already-parsed status (unmerged).
/// Prefer this over a second git call when status is fresh.
class ConflictParser {
  static List<ConflictFile> fromStatus(List<GitItemStatus> status) {
    return status
        .where((s) => s.state == GitItemState.unmerged)
        .map(
          (s) => ConflictFile(
            path: s.path,
            stage: ConflictStage.bothModified,
          ),
        )
        .toList();
  }

  /// Parse `git ls-files -u` output: `<mode> <sha> <stage>\t<path>`
  static List<ConflictFile> fromLsFilesUnmerged(String output) {
    if (output.trim().isEmpty) return const [];
    final paths = <String>{};
    for (final line in output.split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) continue;
      final tab = line.indexOf('\t');
      if (tab < 0) continue;
      paths.add(line.substring(tab + 1));
    }
    return paths.map((p) => ConflictFile(path: p)).toList();
  }
}
