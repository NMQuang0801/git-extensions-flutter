import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/git_ref.dart';
import '../../git/module.dart';
import '../../state/repo_controller.dart';
import 'conflict_dialog.dart';

/// BOUNDARY: merge/rebase dialogs. Conflicts → open ConflictDialog.
Future<void> showMergeDialog(BuildContext context, WidgetRef ref) async {
  await _showBranchPickDialog(
    context,
    ref,
    title: 'Merge branch',
    actionLabel: 'Merge',
    run: (module, branch, noFf) => module.merge(branch, noFf: noFf),
    showNoFf: true,
  );
}

Future<void> showRebaseDialog(BuildContext context, WidgetRef ref) async {
  await _showBranchPickDialog(
    context,
    ref,
    title: 'Rebase onto',
    actionLabel: 'Rebase',
    run: (module, branch, _) => module.rebase(branch),
    showNoFf: false,
  );
}

Future<void> abortMerge(BuildContext context, WidgetRef ref) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await module.mergeAbort();
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (!context.mounted) return;
    await _error(context, 'Merge abort failed', e);
  }
}

Future<void> abortRebase(BuildContext context, WidgetRef ref) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await module.rebaseAbort();
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (!context.mounted) return;
    await _error(context, 'Rebase abort failed', e);
  }
}

Future<void> continueRebase(BuildContext context, WidgetRef ref) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await module.rebaseContinue();
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (!context.mounted) return;
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
    if (ref.read(repoControllerProvider).hasConflicts && context.mounted) {
      await showConflictDialog(context, ref);
    } else if (context.mounted) {
      await _error(context, 'Rebase continue failed', e);
    }
  }
}

Future<void> _showBranchPickDialog(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String actionLabel,
  required Future<void> Function(GitModule module, String branch, bool noFf)
      run,
  required bool showNoFf,
}) async {
  final repo = ref.read(repoControllerProvider);
  final module = repo.module;
  if (module == null) return;

  final branches = repo.refs
      .where(
        (r) =>
            r.kind == GitRefKind.localBranch ||
            r.kind == GitRefKind.remoteBranch,
      )
      .map((r) => r.shortName)
      .where((n) => n != repo.currentBranch)
      .toList();

  if (branches.isEmpty) {
    await displayInfoBar(
      context,
      builder: (ctx, close) => InfoBar(
        title: const Text('No branches'),
        content: const Text('Nothing to merge/rebase onto.'),
        severity: InfoBarSeverity.warning,
        onClose: close,
      ),
    );
    return;
  }

  var selected = branches.first;
  var noFf = false;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => ContentDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InfoLabel(
              label: 'Branch',
              child: ComboBox<String>(
                value: selected,
                items: [
                  for (final b in branches)
                    ComboBoxItem(value: b, child: Text(b)),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => selected = v);
                },
              ),
            ),
            if (showNoFf) ...[
              const SizedBox(height: 8),
              Checkbox(
                checked: noFf,
                onChanged: (v) => setLocal(() => noFf = v ?? false),
                content: const Text('--no-ff'),
              ),
            ],
          ],
        ),
        actions: [
          Button(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(actionLabel),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;

  try {
    await run(module, selected, noFf);
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
    if (!context.mounted) return;
    if (ref.read(repoControllerProvider).hasConflicts) {
      await showConflictDialog(context, ref);
    } else {
      await _error(context, '$actionLabel failed', e);
    }
  }
}

Future<void> _error(BuildContext context, String title, Object e) {
  return displayInfoBar(
    context,
    builder: (ctx, close) => InfoBar(
      title: Text(title),
      content: Text('$e'),
      severity: InfoBarSeverity.error,
      onClose: close,
    ),
  );
}
