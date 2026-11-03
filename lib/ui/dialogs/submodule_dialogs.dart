import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/repo_controller.dart';

/// BOUNDARY: submodule actions. List wrong → SubmoduleParser.
Future<void> submoduleUpdate(BuildContext context, WidgetRef ref) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await module.submoduleUpdate();
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (!context.mounted) return;
    await displayInfoBar(
      context,
      builder: (ctx, close) => InfoBar(
        title: const Text('Submodule update failed'),
        content: Text('$e'),
        severity: InfoBarSeverity.error,
        onClose: close,
      ),
    );
  }
}

Future<void> submoduleSync(BuildContext context, WidgetRef ref) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await module.submoduleSync();
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (!context.mounted) return;
    await displayInfoBar(
      context,
      builder: (ctx, close) => InfoBar(
        title: const Text('Submodule sync failed'),
        content: Text('$e'),
        severity: InfoBarSeverity.error,
        onClose: close,
      ),
    );
  }
}
