import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/git_ref.dart';
import '../../domain/git_revision.dart';
import '../../state/repo_controller.dart';
import '../dialogs/branch_dialogs.dart';
import '../dialogs/checkout_dialog.dart';
import '../dialogs/commit_dialog.dart';
import '../dialogs/conflict_dialog.dart';
import '../dialogs/file_history_dialog.dart';
import '../dialogs/remote_dialogs.dart';
import '../dialogs/repo_command_dialogs.dart';
import '../dialogs/stash_dialogs.dart';
import '../util/context_menu.dart';
import '../util/ge_icons.dart';

/// BOUNDARY: revision-grid right-click actions. Git work stays in GitModule.
Future<void> showRevisionContextMenu({
  required BuildContext context,
  required WidgetRef ref,
  required GitRevision revision,
  required Offset globalPosition,
}) async {
  ref.read(repoControllerProvider.notifier).selectRevision(revision.id);
  final repo = ref.read(repoControllerProvider);
  final localBranches = repo.refs
      .where((r) => r.kind == GitRefKind.localBranch)
      .toList();
  final branchesHere = localBranches
      .where((b) => b.target == revision.id)
      .toList();

  await showGeContextMenu(
    context: context,
    globalPosition: globalPosition,
    itemsBuilder: (menuContext) => [
      if (revision.kind == RevisionKind.workTree) ...[
        geMenuItem(
          menuContext: menuContext,
          label: 'Commit',
          leading: const GeIcon(GeIcons.commitDirty, size: 16),
          onPressed: () => showCommitDialog(context, ref),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Stash changes…',
          leading: const GeIcon(GeIcons.stash, size: 16),
          onPressed: () => showStashPushDialog(context, ref),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Reset changes…',
          leading: const GeIcon(GeIcons.resetChanges, size: 16),
          onPressed: () => _resetWorkingDirectory(context, ref),
        ),
      ] else if (revision.kind == RevisionKind.stagingArea) ...[
        geMenuItem(
          menuContext: menuContext,
          label: 'Commit',
          leading: const GeIcon(GeIcons.commitDirty, size: 16),
          onPressed: () => showCommitDialog(context, ref),
        ),
      ] else ...[
        MenuFlyoutSubItem(
          text: const Text('Copy to clipboard'),
          items: (_) => [
            MenuFlyoutItem(
              text: const Text('Commit hash'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: revision.id.sha));
              },
            ),
            MenuFlyoutItem(
              text: const Text('Message'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: revision.subject));
              },
            ),
            MenuFlyoutItem(
              text: const Text('Author'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: revision.author));
              },
            ),
          ],
        ),
        const MenuFlyoutSeparator(),
        geMenuItem(
          menuContext: menuContext,
          label: 'Checkout branch…',
          shortcut: 'Ctrl+.',
          leading: const GeIcon(GeIcons.branchCheckout, size: 16),
          onPressed: () => showCheckoutBranchDialog(context, ref),
        ),
        MenuFlyoutSubItem(
          text: const Text('Checkout branch'),
          items: (_) => [
            for (final b in branchesHere)
              MenuFlyoutItem(
                leading: const GeIcon(GeIcons.branchLocal, size: 16),
                text: Text(b.shortName),
                onPressed: () {
                  showCheckoutBranchDialog(
                    context,
                    ref,
                    branch: b.shortName,
                  );
                },
              ),
            if (branchesHere.isEmpty)
              MenuFlyoutItem(
                text: const Text('(no local branch here)'),
                onPressed: null,
              ),
          ],
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Push branch…',
          leading: const GeIcon(GeIcons.push, size: 16),
          onPressed: () => runPush(context, ref),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Merge into current branch…',
          leading: const GeIcon(GeIcons.merge, size: 16),
          onPressed: () => _mergeRevision(context, ref, revision),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Rebase current branch on…',
          leading: const GeIcon(GeIcons.rebase, size: 16),
          onPressed: () => _rebaseOnto(context, ref, revision),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Reset current branch to here…',
          onPressed: () =>
              showResetDialog(context, ref, revision: revision.id.sha),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Select in left panel',
          onPressed: branchesHere.isEmpty
              ? null
              : () => ref
                  .read(repoControllerProvider.notifier)
                  .selectRef(branchesHere.first.shortName),
        ),
        const MenuFlyoutSeparator(),
        geMenuItem(
          menuContext: menuContext,
          label: 'Create new branch here…',
          shortcut: 'Ctrl+B',
          leading: const GeIcon(GeIcons.branchCreate, size: 16),
          onPressed: () => showCreateBranchDialog(
            context,
            ref,
            startPoint: revision.id.sha,
          ),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Reset another branch to here…',
          onPressed: () => _resetAnotherBranch(context, ref, revision),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Rename branch…',
          leading: const GeIcon(GeIcons.renamed, size: 16),
          onPressed: () => showRenameBranchDialog(
            context,
            ref,
            currentName: branchesHere.isEmpty
                ? repo.currentBranch
                : branchesHere.first.shortName,
          ),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Delete branch…',
          leading: const GeIcon(GeIcons.branchDelete, size: 16),
          onPressed: () => showDeleteBranchDialog(
            context,
            ref,
            branchName: branchesHere.isEmpty
                ? null
                : branchesHere.first.shortName,
          ),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Create new tag here…',
          leading: const GeIcon(GeIcons.tagCreate, size: 16),
          onPressed: () => showCreateTagDialog(
            context,
            ref,
            revision: revision.id.sha,
          ),
        ),
        const MenuFlyoutSeparator(),
        geMenuItem(
          menuContext: menuContext,
          label: 'Checkout this commit…',
          shortcut: 'Ctrl+T',
          leading: const GeIcon(GeIcons.checkout, size: 16),
          onPressed: () => checkoutSelectedRevision(context, ref),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Revert this commit…',
          onPressed: () => _revertRevision(context, ref, revision),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Cherry pick this commit…',
          leading: const GeIcon(GeIcons.cherryPick, size: 16),
          onPressed: () => cherryPickSelected(context, ref),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Archive this commit…',
          onPressed: () => _archiveRevision(context, ref, revision),
        ),
        const MenuFlyoutSeparator(),
        geMenuItem(
          menuContext: menuContext,
          label: 'Compare with current branch',
          onPressed: () => _showRevisionDiffHint(context, revision),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'File history / Blame…',
          onPressed: () => showFileHistoryDialog(context, ref),
        ),
      ],
    ],
  );
}

Future<void> _run(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() op,
  String failTitle,
) async {
  try {
    await op();
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
    if (!context.mounted) return;
    if (ref.read(repoControllerProvider).hasConflicts) {
      await showConflictDialog(context, ref);
      return;
    }
    await displayInfoBar(
      context,
      builder: (ctx, close) => InfoBar(
        title: Text(failTitle),
        content: Text('$e'),
        severity: InfoBarSeverity.error,
        onClose: close,
      ),
    );
  }
}

Future<void> _mergeRevision(
  BuildContext context,
  WidgetRef ref,
  GitRevision revision,
) {
  return _run(context, ref, () async {
    await ref.read(repoControllerProvider).module!.merge(revision.id.sha);
  }, 'Merge failed');
}

Future<void> _rebaseOnto(
  BuildContext context,
  WidgetRef ref,
  GitRevision revision,
) {
  return _run(context, ref, () async {
    await ref.read(repoControllerProvider).module!.rebase(revision.id.sha);
  }, 'Rebase failed');
}

Future<void> _revertRevision(
  BuildContext context,
  WidgetRef ref,
  GitRevision revision,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => ContentDialog(
      title: const Text('Revert commit'),
      content: Text('Create a new commit that reverts ${revision.id.short}?'),
      actions: [
        Button(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Revert'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  await _run(context, ref, () async {
    await ref.read(repoControllerProvider).module!.revert(revision.id.sha);
  }, 'Revert failed');
}

Future<void> _archiveRevision(
  BuildContext context,
  WidgetRef ref,
  GitRevision revision,
) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  final dest = TextEditingController(
    text: '${module.workingDir}/archive-${revision.id.short}.zip',
  );
  final path = await showDialog<String>(
    context: context,
    builder: (ctx) => ContentDialog(
      title: const Text('Archive commit'),
      content: TextBox(controller: dest, placeholder: 'output.zip'),
      actions: [
        Button(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, dest.text.trim()),
          child: const Text('Archive'),
        ),
      ],
    ),
  );
  if (path == null || path.isEmpty || !context.mounted) return;
  await _run(context, ref, () async {
    await module.archiveZip(revision.id.sha, path);
  }, 'Archive failed');
}

Future<void> _resetAnotherBranch(
  BuildContext context,
  WidgetRef ref,
  GitRevision revision,
) async {
  final branches = ref
      .read(repoControllerProvider)
      .refs
      .where((r) => r.kind == GitRefKind.localBranch)
      .map((r) => r.shortName)
      .toList();
  if (branches.isEmpty) return;
  var selected = branches.first;
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => ContentDialog(
        title: const Text('Reset another branch to here'),
        content: ComboBox<String>(
          value: selected,
          items: [
            for (final b in branches) ComboBoxItem(value: b, child: Text(b)),
          ],
          onChanged: (v) {
            if (v != null) setLocal(() => selected = v);
          },
        ),
        actions: [
          Button(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, selected),
            child: const Text('Reset branch'),
          ),
        ],
      ),
    ),
  );
  if (name == null || !context.mounted) return;
  await _run(context, ref, () async {
    await ref
        .read(repoControllerProvider)
        .module!
        .forceBranch(name, revision.id.sha);
  }, 'Reset branch failed');
}

Future<void> _resetWorkingDirectory(BuildContext context, WidgetRef ref) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => ContentDialog(
      title: const Text('Reset changes'),
      content: const Text(
        'Discard all uncommitted changes in the working directory?',
      ),
      actions: [
        Button(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Reset'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  await _run(context, ref, () async {
    await ref.read(repoControllerProvider).module!.resetHardHead();
  }, 'Reset changes failed');
}

Future<void> _showRevisionDiffHint(
  BuildContext context,
  GitRevision revision,
) async {
  await displayInfoBar(
    context,
    builder: (ctx, close) => InfoBar(
      title: const Text('Compare'),
      content: Text(
        'Selected ${revision.id.short}. Open the Diff tab to inspect this commit.',
      ),
      severity: InfoBarSeverity.info,
      onClose: close,
    ),
  );
}
