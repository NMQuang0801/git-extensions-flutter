import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/git_revision.dart';
import '../../state/console_log.dart';
import '../../state/repo_controller.dart';
import '../util/avatar_initials.dart';
import '../util/relative_time.dart';

/// BOUNDARY: bottom tabs. Diff/body load failures → GitModule helpers.
/// Do not spawn git here.
class CommitDetailsPanel extends ConsumerStatefulWidget {
  const CommitDetailsPanel({super.key});

  @override
  ConsumerState<CommitDetailsPanel> createState() =>
      _CommitDetailsPanelState();
}

class _CommitDetailsPanelState extends ConsumerState<CommitDetailsPanel> {
  int _tab = 0;
  String _body = '';
  String _diff = '';
  String _tree = '';
  ObjectIdToken? _loadedFor;

  @override
  void initState() {
    super.initState();
    ref.listenManual(repoControllerProvider, (prev, next) {
      final selected = next.selected;
      if (selected == null) return;
      if (_loadedFor == selected.id.sha) return;
      _loadedFor = selected.id.sha;
      _load(selected);
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repoControllerProvider);
    final selected = repo.selected;
    final console = ref.watch(consoleLogProvider);

    return Column(
      children: [
        SizedBox(
          height: 32,
          child: Row(
            children: [
              for (final (i, label) in [
                (0, 'Commit'),
                (1, 'Diff'),
                (2, 'File tree'),
                (3, 'Console'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ToggleButton(
                    checked: _tab == i,
                    onChanged: (_) => setState(() => _tab = i),
                    child: Text(label),
                  ),
                ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: switch (_tab) {
            0 => _CommitTab(revision: selected, body: _body),
            1 => _ScrollText(_diff),
            2 => _ScrollText(_tree),
            _ => _ScrollText(console.join('\n')),
          },
        ),
      ],
    );
  }

  Future<void> _load(GitRevision revision) async {
    final module = ref.read(repoControllerProvider).module;
    if (module == null) return;
    try {
      final body = revision.isArtificial
          ? ''
          : await module.commitBody(revision.id.sha);
      final diff = await module.diffForSelection(revision: revision);
      final tree = revision.isArtificial
          ? '(working tree / index — see Diff tab)'
          : await module.fileTree(revision.id.sha);
      if (!mounted) return;
      setState(() {
        _body = body.trim();
        _diff = diff;
        _tree = tree;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _body = '';
        _diff = e.toString();
        _tree = '';
      });
    }
  }
}

typedef ObjectIdToken = String;

class _CommitTab extends StatelessWidget {
  const _CommitTab({required this.revision, required this.body});

  final GitRevision? revision;
  final String body;

  @override
  Widget build(BuildContext context) {
    if (revision == null) {
      return const Center(child: Text('Select a revision'));
    }
    if (revision!.isArtificial) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          revision!.kind == RevisionKind.workTree
              ? 'Working directory changes (unstaged). Use Commit dialog to stage.'
              : 'Staging area (index). Use Commit dialog to commit.',
        ),
      );
    }

    final r = revision!;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AvatarInitials(r.author, radius: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${r.author} <${r.authorEmail}>',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('Commit: ${r.id.sha}',
                      style: const TextStyle(fontFamily: 'Consolas')),
                  if (r.parentIds.isNotEmpty)
                    Text(
                      'Parents: ${r.parentIds.map((p) => p.short).join(', ')}',
                      style: const TextStyle(fontFamily: 'Consolas'),
                    ),
                  Text(relativeTime(r.authorDate)),
                  if (r.refNames.isNotEmpty)
                    Text('Refs: ${r.refNames.join(', ')}'),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SelectableText(
          body.isEmpty ? r.subject : body,
          style: const TextStyle(fontFamily: 'Consolas', fontSize: 13),
        ),
      ],
    );
  }
}

class _ScrollText extends StatelessWidget {
  const _ScrollText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: SingleChildScrollView(
        child: SelectableText(
          text.isEmpty ? '(empty)' : text,
          style: const TextStyle(fontFamily: 'Consolas', fontSize: 12),
        ),
      ),
    );
  }
}
