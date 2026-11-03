/// BOUNDARY: structured git argument sets ONLY.
/// Change flags here + matching parser — never hardcode args in UI.
class Commands {
  const Commands._();

  static List<String> revParseShowToplevel() =>
      const ['rev-parse', '--show-toplevel'];

  static List<String> revParseAbbrevRefHead() =>
      const ['rev-parse', '--abbrev-ref', 'HEAD'];

  /// One line per commit (body loaded later via showCommitBody — avoids
  /// newline-in-%b breaking the parser; fix list columns in RevisionLogParser).
  /// Fields \x1e-separated: hash, parents, author, email, authorDateISO, subject, decorate
  static List<String> logRevisions({int maxCount = 500}) => [
        'log',
        '--date-order',
        '-n',
        '$maxCount',
        '--pretty=format:%H%x1e%P%x1e%an%x1e%ae%x1e%aI%x1e%s%x1e%d',
        '--encoding=UTF-8',
      ];

  static List<String> forEachRef() => const [
        'for-each-ref',
        '--format=%(objectname)%00%(refname)%00%(refname:short)%00%(HEAD)',
        'refs/heads',
        'refs/remotes',
        'refs/tags',
      ];

  static List<String> statusPorcelain() => const [
        'status',
        '--porcelain=2',
        '-z',
        '--untracked-files=all',
      ];

  static List<String> statusBranchShort() => const ['status', '-sb'];

  static List<String> showCommitBody(String sha) => [
        'show',
        '-s',
        '--format=%B',
        sha,
      ];

  static List<String> showStat(String sha) => [
        'show',
        '--stat',
        '--format=',
        sha,
      ];

  static List<String> diffNameStatus({
    String? from,
    String? to,
    bool cached = false,
  }) {
    final args = <String>['diff', '--name-status'];
    if (cached) args.add('--cached');
    if (from != null) args.add(from);
    if (to != null) args.add(to);
    return args;
  }

  static List<String> diffUnified({
    String? from,
    String? to,
    bool cached = false,
    String? path,
  }) {
    final args = <String>['diff', '--unified=3'];
    if (cached) args.add('--cached');
    if (from != null) args.add(from);
    if (to != null) args.add(to);
    if (path != null) {
      args.add('--');
      args.add(path);
    }
    return args;
  }

  static List<String> lsTree(String treeIsh) => [
        'ls-tree',
        '-r',
        '--name-only',
        treeIsh,
      ];

  static List<String> addAll(List<String> paths) =>
      ['add', '--', ...paths];

  static List<String> resetPaths(List<String> paths) =>
      ['reset', 'HEAD', '--', ...paths];

  static List<String> commit({
    required String message,
    bool amend = false,
  }) =>
      [
        'commit',
        if (amend) '--amend',
        '-m',
        message,
      ];

  static List<String> checkoutBranch(String name) => ['checkout', name];

  static List<String> createBranch(String name, {bool checkout = true}) =>
      checkout
          ? ['checkout', '-b', name]
          : ['branch', name];

  static List<String> fetch({String? remote}) => [
        'fetch',
        if (remote != null) remote,
      ];

  static List<String> pull({String? remote, String? branch}) => [
        'pull',
        if (remote != null) remote,
        if (branch != null) branch,
      ];

  static List<String> push({
    String? remote,
    String? branch,
    bool forceWithLease = false,
  }) =>
      [
        'push',
        if (forceWithLease) '--force-with-lease',
        if (remote != null) remote,
        if (branch != null) branch,
      ];

  static List<String> remote() => const ['remote'];

  static List<String> revListCount(String range) =>
      ['rev-list', '--count', range];

  // --- Phase 8+: stash / merge / rebase / conflict / history / submodule ---

  static List<String> stashList() => const ['stash', 'list'];

  static List<String> stashPush({String? message, bool includeUntracked = false}) =>
      [
        'stash',
        'push',
        if (includeUntracked) '-u',
        if (message != null && message.isNotEmpty) ...['-m', message],
      ];

  static List<String> stashApply(int index) =>
      ['stash', 'apply', 'stash@{$index}'];

  static List<String> stashPop(int index) =>
      ['stash', 'pop', 'stash@{$index}'];

  static List<String> stashDrop(int index) =>
      ['stash', 'drop', 'stash@{$index}'];

  static List<String> merge(String branch, {bool noFf = false}) => [
        'merge',
        if (noFf) '--no-ff',
        branch,
      ];

  static List<String> mergeAbort() => const ['merge', '--abort'];

  static List<String> mergeContinue() => const ['merge', '--continue'];

  static List<String> rebase(String onto) => ['rebase', onto];

  static List<String> rebaseAbort() => const ['rebase', '--abort'];

  static List<String> rebaseContinue() => const ['rebase', '--continue'];

  static List<String> lsFilesUnmerged() => const ['ls-files', '-u'];

  static List<String> checkoutOurs(String path) =>
      ['checkout', '--ours', '--', path];

  static List<String> checkoutTheirs(String path) =>
      ['checkout', '--theirs', '--', path];

  static List<String> addPath(String path) => ['add', '--', path];

  static List<String> logFileHistory(String path, {int maxCount = 200}) => [
        'log',
        '--follow',
        '-n',
        '$maxCount',
        '--pretty=format:%H%x1e%P%x1e%an%x1e%ae%x1e%aI%x1e%s%x1e%d',
        '--',
        path,
      ];

  static List<String> blamePorcelain(String path, {String? revision}) => [
        'blame',
        '--porcelain',
        if (revision != null) revision,
        '--',
        path,
      ];

  static List<String> submoduleStatus() => const ['submodule', 'status'];

  static List<String> submoduleUpdate({bool init = true, bool recursive = true}) =>
      [
        'submodule',
        'update',
        if (init) '--init',
        if (recursive) '--recursive',
      ];

  static List<String> submoduleSync() => const ['submodule', 'sync'];

  static List<String> cherryPick(String sha) => ['cherry-pick', sha];
}
