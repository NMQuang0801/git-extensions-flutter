import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/git_item_status.dart';
import '../../state/repo_controller.dart';

/// BOUNDARY: commit UI. Stage/commit failures → GitModule; list wrong → StatusParser.
Future<void> showCommitDialog(BuildContext context, WidgetRef ref) async {
  final repo = ref.read(repoControllerProvider);
  if (repo.module == null) return;

  await showDialog<void>(
    context: context,
    builder: (ctx) => const _CommitDialog(),
  );
}

class _CommitDialog extends ConsumerStatefulWidget {
  const _CommitDialog();

  @override
  ConsumerState<_CommitDialog> createState() => _CommitDialogState();
}

class _CommitDialogState extends ConsumerState<_CommitDialog> {
  final _message = TextEditingController();
  bool _amend = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(repoControllerProvider).status;
    final staged = status.where((s) => s.staged).toList();
    final unstaged =
        status.where((s) => s.unstaged || s.state == GitItemState.untracked).toList();

    return ContentDialog(
      constraints: const BoxConstraints(maxWidth: 720, maxHeight: 560),
      title: const Text('Commit'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: TextStyle(color: Colors.red)),
            ),
          Expanded(
            child: Row(
              children: [
                Expanded(child: _FileColumn(title: 'Unstaged', items: unstaged)),
                const SizedBox(width: 8),
                Expanded(child: _FileColumn(title: 'Staged', items: staged)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextBox(
            controller: _message,
            maxLines: 4,
            placeholder: 'Commit message',
          ),
          Checkbox(
            checked: _amend,
            onChanged: (v) => setState(() => _amend = v ?? false),
            content: const Text('Amend last commit'),
          ),
        ],
      ),
      actions: [
        Button(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        Button(
          onPressed: _busy ? null : () => _stageAll(unstaged),
          child: const Text('Stage all'),
        ),
        Button(
          onPressed: _busy ? null : () => _unstageAll(staged),
          child: const Text('Unstage all'),
        ),
        FilledButton(
          onPressed: _busy ? null : () => _commit(staged),
          child: Text(_busy ? 'Working…' : 'Commit'),
        ),
      ],
    );
  }

  Future<void> _stageAll(List<GitItemStatus> items) async {
    final module = ref.read(repoControllerProvider).module!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await module.stage(items.map((e) => e.path).toList());
      await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unstageAll(List<GitItemStatus> items) async {
    final module = ref.read(repoControllerProvider).module!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await module.unstage(items.map((e) => e.path).toList());
      await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commit(List<GitItemStatus> staged) async {
    final msg = _message.text.trim();
    if (msg.isEmpty) {
      setState(() => _error = 'Commit message is required.');
      return;
    }
    if (staged.isEmpty && !_amend) {
      setState(() => _error = 'Nothing staged.');
      return;
    }
    final module = ref.read(repoControllerProvider).module!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await module.commit(message: msg, amend: _amend);
      await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _FileColumn extends StatelessWidget {
  const _FileColumn({required this.title, required this.items});

  final String title;
  final List<GitItemStatus> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFCCCCCC)),
            ),
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, i) {
                final item = items[i];
                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  child: Text(
                    '${item.state.name}: ${item.displayPath}',
                    style: const TextStyle(fontSize: 12),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
