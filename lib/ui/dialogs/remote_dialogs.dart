import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../git/module.dart';
import '../../state/repo_controller.dart';

/// BOUNDARY: fetch/pull/push UI. Failures → GitModule remote methods.
Future<void> _showRemoteDialog(
  BuildContext context,
  WidgetRef ref, {
  required _RemoteAction action,
}) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;

  final remotes = await module.remotes();
  if (!context.mounted) return;

  final remoteController = TextEditingController(
    text: remotes.isNotEmpty ? remotes.first : 'origin',
  );
  final branchController = TextEditingController(
    text: ref.read(repoControllerProvider).currentBranch ?? '',
  );
  var forceWithLease = false;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setLocal) {
          return ContentDialog(
            title: Text(action.title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InfoLabel(
                  label: 'Remote',
                  child: TextBox(controller: remoteController),
                ),
                if (action != _RemoteAction.fetch) ...[
                  const SizedBox(height: 8),
                  InfoLabel(
                    label: 'Branch',
                    child: TextBox(controller: branchController),
                  ),
                ],
                if (action == _RemoteAction.push)
                  Checkbox(
                    checked: forceWithLease,
                    onChanged: (v) =>
                        setLocal(() => forceWithLease = v ?? false),
                    content: const Text('--force-with-lease'),
                  ),
              ],
            ),
            actions: [
              Button(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(action.title),
              ),
            ],
          );
        },
      );
    },
  );

  if (ok != true) return;
  if (!context.mounted) return;

  try {
    switch (action) {
      case _RemoteAction.fetch:
        await module.fetch(remote: remoteController.text.trim());
      case _RemoteAction.pull:
        await module.pull(
          remote: remoteController.text.trim(),
          branch: branchController.text.trim(),
        );
      case _RemoteAction.push:
        await module.push(
          remote: remoteController.text.trim(),
          branch: branchController.text.trim(),
          forceWithLease: forceWithLease,
        );
    }
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (!context.mounted) return;
    await displayInfoBar(
      context,
      builder: (ctx, close) => InfoBar(
        title: Text('${action.title} failed'),
        content: Text('$e'),
        severity: InfoBarSeverity.error,
        onClose: close,
      ),
    );
  }
}

enum _RemoteAction {
  fetch('Fetch'),
  pull('Pull'),
  push('Push');

  const _RemoteAction(this.title);
  final String title;
}

Future<void> runFetch(BuildContext context, WidgetRef ref) =>
    _showRemoteDialog(context, ref, action: _RemoteAction.fetch);

Future<void> runPull(BuildContext context, WidgetRef ref) =>
    _showRemoteDialog(context, ref, action: _RemoteAction.pull);

Future<void> runPush(BuildContext context, WidgetRef ref) =>
    _showRemoteDialog(context, ref, action: _RemoteAction.push);

Future<void> runPullMerge(BuildContext context, WidgetRef ref) =>
    _runRemoteNow(context, ref, 'Pull - merge', (module) => module.pull(rebase: false));

Future<void> runPullRebase(BuildContext context, WidgetRef ref) =>
    _runRemoteNow(context, ref, 'Pull - rebase', (module) => module.pull(rebase: true));

Future<void> runFetchAll(BuildContext context, WidgetRef ref) =>
    _runRemoteNow(context, ref, 'Fetch all', (module) => module.fetch(all: true));

Future<void> runFetchPruneAll(BuildContext context, WidgetRef ref) =>
    _runRemoteNow(
      context,
      ref,
      'Fetch and prune all',
      (module) => module.fetch(all: true, prune: true),
    );

Future<void> _runRemoteNow(
  BuildContext context,
  WidgetRef ref,
  String title,
  Future<void> Function(GitModule module) op,
) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await op(module);
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
    if (!context.mounted) return;
    await displayInfoBar(
      context,
      builder: (ctx, close) => InfoBar(
        title: Text('$title failed'),
        content: Text('$e'),
        severity: InfoBarSeverity.error,
        onClose: close,
      ),
    );
  }
}
