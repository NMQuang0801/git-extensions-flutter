import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../state/repo_controller.dart';
import '../util/folder_picker.dart';

/// BOUNDARY: clone / init UI. Git failures → GitModule.clone/init.
Future<void> showCloneDialog(BuildContext context, WidgetRef ref) async {
  final url = TextEditingController();
  final dest = TextEditingController();
  final branch = TextEditingController();
  var recursive = false;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => ContentDialog(
        constraints: const BoxConstraints(maxWidth: 560),
        title: const Text('Clone repository'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InfoLabel(
              label: 'Repository URL',
              child: TextBox(
                controller: url,
                placeholder: 'https://github.com/org/repo.git',
              ),
            ),
            const SizedBox(height: 8),
            InfoLabel(
              label: 'Destination',
              child: Row(
                children: [
                  Expanded(child: TextBox(controller: dest)),
                  const SizedBox(width: 6),
                  Button(
                    onPressed: () async {
                      final path = await FolderPicker.pick(
                        ctx,
                        title: 'Clone destination parent folder',
                      );
                      if (path == null) return;
                      final name = _repoNameFromUrl(url.text.trim());
                      dest.text = p.join(path, name);
                    },
                    child: const Text('Browse…'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            InfoLabel(
              label: 'Branch (optional)',
              child: TextBox(controller: branch),
            ),
            const SizedBox(height: 8),
            Checkbox(
              checked: recursive,
              onChanged: (v) => setLocal(() => recursive = v ?? false),
              content: const Text('Clone submodules (--recursive)'),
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
            child: const Text('Clone'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  if (url.text.trim().isEmpty || dest.text.trim().isEmpty) return;

  await ref.read(repoControllerProvider.notifier).cloneAndOpen(
        url: url.text.trim(),
        destination: dest.text.trim(),
        branch: branch.text.trim().isEmpty ? null : branch.text.trim(),
        recursive: recursive,
      );
}

Future<void> showInitDialog(BuildContext context, WidgetRef ref) async {
  final path = await FolderPicker.pick(
    context,
    title: 'Create new repository in folder',
  );
  if (path == null) return;
  await ref.read(repoControllerProvider.notifier).initAndOpen(path);
}

String _repoNameFromUrl(String url) {
  if (url.isEmpty) return 'repo';
  var s = url;
  if (s.endsWith('.git')) s = s.substring(0, s.length - 4);
  final slash = s.replaceAll('\\', '/').lastIndexOf('/');
  final name = slash < 0 ? s : s.substring(slash + 1);
  return name.isEmpty ? 'repo' : name;
}
