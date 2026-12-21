import '../../domain/changed_file.dart';

/// BOUNDARY: parse `git diff/show --name-status`.
/// Diff file list wrong → fix HERE, not in widgets.
class NameStatusParser {
  static List<ChangedFile> parse(String output) {
    if (output.trim().isEmpty) return const [];
    final files = <ChangedFile>[];
    for (final raw in output.split(RegExp(r'\r?\n'))) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) continue;
      final parts = line.split('\t');
      if (parts.length < 2) continue;
      final status = parts[0].trim();
      if (status.isEmpty) continue;
      if ((status.startsWith('R') || status.startsWith('C')) &&
          parts.length >= 3) {
        files.add(
          ChangedFile(
            status: status,
            originalPath: parts[1],
            path: parts[2],
          ),
        );
      } else {
        files.add(ChangedFile(status: status, path: parts[1]));
      }
    }
    return files;
  }
}
