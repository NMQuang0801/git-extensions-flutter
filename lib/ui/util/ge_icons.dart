import 'package:fluent_ui/fluent_ui.dart';

/// BOUNDARY: Git Extensions Windows icon assets only.
class GeIcons {
  static const repoOpen = 'assets/icons/RepoOpen.png';
  static const folderOpen = 'assets/icons/FolderOpen.png';
  static const refresh = 'assets/icons/ReloadRevisions.png';
  static const refreshDirty = 'assets/icons/ReloadRevisionsDirty.png';
  static const commitClean = 'assets/icons/RepoStateClean.png';
  static const commitDirty = 'assets/icons/RepoStateDirty.png';
  static const pull = 'assets/icons/Pull.png';
  static const push = 'assets/icons/Push.png';
  static const fetch = 'assets/icons/PullFetch.png';
  static const pullMerge = 'assets/icons/PullMerge.png';
  static const pullRebase = 'assets/icons/PullRebase.png';
  static const fetchAll = 'assets/icons/PullFetchAll.png';
  static const fetchPruneAll = 'assets/icons/PullFetchPruneAll.png';
  static const branchCreate = 'assets/icons/BranchCreate.png';
  static const branchCheckout = 'assets/icons/BranchCheckout.png';
  static const branchDelete = 'assets/icons/BranchDelete.png';
  static const branch = 'assets/icons/branch.png';
  static const merge = 'assets/icons/Merge.png';
  static const rebase = 'assets/icons/Rebase.png';
  static const stash = 'assets/icons/Stash.png';
  static const console = 'assets/icons/Console.png';
  static const gitForWindows = 'assets/icons/GitForWindows.png';
  static const branchesRoot = 'assets/icons/LocalBranchRoot.png';
  static const remotesRoot = 'assets/icons/RemoteBranchRoot.png';
  static const tagsRoot = 'assets/icons/TagHorizontal.png';
  static const submodulesRoot = 'assets/icons/FolderSubmodule.png';
  static const branchLocal = 'assets/icons/BranchLocal.png';
  static const branchRemote = 'assets/icons/BranchRemote.png';
  static const remote = 'assets/icons/Remote.png';
  static const github = 'assets/icons/GitHub.png';
  static const bitbucket = 'assets/icons/BitBucket.png';
  static const azureDevOps = 'assets/icons/VisualStudioTeamServices.png';
  static const folderClosed = 'assets/icons/FolderClosed.png';
  static const collapseAll = 'assets/icons/CollapseAll.png';
  static const expandAll = 'assets/icons/ExpandAll.png';
  static const search = 'assets/icons/Preview.png';
  static const fileModified = 'assets/icons/FileStatusModified.png';
  static const fileAdded = 'assets/icons/FileStatusAdded.png';
  static const fileRemoved = 'assets/icons/FileStatusRemoved.png';
  static const fileRenamed = 'assets/icons/FileStatusRenamed.png';
  static const workingDir = 'assets/icons/WorkingDirChanges.png';
  static const workTree = 'assets/icons/WorkTree.png';
  static const unmerged = 'assets/icons/Unmerged.png';
  static const checkout = 'assets/icons/Checkout.png';
  static const cherryPick = 'assets/icons/CherryPick.png';
  static const tagCreate = 'assets/icons/TagCreate.png';
  static const resetChanges = 'assets/icons/ResetWorkingDirChanges.png';
  static const renamed = 'assets/icons/Renamed.png';
  static const arrowDown = 'assets/icons/ArrowDown.png';

  static const all = <String>[
    repoOpen,
    folderOpen,
    refresh,
    refreshDirty,
    commitClean,
    commitDirty,
    pull,
    push,
    fetch,
    pullMerge,
    pullRebase,
    fetchAll,
    fetchPruneAll,
    branchCreate,
    branchCheckout,
    branchDelete,
    branch,
    merge,
    rebase,
    stash,
    console,
    gitForWindows,
    branchesRoot,
    remotesRoot,
    tagsRoot,
    submodulesRoot,
    branchLocal,
    branchRemote,
    remote,
    github,
    bitbucket,
    azureDevOps,
    folderClosed,
    collapseAll,
    expandAll,
    search,
    fileModified,
    fileAdded,
    fileRemoved,
    fileRenamed,
    workingDir,
    workTree,
    unmerged,
    checkout,
    cherryPick,
    tagCreate,
    resetChanges,
    renamed,
    arrowDown,
  ];

  static String remoteHost(String? url) {
    final value = (url ?? '').toLowerCase();
    if (value.contains('github.com')) return github;
    if (value.contains('bitbucket.')) return bitbucket;
    if (value.contains('visualstudio.com') || value.contains('dev.azure.com')) {
      return azureDevOps;
    }
    return remote;
  }

  static String fileStatus(String label) => switch (label) {
        'A' || '?' => fileAdded,
        'D' => fileRemoved,
        'R' || 'C' => fileRenamed,
        _ => fileModified,
      };
}

class GeIcon extends StatelessWidget {
  const GeIcon(
    this.asset, {
    super.key,
    this.size = 16,
    this.enabled = true,
  });

  final String asset;
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Image.asset(
        asset,
        width: size,
        height: size,
        filterQuality: FilterQuality.none,
        errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
      ),
    );
  }
}

/// Windows ToolStrip split-button chevron.
class GeDropDownArrow extends StatelessWidget {
  const GeDropDownArrow({super.key, this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: const SizedBox(
        width: 10,
        height: 16,
        child: CustomPaint(painter: _DropDownPainter()),
      ),
    );
  }
}

class _DropDownPainter extends CustomPainter {
  const _DropDownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF333333);
    final path = Path()
      ..moveTo(size.width * 0.18, size.height * 0.40)
      ..lineTo(size.width * 0.82, size.height * 0.40)
      ..lineTo(size.width * 0.50, size.height * 0.68)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Windows menu check mark, used when the current branch is selected.
class GeCheckMark extends StatelessWidget {
  const GeCheckMark({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 14,
      height: 14,
      child: CustomPaint(painter: _CheckPainter()),
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF222222)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(size.width * 0.15, size.height * 0.52)
      ..lineTo(size.width * 0.40, size.height * 0.78)
      ..lineTo(size.width * 0.86, size.height * 0.22);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
