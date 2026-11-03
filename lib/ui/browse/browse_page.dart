import 'package:file_picker/file_picker.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_theme.dart';
import '../../state/recent_repos.dart';
import '../../state/repo_controller.dart';
import '../details/commit_details_panel.dart';
import '../dialogs/branch_dialogs.dart';
import '../dialogs/commit_dialog.dart';
import '../dialogs/conflict_dialog.dart';
import '../dialogs/file_history_dialog.dart';
import '../dialogs/merge_rebase_dialogs.dart';
import '../dialogs/remote_dialogs.dart';
import '../dialogs/stash_dialogs.dart';
import '../left_panel/repo_objects_tree.dart';
import '../revision_grid/revision_grid.dart';

/// BOUNDARY: FormBrowse shell — layout + toolbar + hotkey wiring ONLY.
/// Do not put git parse / Process here.
class BrowsePage extends ConsumerStatefulWidget {
  const BrowsePage({super.key});

  @override
  ConsumerState<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends ConsumerState<BrowsePage> {
  final _filter = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(repoControllerProvider.notifier).ensureGitPath(),
    );
  }

  @override
  void dispose() {
    _filter.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repoControllerProvider);
    final recent = ref.watch(recentReposProvider).value ?? const [];

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: ScaffoldPage(
        padding: EdgeInsets.zero,
        content: Column(
          children: [
            _MenuBar(
              enabled: repo.isOpen,
              onOpen: _openFolder,
              onCommit: () => showCommitDialog(context, ref),
              onCreateBranch: () => showCreateBranchDialog(context, ref),
              onFetch: () => runFetch(context, ref),
              onPull: () => runPull(context, ref),
              onPush: () => runPush(context, ref),
              onRefresh: () => ref
                  .read(repoControllerProvider.notifier)
                  .refreshAfterMutation(),
              onStash: () => showStashPushDialog(context, ref),
              onMerge: () => showMergeDialog(context, ref),
              onRebase: () => showRebaseDialog(context, ref),
              onConflicts: () => showConflictDialog(context, ref),
              onFileHistory: () => showFileHistoryDialog(context, ref),
              onToggleTheme: () =>
                  ref.read(appThemeProvider.notifier).toggleLightDark(),
            ),
            _Toolbar(
              path: repo.module?.workingDir,
              branch: repo.currentBranch,
              changeCount: repo.changeCount,
              hasConflicts: repo.hasConflicts,
              filterController: _filter,
              enabled: repo.isOpen,
              busy: repo.busy,
              onFilter: (v) =>
                  ref.read(repoControllerProvider.notifier).setFilter(v),
              onOpen: _openFolder,
              onCommit: () => showCommitDialog(context, ref),
              onFetch: () => runFetch(context, ref),
              onPull: () => runPull(context, ref),
              onPush: () => runPush(context, ref),
              onCreateBranch: () => showCreateBranchDialog(context, ref),
              onMerge: () => showMergeDialog(context, ref),
              onRebase: () => showRebaseDialog(context, ref),
              onStash: () => showStashPushDialog(context, ref),
              onConflicts: () => showConflictDialog(context, ref),
              onFileHistory: () => showFileHistoryDialog(context, ref),
            ),
            if (repo.hasConflicts)
              InfoBar(
                title: const Text('Conflicts'),
                content: Text(
                  '${repo.conflicts.length} file(s) need resolution',
                ),
                severity: InfoBarSeverity.warning,
                action: Button(
                  onPressed: () => showConflictDialog(context, ref),
                  child: const Text('Resolve…'),
                ),
                onClose: () {},
              ),
            if (repo.error != null)
              InfoBar(
                title: const Text('Error'),
                content: Text(repo.error!),
                severity: InfoBarSeverity.error,
                onClose: () {},
              ),
            Expanded(
              child: repo.isOpen
                  ? _OpenWorkspace(busy: repo.busy)
                  : _Welcome(
                      recent: recent,
                      gitPath: repo.gitPath,
                      onOpen: _openFolder,
                      onOpenPath: (p) => ref
                          .read(repoControllerProvider.notifier)
                          .openRepository(p),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final repo = ref.read(repoControllerProvider);
    final meta = HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isControlPressed;

    if (meta && event.logicalKey == LogicalKeyboardKey.keyO) {
      _openFolder();
      return KeyEventResult.handled;
    }
    if (!repo.isOpen) return KeyEventResult.ignored;

    if (meta && event.logicalKey == LogicalKeyboardKey.keyR) {
      ref.read(repoControllerProvider.notifier).refreshAfterMutation();
      return KeyEventResult.handled;
    }
    if (meta && event.logicalKey == LogicalKeyboardKey.keyS) {
      showCommitDialog(context, ref);
      return KeyEventResult.handled;
    }
    if (meta && event.logicalKey == LogicalKeyboardKey.keyH) {
      showFileHistoryDialog(context, ref);
      return KeyEventResult.handled;
    }
    if (meta &&
        HardwareKeyboard.instance.isShiftPressed &&
        event.logicalKey == LogicalKeyboardKey.keyS) {
      showStashPushDialog(context, ref);
      return KeyEventResult.handled;
    }
    if (meta && event.logicalKey == LogicalKeyboardKey.keyT) {
      ref.read(appThemeProvider.notifier).toggleLightDark();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _openFolder() async {
    final path = await FilePicker.getDirectoryPath(
      dialogTitle: 'Open Git repository',
    );
    if (path == null) return;
    await ref.read(repoControllerProvider.notifier).openRepository(path);
  }
}

class _MenuBar extends StatelessWidget {
  const _MenuBar({
    required this.enabled,
    required this.onOpen,
    required this.onCommit,
    required this.onCreateBranch,
    required this.onFetch,
    required this.onPull,
    required this.onPush,
    required this.onRefresh,
    required this.onStash,
    required this.onMerge,
    required this.onRebase,
    required this.onConflicts,
    required this.onFileHistory,
    required this.onToggleTheme,
  });

  final bool enabled;
  final VoidCallback onOpen;
  final VoidCallback onCommit;
  final VoidCallback onCreateBranch;
  final VoidCallback onFetch;
  final VoidCallback onPull;
  final VoidCallback onPush;
  final VoidCallback onRefresh;
  final VoidCallback onStash;
  final VoidCallback onMerge;
  final VoidCallback onRebase;
  final VoidCallback onConflicts;
  final VoidCallback onFileHistory;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      color: const Color(0xFFF0F0F0),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _MenuLabel('Open', onOpen),
            _MenuLabel('Refresh', enabled ? onRefresh : null),
            _MenuLabel('Commit', enabled ? onCommit : null),
            _MenuLabel('Branch', enabled ? onCreateBranch : null),
            _MenuLabel('Stash', enabled ? onStash : null),
            _MenuLabel('Merge', enabled ? onMerge : null),
            _MenuLabel('Rebase', enabled ? onRebase : null),
            _MenuLabel('Conflicts', enabled ? onConflicts : null),
            _MenuLabel('History', enabled ? onFileHistory : null),
            _MenuLabel('Fetch', enabled ? onFetch : null),
            _MenuLabel('Pull', enabled ? onPull : null),
            _MenuLabel('Push', enabled ? onPush : null),
            _MenuLabel('Theme', onToggleTheme),
          ],
        ),
      ),
    );
  }
}

class _MenuLabel extends StatelessWidget {
  const _MenuLabel(this.label, this.onPressed);

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: HyperlinkButton(
        onPressed: onPressed,
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.path,
    required this.branch,
    required this.changeCount,
    required this.hasConflicts,
    required this.filterController,
    required this.enabled,
    required this.busy,
    required this.onFilter,
    required this.onOpen,
    required this.onCommit,
    required this.onFetch,
    required this.onPull,
    required this.onPush,
    required this.onCreateBranch,
    required this.onMerge,
    required this.onRebase,
    required this.onStash,
    required this.onConflicts,
    required this.onFileHistory,
  });

  final String? path;
  final String? branch;
  final int changeCount;
  final bool hasConflicts;
  final TextEditingController filterController;
  final bool enabled;
  final bool busy;
  final ValueChanged<String> onFilter;
  final VoidCallback onOpen;
  final VoidCallback onCommit;
  final VoidCallback onFetch;
  final VoidCallback onPull;
  final VoidCallback onPush;
  final VoidCallback onCreateBranch;
  final VoidCallback onMerge;
  final VoidCallback onRebase;
  final VoidCallback onStash;
  final VoidCallback onConflicts;
  final VoidCallback onFileHistory;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFE8E8E8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            path == null ? 'No repository' : '$path \\ ${branch ?? ''}',
            style: const TextStyle(fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Button(onPressed: onOpen, child: const Text('Open')),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled ? onCommit : null,
                  child: Text('Commit ($changeCount)'),
                ),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled ? onStash : null,
                  child: const Text('Stash'),
                ),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled ? onMerge : null,
                  child: const Text('Merge'),
                ),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled ? onRebase : null,
                  child: const Text('Rebase'),
                ),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled && hasConflicts ? onConflicts : null,
                  child: Text(
                    hasConflicts ? 'Conflicts!' : 'Conflicts',
                  ),
                ),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled ? onFileHistory : null,
                  child: const Text('File history'),
                ),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled ? onFetch : null,
                  child: const Text('Fetch'),
                ),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled ? onPull : null,
                  child: const Text('Pull'),
                ),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled ? onPush : null,
                  child: const Text('Push'),
                ),
                const SizedBox(width: 6),
                Button(
                  onPressed: enabled ? onCreateBranch : null,
                  child: const Text('New branch'),
                ),
                const SizedBox(width: 12),
                if (busy)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: ProgressRing(strokeWidth: 2),
                  ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 220,
                  child: TextBox(
                    controller: filterController,
                    placeholder: 'Filter',
                    onChanged: enabled ? onFilter : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OpenWorkspace extends StatelessWidget {
  const _OpenWorkspace({required this.busy});

  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Row(
          children: [
            const SizedBox(
              width: 260,
              child: ColoredBox(
                color: Color(0xFFF5F5F5),
                child: RepoObjectsTree(),
              ),
            ),
            Container(width: 1, color: const Color(0xFFCCCCCC)),
            const Expanded(
              child: Column(
                children: [
                  Expanded(flex: 3, child: RevisionGrid()),
                  Divider(),
                  Expanded(flex: 2, child: CommitDetailsPanel()),
                ],
              ),
            ),
          ],
        ),
        if (busy)
          const Positioned(
            right: 12,
            bottom: 12,
            child: SizedBox(
              width: 24,
              height: 24,
              child: ProgressRing(strokeWidth: 3),
            ),
          ),
      ],
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({
    required this.recent,
    required this.gitPath,
    required this.onOpen,
    required this.onOpenPath,
  });

  final List<String> recent;
  final String? gitPath;
  final VoidCallback onOpen;
  final ValueChanged<String> onOpenPath;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Git Extensions (Flutter)',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              gitPath == null
                  ? 'Git binary: NOT FOUND (install git / fix PATH)'
                  : 'Git binary: $gitPath',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            const Text(
              'Hotkeys: Ctrl/Cmd+O Open · S Commit · R Refresh · H History · Shift+S Stash · T Theme',
              style: TextStyle(fontSize: 11),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onOpen,
              child: const Text('Open repository…'),
            ),
            const SizedBox(height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Recent',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),
            if (recent.isEmpty)
              const Text('No recent repositories')
            else
              ...recent.map(
                (p) => ListTile(
                  title: Text(p, style: const TextStyle(fontSize: 12)),
                  onPressed: () => onOpenPath(p),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
