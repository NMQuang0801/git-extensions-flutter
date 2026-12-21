import 'git_item_status.dart';

/// BOUNDARY: domain counts for Working directory / Index rows.
/// Mirrors Git Extensions ArtificialCommitChangeCount.
class ArtificialChangeCounts {
  const ArtificialChangeCounts({
    required this.changed,
    required this.added,
    required this.deleted,
  });

  final int changed;
  final int added;
  final int deleted;

  bool get hasChanges => changed > 0 || added > 0 || deleted > 0;

  int get total => changed + added + deleted;

  /// [index] true = staged/index counts; false = worktree/unstaged counts.
  factory ArtificialChangeCounts.fromStatus(
    List<GitItemStatus> status, {
    required bool index,
  }) {
    var changed = 0;
    var added = 0;
    var deleted = 0;
    for (final item in status) {
      if (item.state == GitItemState.ignored) continue;
      final include = index
          ? item.staged
          : (item.unstaged || item.state == GitItemState.untracked);
      if (!include) continue;
      switch (item.state) {
        case GitItemState.added:
        case GitItemState.untracked:
        case GitItemState.copied:
          added++;
        case GitItemState.deleted:
          deleted++;
        case GitItemState.modified:
        case GitItemState.renamed:
        case GitItemState.unmerged:
        case GitItemState.unknown:
        case GitItemState.ignored:
          changed++;
      }
    }
    return ArtificialChangeCounts(
      changed: changed,
      added: added,
      deleted: deleted,
    );
  }
}
