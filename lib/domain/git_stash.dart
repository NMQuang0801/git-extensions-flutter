/// BOUNDARY: domain — one stash entry (stash@{n}).
class GitStash {
  const GitStash({
    required this.index,
    required this.message,
    this.branchHint,
  });

  final int index;
  final String message;
  final String? branchHint;

  String get ref => 'stash@{$index}';

  String get label => 'stash@{$index}: $message';
}
