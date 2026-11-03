import 'object_id.dart';

enum GitRefKind { localBranch, remoteBranch, tag, other }

/// BOUNDARY: domain — one branch/tag/remote ref.
class GitRef {
  const GitRef({
    required this.fullName,
    required this.shortName,
    required this.target,
    required this.kind,
    this.remoteName,
    this.isHead = false,
    this.ahead = 0,
    this.behind = 0,
  });

  final String fullName;
  final String shortName;
  final ObjectId target;
  final GitRefKind kind;
  final String? remoteName;
  final bool isHead;
  final int ahead;
  final int behind;

  String get aheadBehindLabel {
    if (ahead == 0 && behind == 0) return '';
    return ' ($ahead↑$behind↓)';
  }

  GitRef copyWith({int? ahead, int? behind, bool? isHead}) => GitRef(
        fullName: fullName,
        shortName: shortName,
        target: target,
        kind: kind,
        remoteName: remoteName,
        isHead: isHead ?? this.isHead,
        ahead: ahead ?? this.ahead,
        behind: behind ?? this.behind,
      );
}
