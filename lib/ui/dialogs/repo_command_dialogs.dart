import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/repo_controller.dart';
import 'conflict_dialog.dart';

/// BOUNDARY: extra repo commands (tag/reset/cherry-pick/branch delete).
Future<void> showCreateTagDialog(
  BuildContext context,
  WidgetRef ref, {
  String? revision,
}) async {
  final name = TextEditingController();
  final message = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => ContentDialog(
      title: const Text('Create tag'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextBox(controller: name, placeholder: 'v1.0.0'),
          const SizedBox(height: 8),
          TextBox(controller: message, placeholder: 'Optional annotated message'),
        ],
      ),
      actions: [
        Button(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
      ],
    ),
  );
  if (ok != true || name.text.trim().isEmpty) return;
  if (!context.mounted) return;
  await _run(context, ref, () async {
    await ref.read(repoControllerProvider).module!.createTag(
          name.text.trim(),
          message: message.text.trim().isEmpty ? null : message.text.trim(),
          revision: revision,
        );
  }, 'Create tag failed');
}

Future<void> showResetDialog(
  BuildContext context,
  WidgetRef ref, {
  String? revision,
}) async {
  final selected = ref.read(repoControllerProvider).selected;
  final rev = TextEditingController(
    text: revision ??
        (selected == null || selected.isArtificial ? 'HEAD' : selected.id.sha),
  );
  var mode = 'mixed';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => ContentDialog(
        title: const Text('Reset current branch'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextBox(controller: rev, placeholder: 'commit / HEAD'),
            const SizedBox(height: 8),
            ComboBox<String>(
              value: mode,
              items: const [
                ComboBoxItem(value: 'soft', child: Text('soft')),
                ComboBoxItem(value: 'mixed', child: Text('mixed')),
                ComboBoxItem(value: 'hard', child: Text('hard')),
              ],
              onChanged: (v) {
                if (v != null) setLocal(() => mode = v);
              },
            ),
          ],
        ),
        actions: [
          Button(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reset')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  if (!context.mounted) return;
  await _run(context, ref, () async {
    await ref.read(repoControllerProvider).module!.resetTo(
          rev.text.trim(),
          mode: mode,
        );
  }, 'Reset failed');
}

Future<void> cherryPickSelected(BuildContext context, WidgetRef ref) async {
  final selected = ref.read(repoControllerProvider).selected;
  if (selected == null || selected.isArtificial) return;
  await _run(context, ref, () async {
    await ref.read(repoControllerProvider).module!.cherryPick(selected.id.sha);
  }, 'Cherry-pick failed');
}

Future<void> checkoutSelectedRevision(BuildContext context, WidgetRef ref) async {
  final selected = ref.read(repoControllerProvider).selected;
  if (selected == null || selected.isArtificial) return;
  await _run(context, ref, () async {
    await ref
        .read(repoControllerProvider)
        .module!
        .checkoutRevision(selected.id.sha);
  }, 'Checkout revision failed');
}

Future<void> showDeleteBranchDialog(
  BuildContext context,
  WidgetRef ref, {
  String? branchName,
}) async {
  final current = ref.read(repoControllerProvider).currentBranch;
  final name = TextEditingController(text: branchName ?? '');
  var force = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => ContentDialog(
        title: const Text('Delete branch'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextBox(
              controller: name,
              placeholder: current == null ? 'branch-name' : 'branch (not $current)',
            ),
            Checkbox(
              checked: force,
              onChanged: (v) => setLocal(() => force = v ?? false),
              content: const Text('Force delete (-D)'),
            ),
          ],
        ),
        actions: [
          Button(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    ),
  );
  if (ok != true || name.text.trim().isEmpty) return;
  if (!context.mounted) return;
  await _run(context, ref, () async {
    await ref
        .read(repoControllerProvider)
        .module!
        .deleteBranch(name.text.trim(), force: force);
  }, 'Delete branch failed');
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
