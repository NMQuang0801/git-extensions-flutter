/// BOUNDARY: structured git argument sets ONLY.
/// Change flags here + matching parser — never hardcode args in UI.
class Commands {
  const Commands._();

  static List<String> revParseShowToplevel() =>
      const ['rev-parse', '--show-toplevel'];

  static List<String> revParseAbbrevRefHead() =>
      const ['rev-parse', '--abbrev-ref', 'HEAD'];

  /// Works on unborn HEAD (empty repo). Empty output means detached HEAD.
  static List<String> branchShowCurrent() =>
      const ['branch', '--show-current'];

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

  static List<String> commitNameStatus(String sha) => [
        'show',
        '--name-status',
        '--format=',
        '-M',
        sha,
      ];

  static List<String> commitPatch(String sha, {String? path}) => [
        'show',
        '--format=',
        '--unified=3',
        '-M',
        sha,
        if (path != null) ...['--', path],
      ];

  static List<String> diffNameStatus({
    String? from,
    String? to,
    bool cached = false,
  }) {
    final args = <String>['diff', '--name-status', '-M'];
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

  static List<String> checkoutBranch(
    String name, {
    bool merge = false,
    bool force = false,
    String? createBranch,
    String? resetBranch,
    bool track = false,
  }) =>
      [
        'checkout',
        if (merge) '--merge',
        if (force) '--force',
        if (createBranch != null) ...['-b', createBranch],
        if (resetBranch != null) ...['-B', resetBranch],
        if (track) '--track',
        name,
      ];

  static List<String> revListLeftRightCount(String from, String to) =>
      ['rev-list', '--left-right', '--count', '$from...$to'];

  static List<String> mergeBase(String a, String b) => ['merge-base', a, b];

  static List<String> revParse(String rev) => ['rev-parse', rev];

  static List<String> checkBranchFormat(String name) =>
      ['check-ref-format', '--branch', name];

  static List<String> createBranch(
    String name, {
    bool checkout = true,
    String? startPoint,
  }) =>
      checkout
          ? [
              'checkout',
              '-b',
              name,
              if (startPoint != null) startPoint,
            ]
          : [
              'branch',
              name,
              if (startPoint != null) startPoint,
            ];

  static List<String> fetch({
    String? remote,
    bool all = false,
    bool prune = false,
  }) =>
      [
        'fetch',
        if (all) '--all',
        if (prune) '--prune',
        if (!all && remote != null) remote,
      ];

  static List<String> pull({
    String? remote,
    String? branch,
    bool? rebase,
  }) =>
      [
        'pull',
        if (rebase == true) '--rebase',
        if (rebase == false) '--no-rebase',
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

  static List<String> cherryPickAbort() => const ['cherry-pick', '--abort'];

  static List<String> clone({
    required String url,
    required String directoryName,
    String? branch,
    bool recursive = false,
  }) =>
      [
        'clone',
        if (recursive) '--recursive',
        if (branch != null && branch.isNotEmpty) ...['--branch', branch],
        url,
        directoryName,
      ];

  static List<String> initRepo() => const ['init'];

  static List<String> deleteBranch(String name, {bool force = false}) =>
      ['branch', force ? '-D' : '-d', name];

  static List<String> renameBranch(String oldName, String newName) =>
      ['branch', '-m', oldName, newName];

  static List<String> createTag(
    String name, {
    String? message,
    String? revision,
  }) =>
      [
        'tag',
        if (message != null && message.isNotEmpty) ...[
          '-a',
          name,
          '-m',
          message,
        ],
        if (message == null || message.isEmpty) name,
        if (revision != null) revision,
      ];

  static List<String> forceBranch(String name, String revision) =>
      ['branch', '-f', name, revision];

  static List<String> revert(String sha) => ['revert', '--no-edit', sha];

  static List<String> archiveZip(String revision, String outputPath) => [
        'archive',
        '--format=zip',
        '-o',
        outputPath,
        revision,
      ];

  static List<String> resetHardHead() => const ['reset', '--hard', 'HEAD'];

  static List<String> deleteTag(String name) => ['tag', '-d', name];

  static List<String> resetTo(String revision, {String mode = 'mixed'}) =>
      ['reset', '--$mode', revision];

  static List<String> checkoutRevision(String revision) =>
      ['checkout', revision];

  static List<String> remoteAdd(String name, String url) =>
      ['remote', 'add', name, url];

  static List<String> remoteRemove(String name) => ['remote', 'remove', name];

  static List<String> remoteVerbose() => const ['remote', '-v'];
}
