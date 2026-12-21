import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/git_ref.dart';
import '../../state/app_theme.dart';
import '../../state/pull_settings.dart';
import '../../state/recent_repos.dart';
import '../../state/repo_controller.dart';
import '../details/commit_details_panel.dart';
import '../dialogs/branch_dialogs.dart';
import '../dialogs/checkout_dialog.dart';
import '../dialogs/clone_init_dialogs.dart';
import '../dialogs/commit_dialog.dart';
import '../dialogs/conflict_dialog.dart';
import '../dialogs/file_history_dialog.dart';
import '../dialogs/merge_rebase_dialogs.dart';
import '../dialogs/remote_dialogs.dart';
import '../dialogs/repo_command_dialogs.dart';
import '../dialogs/stash_dialogs.dart';
import '../left_panel/repo_objects_tree.dart';
import '../revision_grid/revision_grid.dart';
import '../util/context_menu.dart';
import '../util/folder_picker.dart';
import '../util/git_shell_launcher.dart';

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

    final page = Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: ScaffoldPage(
        padding: EdgeInsets.zero,
        content: Column(
          children: [
            if (!_useNativeMacMenu)
              _GeMenuBar(
                enabled: repo.isOpen,
                onOpen: _openFolder,
                onClone: () => showCloneDialog(context, ref),
                onInit: () => showInitDialog(context, ref),
                onCommit: () => showCommitDialog(context, ref),
                onCreateBranch: () => showCreateBranchDialog(context, ref),
                onDeleteBranch: () => showDeleteBranchDialog(context, ref),
                onCreateTag: () => showCreateTagDialog(context, ref),
                onFetch: () => runFetch(context, ref),
                onPull: () => runPull(context, ref),
                onPush: () => runPush(context, ref),
                onRefresh: () => ref
                    .read(repoControllerProvider.notifier)
                    .refreshAfterMutation(),
                onStash: () => showStashPushDialog(context, ref),
                onMerge: () => showMergeDialog(context, ref),
                onRebase: () => showRebaseDialog(context, ref),
                onReset: () => showResetDialog(context, ref),
                onCherryPick: () => cherryPickSelected(context, ref),
                onCheckoutRevision: () =>
                    checkoutSelectedRevision(context, ref),
                onConflicts: () => showConflictDialog(context, ref),
                onFileHistory: () => showFileHistoryDialog(context, ref),
                onToggleTheme: () =>
                    ref.read(appThemeProvider.notifier).toggleLightDark(),
                onCloseRepo: () =>
                    ref.read(repoControllerProvider.notifier).closeRepository(),
              ),
            _GeToolStrip(
              path: repo.module?.workingDir,
              gitPath: repo.gitPath,
              branch: repo.currentBranch,
              branches: repo.refs
                  .where((r) => r.kind == GitRefKind.localBranch)
                  .map((r) => r.shortName)
                  .toList(),
              changeCount: repo.changeCount,
              hasConflicts: repo.hasConflicts,
              filterController: _filter,
              enabled: repo.isOpen,
              busy: repo.busy,
              pullDefault: ref.watch(pullSettingsProvider).value ??
                  PullDefaultAction.dialog,
              onFilter: (v) =>
                  ref.read(repoControllerProvider.notifier).setFilter(v),
              onOpen: _openFolder,
              onCommit: () => showCommitDialog(context, ref),
              onFetch: () => runFetch(context, ref),
              onPull: () => _runDefaultPull(),
              onPullDialog: () => runPull(context, ref),
              onPullMerge: () => runPullMerge(context, ref),
              onPullRebase: () => runPullRebase(context, ref),
              onFetchAll: () => runFetchAll(context, ref),
              onFetchPruneAll: () => runFetchPruneAll(context, ref),
              onSetPullDefault: (action) =>
                  ref.read(pullSettingsProvider.notifier).setAction(action),
              onPush: () => runPush(context, ref),
              onCreateBranch: () => showCreateBranchDialog(context, ref),
              onCheckoutBranch: (name) => checkoutBranch(context, ref, name),
              onCheckoutDialog: () => showCheckoutBranchDialog(context, ref),
              onOpenGitBash: () => _openGitShell(bash: true),
              onOpenGitCmd: () => _openGitShell(bash: false),
              onMerge: () => showMergeDialog(context, ref),
              onRebase: () => showRebaseDialog(context, ref),
              onStash: () => showStashPushDialog(context, ref),
              onConflicts: () => showConflictDialog(context, ref),
              onRefresh: () => ref
                  .read(repoControllerProvider.notifier)
                  .refreshAfterMutation(),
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
                  : _StartPage(
                      recent: recent,
                      gitPath: repo.gitPath,
                      onOpen: _openFolder,
                      onClone: () => showCloneDialog(context, ref),
                      onInit: () => showInitDialog(context, ref),
                      onOpenPath: (p) => ref
                          .read(repoControllerProvider.notifier)
                          .openRepository(p),
                    ),
            ),
            _StatusBar(
              branch: repo.currentBranch,
              path: repo.module?.workingDir,
              gitPath: repo.gitPath,
              busy: repo.busy,
            ),
          ],
        ),
      ),
    );

    if (!_useNativeMacMenu) return page;

    return PlatformMenuBar(
      menus: _macMenus(repo.isOpen),
      child: page,
    );
  }

  /// Native menu bar is macOS-only. Widget tests default to Android, where
  /// PlatformProvidedMenuItemType.quit is invalid, so tests keep the
  /// in-window menu and never instantiate PlatformMenuBar.
  bool get _useNativeMacMenu =>
      !kIsWeb &&
      Platform.isMacOS &&
      Platform.environment['FLUTTER_TEST'] != 'true' &&
      defaultTargetPlatform == TargetPlatform.macOS &&
      PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.quit);

  List<PlatformMenuItem> _macMenus(bool enabled) {
    PlatformMenuItem action(String label, VoidCallback? onPressed) =>
        PlatformMenuItem(
          label: label,
          onSelected: onPressed,
        );

    return [
      PlatformMenu(
        label: 'Git Extensions',
        menus: [
          if (PlatformProvidedMenuItem.hasMenu(
            PlatformProvidedMenuItemType.about,
          ))
            const PlatformProvidedMenuItem(
              type: PlatformProvidedMenuItemType.about,
            ),
          if (PlatformProvidedMenuItem.hasMenu(
            PlatformProvidedMenuItemType.quit,
          ))
            const PlatformMenuItemGroup(
              members: [
                PlatformProvidedMenuItem(
                  type: PlatformProvidedMenuItemType.quit,
                ),
              ],
            ),
        ],
      ),
      PlatformMenu(
        label: 'Start',
        menus: [
          action('Open repository…', _openFolder),
          action('Clone repository…', () => showCloneDialog(context, ref)),
          action('Create new repository…', () => showInitDialog(context, ref)),
          if (enabled)
            action(
              'Close repository',
              () => ref.read(repoControllerProvider.notifier).closeRepository(),
            ),
        ],
      ),
      PlatformMenu(
        label: 'Repository',
        menus: [
          action(
            'Refresh',
            enabled
                ? () => ref
                    .read(repoControllerProvider.notifier)
                    .refreshAfterMutation()
                : null,
          ),
          action(
            'File history / Blame…',
            enabled ? () => showFileHistoryDialog(context, ref) : null,
          ),
        ],
      ),
      PlatformMenu(
        label: 'Commands',
        menus: [
          action(
            'Commit…',
            enabled ? () => showCommitDialog(context, ref) : null,
          ),
          action('Pull…', enabled ? () => runPull(context, ref) : null),
          action('Push…', enabled ? () => runPush(context, ref) : null),
          action('Fetch…', enabled ? () => runFetch(context, ref) : null),
          action(
            'Create branch…',
            enabled ? () => showCreateBranchDialog(context, ref) : null,
          ),
          action(
            'Merge branches…',
            enabled ? () => showMergeDialog(context, ref) : null,
          ),
          action(
            'Rebase…',
            enabled ? () => showRebaseDialog(context, ref) : null,
          ),
          action(
            'Stash changes…',
            enabled ? () => showStashPushDialog(context, ref) : null,
          ),
        ],
      ),
      PlatformMenu(
        label: 'View',
        menus: [
          action(
            'Toggle light/dark theme',
            () => ref.read(appThemeProvider.notifier).toggleLightDark(),
          ),
        ],
      ),
      PlatformMenu(
        label: 'Help',
        menus: [
          action('Git Extensions Flutter', () {}),
        ],
      ),
    ];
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
    if (meta && event.logicalKey == LogicalKeyboardKey.keyN) {
      showCloneDialog(context, ref);
      return KeyEventResult.handled;
    }
    if (!repo.isOpen) return KeyEventResult.ignored;

    if (meta && event.logicalKey == LogicalKeyboardKey.period) {
      showCheckoutBranchDialog(context, ref);
      return KeyEventResult.handled;
    }
    if (meta && event.logicalKey == LogicalKeyboardKey.keyB) {
      showCreateBranchDialog(context, ref);
      return KeyEventResult.handled;
    }
    if (meta && event.logicalKey == LogicalKeyboardKey.keyG) {
      _openGitShell(bash: true);
      return KeyEventResult.handled;
    }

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

  Future<void> _runDefaultPull() async {
    final action =
        ref.read(pullSettingsProvider).value ?? PullDefaultAction.dialog;
    switch (action) {
      case PullDefaultAction.dialog:
        await runPull(context, ref);
      case PullDefaultAction.merge:
        await runPullMerge(context, ref);
      case PullDefaultAction.rebase:
        await runPullRebase(context, ref);
    }
  }

  Future<void> _openGitShell({required bool bash}) async {
    final repo = ref.read(repoControllerProvider);
    final gitPath = repo.gitPath;
    final work = repo.module?.workingDir;
    if (gitPath == null || work == null) return;
    try {
      if (Platform.isWindows && bash) {
        await GitShellLauncher.openGitBash(
          gitPath: gitPath,
          workingDir: work,
        );
      } else if (Platform.isWindows) {
        await GitShellLauncher.openGitCmd(
          gitPath: gitPath,
          workingDir: work,
        );
      } else {
        await GitShellLauncher.openSystemTerminal(workingDir: work);
      }
    } catch (e) {
      if (!mounted) return;
      await displayInfoBar(
        context,
        builder: (ctx, close) => InfoBar(
          title: const Text('Could not open Git shell'),
          content: Text('$e'),
          severity: InfoBarSeverity.error,
          onClose: close,
        ),
      );
    }
  }

  Future<void> _openFolder() async {
    final path = await FolderPicker.pick(
      context,
      title: 'Open Git repository',
    );
    if (path == null) return;
    await ref.read(repoControllerProvider.notifier).openRepository(path);
    if (!mounted) return;
    final err = ref.read(repoControllerProvider).error;
    if (err != null) {
      await displayInfoBar(
        context,
        builder: (ctx, close) => InfoBar(
          title: const Text('Open repository failed'),
          content: Text(err),
          severity: InfoBarSeverity.error,
          onClose: close,
        ),
      );
    }
  }
}

class _GeMenuBar extends StatelessWidget {
  const _GeMenuBar({
    required this.enabled,
    required this.onOpen,
    required this.onClone,
    required this.onInit,
    required this.onCommit,
    required this.onCreateBranch,
    required this.onDeleteBranch,
    required this.onCreateTag,
    required this.onFetch,
    required this.onPull,
    required this.onPush,
    required this.onRefresh,
    required this.onStash,
    required this.onMerge,
    required this.onRebase,
    required this.onReset,
    required this.onCherryPick,
    required this.onCheckoutRevision,
    required this.onConflicts,
    required this.onFileHistory,
    required this.onToggleTheme,
    required this.onCloseRepo,
  });

  final bool enabled;
  final VoidCallback onOpen;
  final VoidCallback onClone;
  final VoidCallback onInit;
  final VoidCallback onCommit;
  final VoidCallback onCreateBranch;
  final VoidCallback onDeleteBranch;
  final VoidCallback onCreateTag;
  final VoidCallback onFetch;
  final VoidCallback onPull;
  final VoidCallback onPush;
  final VoidCallback onRefresh;
  final VoidCallback onStash;
  final VoidCallback onMerge;
  final VoidCallback onRebase;
  final VoidCallback onReset;
  final VoidCallback onCherryPick;
  final VoidCallback onCheckoutRevision;
  final VoidCallback onConflicts;
  final VoidCallback onFileHistory;
  final VoidCallback onToggleTheme;
  final VoidCallback onCloseRepo;

  @override
  Widget build(BuildContext context) {
    MenuFlyoutItem item(String text, VoidCallback? onPressed) => MenuFlyoutItem(
          text: Text(text),
          onPressed: onPressed,
        );

    return Container(
      color: const Color(0xFFF0F0F0),
      alignment: Alignment.centerLeft,
      child: MenuBar(
        items: [
          MenuBarItem(
            title: 'Start',
            items: [
              item('Open repository…', onOpen),
              item('Clone repository…', onClone),
              item('Create new repository…', onInit),
              const MenuFlyoutSeparator(),
              item('Close repository', enabled ? onCloseRepo : null),
            ],
          ),
          MenuBarItem(
            title: 'Repository',
            items: [
              item('Refresh', enabled ? onRefresh : null),
              item('File history / Blame…', enabled ? onFileHistory : null),
              const MenuFlyoutSeparator(),
              item('Manage remotes — Fetch', enabled ? onFetch : null),
            ],
          ),
          MenuBarItem(
            title: 'Commands',
            items: [
              item('Commit…', enabled ? onCommit : null),
              item('Pull…', enabled ? onPull : null),
              item('Push…', enabled ? onPush : null),
              item('Fetch…', enabled ? onFetch : null),
              const MenuFlyoutSeparator(),
              item('Create branch…', enabled ? onCreateBranch : null),
              item('Delete branch…', enabled ? onDeleteBranch : null),
              item('Create tag…', enabled ? onCreateTag : null),
              item('Checkout selected revision', enabled ? onCheckoutRevision : null),
              const MenuFlyoutSeparator(),
              item('Merge branches…', enabled ? onMerge : null),
              item('Rebase…', enabled ? onRebase : null),
              item('Cherry pick selected', enabled ? onCherryPick : null),
              item('Reset current branch…', enabled ? onReset : null),
              item('Stash changes…', enabled ? onStash : null),
              item('Solve conflicts…', enabled ? onConflicts : null),
            ],
          ),
          MenuBarItem(
            title: 'View',
            items: [
              item('Toggle light/dark theme', onToggleTheme),
            ],
          ),
          MenuBarItem(
            title: 'Help',
            items: [
              item('Git Extensions Flutter', () {}),
            ],
          ),
        ],
      ),
    );
  }
}

class _GeToolStrip extends StatelessWidget {
  const _GeToolStrip({
    required this.path,
    required this.gitPath,
    required this.branch,
    required this.branches,
    required this.changeCount,
    required this.hasConflicts,
    required this.filterController,
    required this.enabled,
    required this.busy,
    required this.pullDefault,
    required this.onFilter,
    required this.onOpen,
    required this.onCommit,
    required this.onFetch,
    required this.onPull,
    required this.onPullDialog,
    required this.onPullMerge,
    required this.onPullRebase,
    required this.onFetchAll,
    required this.onFetchPruneAll,
    required this.onSetPullDefault,
    required this.onPush,
    required this.onCreateBranch,
    required this.onCheckoutBranch,
    required this.onCheckoutDialog,
    required this.onOpenGitBash,
    required this.onOpenGitCmd,
    required this.onMerge,
    required this.onRebase,
    required this.onStash,
    required this.onConflicts,
    required this.onRefresh,
  });

  final String? path;
  final String? gitPath;
  final String? branch;
  final List<String> branches;
  final int changeCount;
  final bool hasConflicts;
  final TextEditingController filterController;
  final bool enabled;
  final bool busy;
  final PullDefaultAction pullDefault;
  final ValueChanged<String> onFilter;
  final VoidCallback onOpen;
  final VoidCallback onCommit;
  final VoidCallback onFetch;
  final VoidCallback onPull;
  final VoidCallback onPullDialog;
  final VoidCallback onPullMerge;
  final VoidCallback onPullRebase;
  final VoidCallback onFetchAll;
  final VoidCallback onFetchPruneAll;
  final ValueChanged<PullDefaultAction> onSetPullDefault;
  final VoidCallback onPush;
  final VoidCallback onCreateBranch;
  final ValueChanged<String> onCheckoutBranch;
  final VoidCallback onCheckoutDialog;
  final VoidCallback onOpenGitBash;
  final VoidCallback onOpenGitCmd;
  final VoidCallback onMerge;
  final VoidCallback onRebase;
  final VoidCallback onStash;
  final VoidCallback onConflicts;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF5F5F5),
        border: Border(
          bottom: BorderSide(color: Color(0xFFD0D0D0)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 26,
            child: Row(
              children: [
                _GeToolButton(
                  icon: Icons.folder_open,
                  label: 'Open',
                  onPressed: onOpen,
                ),
                const SizedBox(width: 6),
                const Icon(Icons.folder, size: 14, color: Color(0xFFC8A000)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    path ?? 'No working directory',
                    style: const TextStyle(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                _BranchSelectButton(
                  enabled: enabled,
                  branch: branch,
                  branches: branches,
                  onCheckoutDialog: onCheckoutDialog,
                  onCheckoutBranch: onCheckoutBranch,
                ),
                const SizedBox(width: 8),
                _GitShellButton(
                  enabled: enabled && path != null && gitPath != null,
                  onOpenGitBash: onOpenGitBash,
                  onOpenGitCmd: onOpenGitCmd,
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _GeToolButton(
                  icon: Icons.refresh,
                  label: 'Refresh',
                  onPressed: enabled ? onRefresh : null,
                ),
                _sep(),
                _GeToolButton(
                  icon: Icons.check_circle,
                  iconColor: changeCount > 0
                      ? const Color(0xFFD4A017)
                      : const Color(0xFF2E8B57),
                  label: 'Commit ($changeCount)',
                  onPressed: enabled ? onCommit : null,
                ),
                _PullSplitButton(
                  enabled: enabled,
                  pullDefault: pullDefault,
                  onPull: onPull,
                  onPullDialog: onPullDialog,
                  onPullMerge: onPullMerge,
                  onPullRebase: onPullRebase,
                  onFetch: onFetch,
                  onFetchAll: onFetchAll,
                  onFetchPruneAll: onFetchPruneAll,
                  onSetPullDefault: onSetPullDefault,
                ),
                _GeToolButton(
                  icon: Icons.upload,
                  label: 'Push',
                  onPressed: enabled ? onPush : null,
                ),
                _GeToolButton(
                  icon: Icons.cloud_download,
                  label: 'Fetch',
                  onPressed: enabled ? onFetch : null,
                ),
                _sep(),
                _GeToolButton(
                  icon: Icons.call_split,
                  label: 'Branch',
                  onPressed: enabled ? onCreateBranch : null,
                ),
                _GeToolButton(
                  icon: Icons.merge_type,
                  label: 'Merge',
                  onPressed: enabled ? onMerge : null,
                ),
                _GeToolButton(
                  icon: Icons.alt_route,
                  label: 'Rebase',
                  onPressed: enabled ? onRebase : null,
                ),
                _GeToolButton(
                  icon: Icons.inventory_2_outlined,
                  label: 'Stash',
                  onPressed: enabled ? onStash : null,
                ),
                _GeToolButton(
                  icon: Icons.warning_amber,
                  label: hasConflicts ? 'Conflicts!' : 'Conflicts',
                  onPressed: enabled && hasConflicts ? onConflicts : null,
                ),
                const SizedBox(width: 10),
                if (busy)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: ProgressRing(strokeWidth: 2),
                  ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 200,
                  height: 26,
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

  Widget _sep() => Container(
        width: 1,
        height: 20,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: const Color(0xFFBDBDBD),
      );
}

class _BranchSelectButton extends StatelessWidget {
  const _BranchSelectButton({
    required this.enabled,
    required this.branch,
    required this.branches,
    required this.onCheckoutDialog,
    required this.onCheckoutBranch,
  });

  final bool enabled;
  final String? branch;
  final List<String> branches;
  final VoidCallback onCheckoutDialog;
  final ValueChanged<String> onCheckoutBranch;

  @override
  Widget build(BuildContext context) {
    return HoverButton(
      key: const Key('branch-select'),
      onPressed: enabled
          ? () {
              final box = context.findRenderObject() as RenderBox?;
              final pos = box?.localToGlobal(Offset.zero) ?? Offset.zero;
              showGeContextMenu(
                context: context,
                globalPosition: pos + const Offset(0, 24),
                itemsBuilder: (menuContext) => [
                  geMenuItem(
                    menuContext: menuContext,
                    label: 'Checkout branch…',
                    shortcut: 'Ctrl+.',
                    onPressed: onCheckoutDialog,
                  ),
                  const MenuFlyoutSeparator(),
                  for (final name in branches)
                    MenuFlyoutItem(
                      leading: name == branch
                          ? const Icon(Icons.check, size: 14)
                          : const SizedBox(width: 14),
                      text: Text(name),
                      onPressed: () {
                        onCheckoutBranch(name);
                      },
                    ),
                ],
              );
            }
          : null,
      builder: (context, states) {
        return Row(
          children: [
            Icon(
              Icons.call_split,
              size: 14,
              color: enabled
                  ? const Color(0xFF2E86C1)
                  : const Color(0xFFAAAAAA),
            ),
            const SizedBox(width: 4),
            Text(
              branch ?? '',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: enabled
                    ? const Color(0xFF222222)
                    : const Color(0xFFAAAAAA),
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              size: 16,
              color: enabled
                  ? const Color(0xFF333333)
                  : const Color(0xFFAAAAAA),
            ),
          ],
        );
      },
    );
  }
}

class _PullSplitButton extends StatelessWidget {
  const _PullSplitButton({
    required this.enabled,
    required this.pullDefault,
    required this.onPull,
    required this.onPullDialog,
    required this.onPullMerge,
    required this.onPullRebase,
    required this.onFetch,
    required this.onFetchAll,
    required this.onFetchPruneAll,
    required this.onSetPullDefault,
  });

  final bool enabled;
  final PullDefaultAction pullDefault;
  final VoidCallback onPull;
  final VoidCallback onPullDialog;
  final VoidCallback onPullMerge;
  final VoidCallback onPullRebase;
  final VoidCallback onFetch;
  final VoidCallback onFetchAll;
  final VoidCallback onFetchPruneAll;
  final ValueChanged<PullDefaultAction> onSetPullDefault;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _GeToolButton(
          icon: Icons.download,
          label: 'Pull',
          onPressed: enabled ? onPull : null,
        ),
        HoverButton(
          key: const Key('pull-menu'),
          onPressed: enabled
              ? () {
                  final box = context.findRenderObject() as RenderBox?;
                  final pos = box?.localToGlobal(Offset.zero) ?? Offset.zero;
                  showGeContextMenu(
                    context: context,
                    globalPosition: pos + const Offset(0, 22),
                    itemsBuilder: (menuContext) => [
                      geMenuItem(
                        menuContext: menuContext,
                        label: 'Open pull dialog…',
                        shortcut: 'Ctrl+Down',
                        onPressed: onPullDialog,
                      ),
                      const MenuFlyoutSeparator(),
                      geMenuItem(
                        menuContext: menuContext,
                        label: 'Pull - merge',
                        onPressed: onPullMerge,
                      ),
                      geMenuItem(
                        menuContext: menuContext,
                        label: 'Pull - rebase',
                        onPressed: onPullRebase,
                      ),
                      geMenuItem(
                        menuContext: menuContext,
                        label: 'Fetch',
                        onPressed: onFetch,
                      ),
                      geMenuItem(
                        menuContext: menuContext,
                        label: 'Fetch all',
                        onPressed: onFetchAll,
                      ),
                      geMenuItem(
                        menuContext: menuContext,
                        label: 'Fetch and prune all',
                        onPressed: onFetchPruneAll,
                      ),
                      const MenuFlyoutSeparator(),
                      MenuFlyoutSubItem(
                        text: const Text('Set default Pull button action'),
                        items: (_) => [
                          RadioMenuFlyoutItem<PullDefaultAction>(
                            text: const Text('Open pull dialog'),
                            value: PullDefaultAction.dialog,
                            groupValue: pullDefault,
                            onChanged: onSetPullDefault,
                          ),
                          RadioMenuFlyoutItem<PullDefaultAction>(
                            text: const Text('Pull - merge'),
                            value: PullDefaultAction.merge,
                            groupValue: pullDefault,
                            onChanged: onSetPullDefault,
                          ),
                          RadioMenuFlyoutItem<PullDefaultAction>(
                            text: const Text('Pull - rebase'),
                            value: PullDefaultAction.rebase,
                            groupValue: pullDefault,
                            onChanged: onSetPullDefault,
                          ),
                        ],
                      ),
                    ],
                  );
                }
              : null,
          builder: (context, states) {
            return Icon(
              Icons.arrow_drop_down,
              size: 16,
              color: enabled
                  ? const Color(0xFF333333)
                  : const Color(0xFFAAAAAA),
            );
          },
        ),
      ],
    );
  }
}

class _GitShellButton extends StatelessWidget {
  const _GitShellButton({
    required this.enabled,
    required this.onOpenGitBash,
    required this.onOpenGitCmd,
  });

  final bool enabled;
  final VoidCallback onOpenGitBash;
  final VoidCallback onOpenGitCmd;

  @override
  Widget build(BuildContext context) {
    final windows = !kIsWeb && Platform.isWindows;
    return Row(
      children: [
        _GeToolButton(
          key: const Key('git-shell'),
          icon: Icons.terminal,
          label: windows ? 'Git Bash' : 'Terminal',
          onPressed: enabled ? onOpenGitBash : null,
        ),
        if (windows)
          HoverButton(
            key: const Key('git-shell-menu'),
            onPressed: enabled
                ? () {
                    final box = context.findRenderObject() as RenderBox?;
                    final pos =
                        box?.localToGlobal(Offset.zero) ?? Offset.zero;
                    showGeContextMenu(
                      context: context,
                      globalPosition: pos + const Offset(0, 22),
                      itemsBuilder: (menuContext) => [
                        geMenuItem(
                          menuContext: menuContext,
                          label: 'Git Bash',
                          shortcut: 'Ctrl+G',
                          onPressed: onOpenGitBash,
                        ),
                        geMenuItem(
                          menuContext: menuContext,
                          label: 'Git CMD',
                          onPressed: onOpenGitCmd,
                        ),
                      ],
                    );
                  }
                : null,
            builder: (context, states) {
              return Icon(
                Icons.arrow_drop_down,
                size: 16,
                color: enabled
                    ? const Color(0xFF333333)
                    : const Color(0xFFAAAAAA),
              );
            },
          ),
      ],
    );
  }
}

class _GeToolButton extends StatelessWidget {
  const _GeToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: HoverButton(
        onPressed: onPressed,
        builder: (context, states) {
          return Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            color: states.isHovered && enabled
                ? const Color(0xFFE1E1E1)
                : const Color(0x00000000),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: enabled
                      ? (iconColor ?? const Color(0xFF333333))
                      : const Color(0xFFAAAAAA),
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: enabled
                        ? const Color(0xFF222222)
                        : const Color(0xFFAAAAAA),
                  ),
                ),
              ],
            ),
          );
        },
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
              width: 250,
              child: ColoredBox(
                color: Color(0xFFF7F7F7),
                child: RepoObjectsTree(),
              ),
            ),
            Container(width: 1, color: const Color(0xFFC8C8C8)),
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

class _StartPage extends StatelessWidget {
  const _StartPage({
    required this.recent,
    required this.gitPath,
    required this.onOpen,
    required this.onClone,
    required this.onInit,
    required this.onOpenPath,
  });

  final List<String> recent;
  final String? gitPath;
  final VoidCallback onOpen;
  final VoidCallback onClone;
  final VoidCallback onInit;
  final ValueChanged<String> onOpenPath;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF3F3F3),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        'assets/logo/git-extensions-logo-64px.png',
                        width: 48,
                        height: 48,
                        errorBuilder: (_, __, ___) => const SizedBox(
                          width: 48,
                          height: 48,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Git Extensions',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    gitPath == null
                        ? 'Git: NOT FOUND — install Git and restart the app'
                        : 'Git: $gitPath',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton(
                        onPressed: onOpen,
                        child: const Text('Open repository'),
                      ),
                      Button(
                        onPressed: onClone,
                        child: const Text('Clone repository'),
                      ),
                      Button(
                        onPressed: onInit,
                        child: const Text('Create new repository'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Recent repositories',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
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
          ),
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.branch,
    required this.path,
    required this.gitPath,
    required this.busy,
  });

  final String? branch;
  final String? path;
  final String? gitPath;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      color: const Color(0xFFE8E8E8),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.centerLeft,
      child: Text(
        [
          if (busy) 'Working…',
          if (branch != null) 'Branch: $branch',
          if (path != null) path!,
          if (gitPath != null) 'git: $gitPath',
        ].join('   |   '),
        style: const TextStyle(fontSize: 11),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
