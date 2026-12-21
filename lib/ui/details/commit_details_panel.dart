import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/changed_file.dart';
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
  int _tab = 1;
  String _body = '';
  String _tree = '';
  List<ChangedFile> _files = const [];
  String? _selectedPath;
  String _fileDiff = '';
  String? _loadedKey;
  int _loadGen = 0;

  @override
  void initState() {
    super.initState();
    ref.listenManual(repoControllerProvider, (prev, next) {
      _maybeLoad(next);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _maybeLoad(ref.read(repoControllerProvider));
    });
  }

  void _maybeLoad(RepoState state) {
    final selected = state.selected;
    if (selected == null) return;
    final key =
        '${selected.id.sha}|${state.status.length}|${state.revisions.length}|${state.busy}';
    if (state.busy) return;
    if (_loadedKey == key) return;
    _loadedKey = key;
    _load(selected);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repoControllerProvider);
    final selected = repo.selected;
    final console = ref.watch(consoleLogProvider);

    return Column(
      children: [
        Container(
          height: 26,
          color: const Color(0xFFF3F3F3),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              for (final (i, label) in [
                (0, 'Commit'),
                (1, 'Diff'),
                (2, 'File tree'),
                (3, 'Console'),
              ])
                _TabChip(
                  label: label,
                  selected: _tab == i,
                  onTap: () => setState(() => _tab = i),
                ),
            ],
          ),
        ),
        Container(height: 1, color: const Color(0xFFC8C8C8)),
        Expanded(
          child: switch (_tab) {
            0 => _CommitTab(revision: selected, body: _body),
            1 => _DiffSplit(
                files: _files,
                selectedPath: _selectedPath,
                diff: _fileDiff,
                onSelect: _selectFile,
              ),
            2 => _FileTreeView(tree: _tree),
            _ => _ScrollText(console.join('\n')),
          },
        ),
      ],
    );
  }

  Future<void> _load(GitRevision revision) async {
    final module = ref.read(repoControllerProvider).module;
    if (module == null) return;
    final gen = ++_loadGen;
    try {
      final body = revision.isArtificial
          ? ''
          : await module.commitBody(revision.id.sha);
      final files = await module.changedFiles(revision);
      final tree = revision.isArtificial
          ? ''
          : await module.fileTree(revision.id.sha);
      if (!mounted || gen != _loadGen) return;
      final keep = files.any((f) => f.path == _selectedPath)
          ? _selectedPath
          : (files.isEmpty ? null : files.first.path);
      setState(() {
        _body = body.trim();
        _files = files;
        _tree = tree;
        _selectedPath = keep;
        _fileDiff = files.isEmpty ? '' : _fileDiff;
      });
      if (keep != null) {
        await _loadFileDiff(revision, keep, gen);
      } else if (mounted && gen == _loadGen) {
        setState(() => _fileDiff = '');
      }
    } catch (e) {
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _body = '';
        _files = const [];
        _fileDiff = e.toString();
        _tree = '';
      });
    }
  }

  Future<void> _selectFile(String path) async {
    final revision = ref.read(repoControllerProvider).selected;
    if (revision == null) return;
    setState(() => _selectedPath = path);
    await _loadFileDiff(revision, path, _loadGen);
  }

  Future<void> _loadFileDiff(
    GitRevision revision,
    String path,
    int gen,
  ) async {
    final module = ref.read(repoControllerProvider).module;
    if (module == null) return;
    try {
      final diff = await module.diffForSelection(revision: revision, path: path);
      if (!mounted || gen != _loadGen) return;
      setState(() => _fileDiff = diff);
    } catch (e) {
      if (!mounted || gen != _loadGen) return;
      setState(() => _fileDiff = e.toString());
    }
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 2, top: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFFFFF) : const Color(0x00FFFFFF),
          border: Border(
            top: BorderSide(
              color: selected ? const Color(0xFF0078D4) : const Color(0x00FFFFFF),
              width: 2,
            ),
            left: BorderSide(
              color: selected ? const Color(0xFFC8C8C8) : const Color(0x00FFFFFF),
            ),
            right: BorderSide(
              color: selected ? const Color(0xFFC8C8C8) : const Color(0x00FFFFFF),
            ),
          ),
        ),
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}

class _DiffSplit extends StatelessWidget {
  const _DiffSplit({
    required this.files,
    required this.selectedPath,
    required this.diff,
    required this.onSelect,
  });

  final List<ChangedFile> files;
  final String? selectedPath;
  final String diff;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 240,
          child: ColoredBox(
            color: const Color(0xFFFAFAFA),
            child: files.isEmpty
                ? const Center(
                    child: Text(
                      'No changed files',
                      style: TextStyle(fontSize: 12),
                    ),
                  )
                : ListView.builder(
                    itemCount: files.length,
                    itemBuilder: (context, i) {
                      final f = files[i];
                      final selected = f.path == selectedPath;
                      return GestureDetector(
                        onTap: () => onSelect(f.path),
                        child: Container(
                          color: selected
                              ? const Color(0xFFCCE8FF)
                              : const Color(0x00000000),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Row(
                            children: [
                              _StatusMark(f.statusLabel),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  f.displayPath,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
        Container(width: 1, color: const Color(0xFFC8C8C8)),
        Expanded(child: _UnifiedDiffView(diff: diff)),
      ],
    );
  }
}

class _StatusMark extends StatelessWidget {
  const _StatusMark(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = switch (label) {
      'A' || '?' => const Color(0xFF2E8B57),
      'D' => const Color(0xFFC0392B),
      'R' || 'C' => const Color(0xFF2E86C1),
      _ => const Color(0xFFD4A017),
    };
    return Container(
      width: 16,
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _UnifiedDiffView extends StatelessWidget {
  const _UnifiedDiffView({required this.diff});

  final String diff;

  @override
  Widget build(BuildContext context) {
    if (diff.trim().isEmpty) {
      return const Center(
        child: Text('No diff', style: TextStyle(fontSize: 12)),
      );
    }
    final rows = _parseDiff(diff);
    return ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: ListView.builder(
        itemCount: rows.length,
        itemBuilder: (context, i) {
          final row = rows[i];
          return Container(
            color: row.background,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 36,
                  child: Text(
                    row.oldNo,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'Consolas',
                      color: Color(0xFF888888),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 36,
                  child: Text(
                    row.newNo,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'Consolas',
                      color: Color(0xFF888888),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    row.text,
                    style: const TextStyle(
                      fontSize: 12,
                      fontFamily: 'Consolas',
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DiffRow {
  const _DiffRow({
    required this.oldNo,
    required this.newNo,
    required this.text,
    required this.background,
  });

  final String oldNo;
  final String newNo;
  final String text;
  final Color background;
}

List<_DiffRow> _parseDiff(String diff) {
  final rows = <_DiffRow>[];
  var oldNo = 0;
  var newNo = 0;
  for (final line in diff.split('\n')) {
    if (line.startsWith('@@')) {
      final match =
          RegExp(r'@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@').firstMatch(line);
      if (match != null) {
        oldNo = int.parse(match.group(1)!);
        newNo = int.parse(match.group(2)!);
      }
      rows.add(
        _DiffRow(
          oldNo: '',
          newNo: '',
          text: line,
          background: const Color(0xFFE8F4FC),
        ),
      );
      continue;
    }
    if (line.startsWith('+') && !line.startsWith('+++')) {
      rows.add(
        _DiffRow(
          oldNo: '',
          newNo: '$newNo',
          text: line,
          background: const Color(0xFFE6F4EA),
        ),
      );
      newNo++;
      continue;
    }
    if (line.startsWith('-') && !line.startsWith('---')) {
      rows.add(
        _DiffRow(
          oldNo: '$oldNo',
          newNo: '',
          text: line,
          background: const Color(0xFFFDECEA),
        ),
      );
      oldNo++;
      continue;
    }
    if (line.startsWith(' ') ||
        (line.isNotEmpty &&
            !line.startsWith('diff ') &&
            !line.startsWith('index ') &&
            !line.startsWith('---') &&
            !line.startsWith('+++') &&
            !line.startsWith('new file') &&
            !line.startsWith('deleted file'))) {
      rows.add(
        _DiffRow(
          oldNo: oldNo == 0 ? '' : '$oldNo',
          newNo: newNo == 0 ? '' : '$newNo',
          text: line,
          background: const Color(0xFFFFFFFF),
        ),
      );
      if (oldNo > 0) oldNo++;
      if (newNo > 0) newNo++;
      continue;
    }
    rows.add(
      _DiffRow(
        oldNo: '',
        newNo: '',
        text: line,
        background: const Color(0xFFF7F7F7),
      ),
    );
  }
  return rows;
}

class _FileTreeView extends StatelessWidget {
  const _FileTreeView({required this.tree});

  final String tree;

  @override
  Widget build(BuildContext context) {
    final paths = tree
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (paths.isEmpty) {
      return const Center(
        child: Text(
          'Select a commit to view the file tree',
          style: TextStyle(fontSize: 12),
        ),
      );
    }
    return ListView.builder(
      itemCount: paths.length,
      itemBuilder: (context, i) {
        final path = paths[i];
        final depth = '/'.allMatches(path).length;
        final name = path.split('/').last;
        return Padding(
          padding: EdgeInsets.only(left: 8.0 + depth * 12, top: 1, bottom: 1),
          child: Text(name, style: const TextStyle(fontSize: 12)),
        );
      },
    );
  }
}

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
