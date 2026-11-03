import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/git_revision.dart';
import '../../domain/object_id.dart';
import '../../state/repo_controller.dart';
import '../util/avatar_initials.dart';
import '../util/relative_time.dart';

/// BOUNDARY: revision table + simple graph column ONLY.
/// Wrong commit list data → parser / RepoController, not this file.
/// Layout/selection chrome bugs → here.
class RevisionGrid extends ConsumerWidget {
  const RevisionGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repoControllerProvider);
    final rows = repo.filteredRevisions;
    final selected = repo.selectedId;

    return Column(
      children: [
        Container(
          height: 28,
          color: const Color(0xFFE8E8E8),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: const Row(
            children: [
              SizedBox(width: 28, child: Text(' ', style: TextStyle(fontSize: 12))),
              Expanded(flex: 5, child: Text('Message', style: _headerStyle)),
              Expanded(flex: 2, child: Text('Author', style: _headerStyle)),
              Expanded(child: Text('Date', style: _headerStyle)),
              SizedBox(width: 72, child: Text('Commit', style: _headerStyle)),
            ],
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? const Center(child: Text('No revisions'))
              : ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final rev = rows[index];
                    final isSelected = rev.id == selected;
                    return _RevisionRow(
                      revision: rev,
                      selected: isSelected,
                      onTap: () => ref
                          .read(repoControllerProvider.notifier)
                          .selectRevision(rev.id),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

const _headerStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w600);

class _RevisionRow extends StatelessWidget {
  const _RevisionRow({
    required this.revision,
    required this.selected,
    required this.onTap,
  });

  final GitRevision revision;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? const Color(0xFFCCE8FF)
        : revision.isArtificial
            ? const Color(0xFFF7F7F7)
            : const Color(0xFFFFFFFF);

    final message = revision.isArtificial
        ? revision.subject
        : [
            if (revision.refNames.isNotEmpty)
              '[${revision.refNames.join(', ')}] ',
            revision.subject,
          ].join();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 26,
        color: bg,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: _GraphDot(kind: revision.kind, id: revision.id),
            ),
            Expanded(
              flex: 5,
              child: Text(
                message,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: revision.isArtificial
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: revision.isArtificial
                  ? const SizedBox.shrink()
                  : Row(
                      children: [
                        AvatarInitials(revision.author),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            revision.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
            ),
            Expanded(
              child: Text(
                revision.isArtificial
                    ? ''
                    : relativeTime(revision.authorDate),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            SizedBox(
              width: 72,
              child: Text(
                revision.isArtificial ? '' : revision.id.short,
                style: const TextStyle(fontSize: 12, fontFamily: 'Consolas'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GraphDot extends StatelessWidget {
  const _GraphDot({required this.kind, required this.id});

  final RevisionKind kind;
  final ObjectId id;

  @override
  Widget build(BuildContext context) {
    if (kind == RevisionKind.workTree) {
      return const Icon(Icons.edit_note, size: 14, color: Color(0xFF2E7D32));
    }
    if (kind == RevisionKind.stagingArea) {
      return const Icon(Icons.inventory_2_outlined,
          size: 14, color: Color(0xFF1565C0));
    }
    return CustomPaint(
      size: const Size(16, 16),
      painter: _LanePainter(),
    );
  }
}

class _LanePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF2E7D32)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final cx = size.width / 2;
    canvas.drawLine(Offset(cx, 0), Offset(cx, size.height), paint);
    canvas.drawCircle(
      Offset(cx, size.height / 2),
      3.5,
      Paint()..color = const Color(0xFF2E7D32),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
