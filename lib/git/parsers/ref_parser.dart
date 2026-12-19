import '../../domain/git_ref.dart';
import '../../domain/object_id.dart';

/// BOUNDARY: parse `git for-each-ref` NUL format from [Commands.forEachRef].
/// Left-tree wrong names/kinds → fix HERE, not in widgets.
class RefParser {
  static List<GitRef> parse(String output) {
    if (output.isEmpty) return const [];
    final refs = <GitRef>[];
    // Each line: object\0refname\0short\0HEAD
    for (final line in output.split('\n')) {
      if (line.trim().isEmpty) continue;
      final parts = line.split('\x00');
      if (parts.length < 3) continue;
      final object = parts[0].trim();
      final fullName = parts[1].trim();
      final shortName = parts[2].trim();
      final headMark = parts.length > 3 ? parts[3].trim() : '';
      if (object.length != 40 || fullName.isEmpty) continue;

      final kind = _kindOf(fullName);
      String? remote;
      if (kind == GitRefKind.remoteBranch) {
        final rest = fullName.replaceFirst('refs/remotes/', '');
        remote = rest.split('/').first;
      }

      refs.add(
        GitRef(
          fullName: fullName,
          shortName: shortName,
          target: ObjectId.parse(object),
          kind: kind,
          remoteName: remote,
          isHead: headMark == '*',
        ),
      );
    }
    return refs;
  }

  static GitRefKind _kindOf(String fullName) {
    if (fullName.startsWith('refs/heads/')) return GitRefKind.localBranch;
    if (fullName.startsWith('refs/remotes/')) return GitRefKind.remoteBranch;
    if (fullName.startsWith('refs/tags/')) return GitRefKind.tag;
    return GitRefKind.other;
  }

  /// Parse `## branch...upstream [ahead 1, behind 2]` from `git status -sb`.
  static ({int ahead, int behind, String? branch}) parseStatusBranch(
    String output,
  ) {
    final lines = output.split('\n');
    final first = lines.isEmpty ? '' : lines.first;
    if (!first.startsWith('## ')) {
      return (ahead: 0, behind: 0, branch: null);
    }
    final line = first.substring(3);
    final String branch;
    if (line.startsWith('No commits yet on ')) {
      branch = line.substring('No commits yet on '.length).trim();
    } else if (line.startsWith('Initial commit on ')) {
      branch = line.substring('Initial commit on '.length).trim();
    } else {
      branch = line.split('...').first.split(RegExp(r'\s')).first;
    }
    var ahead = 0;
    var behind = 0;
    final aheadMatch = RegExp(r'ahead (\d+)').firstMatch(line);
    final behindMatch = RegExp(r'behind (\d+)').firstMatch(line);
    if (aheadMatch != null) ahead = int.parse(aheadMatch.group(1)!);
    if (behindMatch != null) behind = int.parse(behindMatch.group(1)!);
    return (ahead: ahead, behind: behind, branch: branch);
  }
}
