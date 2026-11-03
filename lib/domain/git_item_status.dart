/// BOUNDARY: domain — one changed file from `git status --porcelain=2`.
enum GitItemState {
  added,
  modified,
  deleted,
  renamed,
  copied,
  untracked,
  ignored,
  unmerged,
  unknown,
}

class GitItemStatus {
  const GitItemStatus({
    required this.path,
    required this.state,
    this.originalPath,
    this.staged = false,
    this.unstaged = false,
  });

  final String path;
  final GitItemState state;
  final String? originalPath;
  final bool staged;
  final bool unstaged;

  String get displayPath =>
      originalPath == null ? path : '$originalPath → $path';
}
