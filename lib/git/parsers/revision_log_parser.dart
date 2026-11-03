import '../../domain/git_revision.dart';
import '../../domain/object_id.dart';

/// BOUNDARY: parse `git log` pretty format from [Commands.logRevisions] ONLY.
/// If Message/Author/Date columns look wrong — fix THIS file + its unit test.
/// Body is NOT in this format (see Commands.showCommitBody).
class RevisionLogParser {
  static const fieldSep = '\x1e';

  static List<GitRevision> parse(String output) {
    if (output.trim().isEmpty) return const [];

    final result = <GitRevision>[];
    for (final line in output.split('\n')) {
      if (line.trim().isEmpty) continue;
      final parsed = _parseOne(line);
      if (parsed != null) result.add(parsed);
    }
    return result;
  }

  static GitRevision? _parseOne(String record) {
    final parts = record.split(fieldSep);
    if (parts.length < 6) return null;

    final hash = parts[0].trim();
    if (hash.length != 40) return null;

    final parents = parts[1]
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.length == 40)
        .map(ObjectId.parse)
        .toList();

    final author = parts[2];
    final email = parts[3];
    final date =
        DateTime.tryParse(parts[4]) ?? DateTime.fromMillisecondsSinceEpoch(0);
    final subject = parts[5];
    final decorate = parts.length > 6 ? parts[6] : '';

    return GitRevision(
      id: ObjectId.parse(hash),
      parentIds: parents,
      author: author,
      authorEmail: email,
      authorDate: date.toLocal(),
      subject: subject,
      refNames: _parseDecorate(decorate),
    );
  }

  static List<String> _parseDecorate(String decorate) {
    final t = decorate.trim();
    if (t.isEmpty) return const [];
    var s = t;
    if (s.startsWith('(') && s.endsWith(')')) {
      s = s.substring(1, s.length - 1);
    }
    return s
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map((e) {
          if (e.startsWith('HEAD -> ')) return e.substring(8);
          if (e.startsWith('tag: ')) return e.substring(5);
          return e;
        })
        .toList();
  }
}
