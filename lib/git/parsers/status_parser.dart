import '../../domain/git_item_status.dart';

/// BOUNDARY: parse `git status --porcelain=2 -z` from [Commands.statusPorcelain].
/// Commit dialog file list wrong → fix HERE + unit test.
///
/// Porcelain v2 -z records:
/// - `1 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <path>\0`
/// - `2 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <hX> <score>\0<path>\0<orig>\0`
/// - `u ...\0<path>\0`
/// - `? <path>\0` / `! <path>\0`
class StatusParser {
  static List<GitItemStatus> parse(String output) {
    if (output.isEmpty) return const [];
    final raw = output.split('\x00');
    final items = <GitItemStatus>[];
    var i = 0;
    while (i < raw.length) {
      final e = raw[i];
      if (e.isEmpty) {
        i++;
        continue;
      }

      if (e.startsWith('1 ')) {
        final xy = _xy(e);
        final path = _pathAfterHeader(e, minSpaces: 8);
        items.add(_fromXy(xy, path, null));
        i++;
      } else if (e.startsWith('2 ')) {
        final xy = _xy(e);
        // next fields are path and orig
        final path = i + 1 < raw.length ? raw[i + 1] : '';
        final orig = i + 2 < raw.length ? raw[i + 2] : null;
        items.add(_fromXy(xy, path, orig));
        i += 3;
      } else if (e.startsWith('u ')) {
        final path = i + 1 < raw.length && !raw[i + 1].startsWith(RegExp(r'[12u?!] '))
            ? raw[++i]
            : _pathAfterHeader(e, minSpaces: 10);
        items.add(
          GitItemStatus(
            path: path,
            state: GitItemState.unmerged,
            staged: true,
            unstaged: true,
          ),
        );
        i++;
      } else if (e.startsWith('? ')) {
        items.add(
          GitItemStatus(
            path: e.substring(2),
            state: GitItemState.untracked,
            unstaged: true,
          ),
        );
        i++;
      } else if (e.startsWith('! ')) {
        items.add(
          GitItemStatus(
            path: e.substring(2),
            state: GitItemState.ignored,
            unstaged: true,
          ),
        );
        i++;
      } else {
        i++;
      }
    }
    return items;
  }

  static String _xy(String header) {
    final parts = header.split(' ');
    return parts.length > 1 ? parts[1] : '..';
  }

  static String _pathAfterHeader(String header, {required int minSpaces}) {
    // Skip first N space-separated tokens, rest is path (may contain spaces).
    var seen = 0;
    for (var i = 0; i < header.length; i++) {
      if (header[i] == ' ') {
        seen++;
        if (seen == minSpaces) {
          return header.substring(i + 1);
        }
      }
    }
    return header;
  }

  static GitItemStatus _fromXy(String xy, String path, String? orig) {
    final x = xy.isNotEmpty ? xy[0] : '.';
    final y = xy.length > 1 ? xy[1] : '.';
    final staged = x != '.';
    final unstaged = y != '.';
    final code = staged ? x : y;
    return GitItemStatus(
      path: path,
      originalPath: orig,
      state: _stateFrom(code),
      staged: staged,
      unstaged: unstaged,
    );
  }

  static GitItemState _stateFrom(String code) {
    switch (code) {
      case 'A':
        return GitItemState.added;
      case 'M':
        return GitItemState.modified;
      case 'D':
        return GitItemState.deleted;
      case 'R':
        return GitItemState.renamed;
      case 'C':
        return GitItemState.copied;
      case 'U':
        return GitItemState.unmerged;
      default:
        return GitItemState.unknown;
    }
  }
}
