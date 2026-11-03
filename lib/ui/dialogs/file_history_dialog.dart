import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/blame_line.dart';
import '../../domain/git_revision.dart';
import '../../state/repo_controller.dart';
import '../util/relative_time.dart';

/// BOUNDARY: file history + blame UI. Parse bugs → RevisionLogParser / BlameParser.
Future<void> showFileHistoryDialog(
  BuildContext context,
  WidgetRef ref, {
  String? initialPath,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => _FileHistoryDialog(initialPath: initialPath),
  );
}

class _FileHistoryDialog extends ConsumerStatefulWidget {
  const _FileHistoryDialog({this.initialPath});

  final String? initialPath;

  @override
  ConsumerState<_FileHistoryDialog> createState() => _FileHistoryDialogState();
}

class _FileHistoryDialogState extends ConsumerState<_FileHistoryDialog> {
  late final TextEditingController _path;
  List<GitRevision> _history = const [];
  List<BlameLine> _blame = const [];
  bool _busy = false;
  String? _error;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _path = TextEditingController(text: widget.initialPath ?? '');
  }

  @override
  void dispose() {
    _path.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ContentDialog(
      constraints: const BoxConstraints(maxWidth: 820, maxHeight: 560),
      title: const Text('File history / Blame'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextBox(
                  controller: _path,
                  placeholder: 'path/to/file.dart',
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : _load,
                child: Text(_busy ? '…' : 'Load'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              ToggleButton(
                checked: _tab == 0,
                onChanged: (_) => setState(() => _tab = 0),
                child: const Text('History'),
              ),
              const SizedBox(width: 4),
              ToggleButton(
                checked: _tab == 1,
                onChanged: (_) => setState(() => _tab = 1),
                child: const Text('Blame'),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: TextStyle(color: Colors.red)),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: _tab == 0 ? _historyView() : _blameView(),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _historyView() {
    if (_history.isEmpty) {
      return const Center(child: Text('No history loaded'));
    }
    return ListView.builder(
      itemCount: _history.length,
      itemBuilder: (context, i) {
        final r = _history[i];
        return ListTile(
          title: Text(r.subject, style: const TextStyle(fontSize: 12)),
          subtitle: Text(
            '${r.author} · ${relativeTime(r.authorDate)} · ${r.id.short}',
            style: const TextStyle(fontSize: 11),
          ),
        );
      },
    );
  }

  Widget _blameView() {
    if (_blame.isEmpty) {
      return const Center(child: Text('No blame loaded'));
    }
    return ListView.builder(
      itemCount: _blame.length,
      itemBuilder: (context, i) {
        final b = _blame[i];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Text(
                  b.id.short,
                  style: const TextStyle(fontFamily: 'Consolas', fontSize: 11),
                ),
              ),
              SizedBox(
                width: 100,
                child: Text(
                  b.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '${b.lineNumber}',
                  style: const TextStyle(fontFamily: 'Consolas', fontSize: 11),
                ),
              ),
              Expanded(
                child: Text(
                  b.content,
                  style: const TextStyle(fontFamily: 'Consolas', fontSize: 11),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _load() async {
    final path = _path.text.trim();
    if (path.isEmpty) {
      setState(() => _error = 'Path required');
      return;
    }
    final module = ref.read(repoControllerProvider).module;
    if (module == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final history = await module.fileHistory(path);
      final blame = await module.blame(path);
      setState(() {
        _history = history;
        _blame = blame;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
