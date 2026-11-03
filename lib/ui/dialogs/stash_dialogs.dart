import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/repo_controller.dart';

/// BOUNDARY: stash UI. List wrong → StashParser; git fail → GitModule.stash*.
Future<void> showStashPushDialog(BuildContext context, WidgetRef ref) async {
  final message = TextEditingController();
  var includeUntracked = false;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => ContentDialog(
        title: const Text('Stash changes'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextBox(controller: message, placeholder: 'Optional message'),
            const SizedBox(height: 8),
            Checkbox(
              checked: includeUntracked,
              onChanged: (v) => setLocal(() => includeUntracked = v ?? false),
              content: const Text('Include untracked (-u)'),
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
            child: const Text('Stash'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;

  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await module.stashPush(
      message: message.text.trim(),
      includeUntracked: includeUntracked,
    );
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (!context.mounted) return;
    await _error(context, 'Stash failed', e);
  }
}

Future<void> stashApplyAt(
  BuildContext context,
  WidgetRef ref,
  int index, {
  bool pop = false,
}) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    if (pop) {
      await module.stashPop(index);
    } else {
      await module.stashApply(index);
    }
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (!context.mounted) return;
    await _error(context, pop ? 'Stash pop failed' : 'Stash apply failed', e);
  }
}

Future<void> stashDropAt(
  BuildContext context,
  WidgetRef ref,
  int index,
) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await module.stashDrop(index);
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (!context.mounted) return;
    await _error(context, 'Stash drop failed', e);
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
