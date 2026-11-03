import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/repo_controller.dart';
import 'merge_rebase_dialogs.dart';

/// BOUNDARY: conflict resolve UI. Path list → ConflictParser / RepoState.conflicts.
Future<void> showConflictDialog(BuildContext context, WidgetRef ref) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => const _ConflictDialog(),
  );
}

class _ConflictDialog extends ConsumerStatefulWidget {
  const _ConflictDialog();

  @override
  ConsumerState<_ConflictDialog> createState() => _ConflictDialogState();
}

class _ConflictDialogState extends ConsumerState<_ConflictDialog> {
  bool _busy = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final conflicts = ref.watch(repoControllerProvider).conflicts;

    return ContentDialog(
      constraints: const BoxConstraints(maxWidth: 640, maxHeight: 480),
      title: Text('Resolve conflicts (${conflicts.length})'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: TextStyle(color: Colors.red)),
            ),
          const Text(
            'Choose Ours / Theirs, or mark resolved after editing in an external editor.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: conflicts.isEmpty
                ? const Center(child: Text('No remaining conflicts.'))
                : ListView.builder(
                    itemCount: conflicts.length,
                    itemBuilder: (context, i) {
                      final c = conflicts[i];
                      return Card(
                        child: ListTile(
                          title: Text(c.path),
                          subtitle: Text(c.stage.name),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Button(
                                onPressed: _busy
                                    ? null
                                    : () => _run(() async {
                                          await ref
                                              .read(repoControllerProvider)
                                              .module!
                                              .resolveOurs(c.path);
                                        }),
                                child: const Text('Ours'),
                              ),
                              const SizedBox(width: 4),
                              Button(
                                onPressed: _busy
                                    ? null
                                    : () => _run(() async {
                                          await ref
                                              .read(repoControllerProvider)
                                              .module!
                                              .resolveTheirs(c.path);
                                        }),
                                child: const Text('Theirs'),
                              ),
                              const SizedBox(width: 4),
                              Button(
                                onPressed: _busy
                                    ? null
                                    : () => _run(() async {
                                          await ref
                                              .read(repoControllerProvider)
                                              .module!
                                              .markResolved(c.path);
                                        }),
                                child: const Text('Mark resolved'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      actions: [
        Button(
          onPressed: _busy ? null : () => abortMerge(context, ref),
          child: const Text('Abort merge'),
        ),
        Button(
          onPressed: _busy ? null : () => abortRebase(context, ref),
          child: const Text('Abort rebase'),
        ),
        Button(
          onPressed: _busy ? null : () => continueRebase(context, ref),
          child: const Text('Continue rebase'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Future<void> _run(Future<void> Function() op) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await op();
      await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
