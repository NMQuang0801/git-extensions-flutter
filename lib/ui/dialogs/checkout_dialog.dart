import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/git_ref.dart';
import '../../state/repo_controller.dart';
import 'branch_dialogs.dart';

/// BOUNDARY: checkout branch picker. Git failures → checkoutBranch.
Future<void> showCheckoutBranchDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final repo = ref.read(repoControllerProvider);
  if (!repo.isOpen) return;

  final branches = [
    ...repo.refs.where((r) => r.kind == GitRefKind.localBranch),
    ...repo.refs.where((r) => r.kind == GitRefKind.remoteBranch),
  ];
  if (branches.isEmpty) return;

  var selected = branches
          .where((b) => b.shortName == repo.currentBranch || b.isHead)
          .map((b) => b.shortName)
          .firstOrNull ??
      branches.first.shortName;

  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => ContentDialog(
        title: const Text('Checkout branch'),
        content: ComboBox<String>(
          value: selected,
          items: [
            for (final b in branches)
              ComboBoxItem(
                value: b.shortName,
                child: Text(b.shortName),
              ),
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
            child: const Text('Checkout'),
          ),
        ],
      ),
    ),
  );
  if (name == null || name.isEmpty) return;
  if (!context.mounted) return;
  await checkoutBranch(context, ref, name);
}
