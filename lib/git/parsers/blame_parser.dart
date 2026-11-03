import '../../domain/blame_line.dart';
import '../../domain/object_id.dart';

/// BOUNDARY: parse `git blame --porcelain` output.
class BlameParser {
  static List<BlameLine> parse(String output) {
    if (output.isEmpty) return const [];
    final lines = output.split('\n');
    final result = <BlameLine>[];
    final authors = <String, String>{};
    final times = <String, DateTime>{};

    var i = 0;
    while (i < lines.length) {
      final header = lines[i];
      final hm = RegExp(r'^([0-9a-f]{40})\s+(\d+)\s+(\d+)(?:\s+(\d+))?')
          .firstMatch(header);
      if (hm == null) {
        i++;
        continue;
      }
      final sha = hm.group(1)!;
      final finalLine = int.parse(hm.group(3)!);
      i++;
      while (i < lines.length &&
          !lines[i].startsWith('\t') &&
          !RegExp(r'^[0-9a-f]{40}\s').hasMatch(lines[i])) {
        final meta = lines[i];
        if (meta.startsWith('author ')) {
          authors[sha] = meta.substring(7);
        } else if (meta.startsWith('author-time ')) {
          final ts = int.tryParse(meta.substring(12));
          if (ts != null) {
            times[sha] =
                DateTime.fromMillisecondsSinceEpoch(ts * 1000, isUtc: true)
                    .toLocal();
          }
        }
        i++;
      }
      if (i < lines.length && lines[i].startsWith('\t')) {
        final content = lines[i].substring(1);
        result.add(
          BlameLine(
            id: ObjectId.parse(sha),
            author: authors[sha] ?? '?',
            authorTime: times[sha] ?? DateTime.fromMillisecondsSinceEpoch(0),
            lineNumber: finalLine,
            content: content,
          ),
        );
        i++;
      }
    }
    return result;
  }
}
