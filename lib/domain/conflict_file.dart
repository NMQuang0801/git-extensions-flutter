/// BOUNDARY: domain — unmerged path during merge/rebase/cherry-pick.
enum ConflictStage { bothModified, bothAdded, deletedByUs, deletedByThem, unknown }

class ConflictFile {
  const ConflictFile({
    required this.path,
    this.stage = ConflictStage.bothModified,
  });

  final String path;
  final ConflictStage stage;
}
