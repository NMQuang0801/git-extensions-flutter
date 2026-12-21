/// BOUNDARY: one path changed in a selected revision / worktree / index.
class ChangedFile {
  const ChangedFile({
    required this.path,
    required this.status,
    this.originalPath,
  });

  final String path;
  final String status;
  final String? originalPath;

  String get displayPath =>
      originalPath == null ? path : '$originalPath → $path';

  String get statusLabel {
    if (status.isEmpty) return '?';
    return status[0].toUpperCase();
  }
}
