import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/repo_controller.dart';

/// BOUNDARY: branch checkout/create UI. Git failures → GitModule.checkout/createBranch.
Future<void> checkoutBranch(
  BuildContext context,
  WidgetRef ref,
  String name,
) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await module.checkout(name);
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (context.mounted) {
      await displayInfoBar(
        context,
        builder: (ctx, close) => InfoBar(
          title: const Text('Checkout failed'),
          content: Text('$e'),
          severity: InfoBarSeverity.error,
          onClose: close,
        ),
      );
    }
  }
}

Future<void> showCreateBranchDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final controller = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => ContentDialog(
      title: const Text('Create branch'),
      content: TextBox(
        controller: controller,
        placeholder: 'branch-name',
      ),
      actions: [
        Button(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: const Text('Create & checkout'),
        ),
      ],
    ),
  );
  if (name == null || name.isEmpty) return;
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;
  try {
    await module.createBranch(name);
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
  } catch (e) {
    if (context.mounted) {
      await displayInfoBar(
        context,
        builder: (ctx, close) => InfoBar(
          title: const Text('Create branch failed'),
          content: Text('$e'),
          severity: InfoBarSeverity.error,
          onClose: close,
        ),
      );
    }
  }
}
