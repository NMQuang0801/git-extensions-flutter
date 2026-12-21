import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/artificial_change_counts.dart';
import '../../domain/git_revision.dart';
import '../../state/repo_controller.dart';
import '../menus/revision_context_menu.dart';
import '../util/avatar_initials.dart';
import '../util/relative_time.dart';
import 'revision_graph.dart';

/// BOUNDARY: revision table + graph column ONLY.
/// Wrong commit list data → parser / RepoController, not this file.
/// Layout/selection chrome bugs → here.
class RevisionGrid extends ConsumerWidget {
  const RevisionGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repoControllerProvider);
    final allRows = repo.revisions;
    final rows = repo.filteredRevisions;
    final selected = repo.selectedId;
    final layout = RevisionGraphLayout.build(allRows);
    final layoutBySha = <String, GraphRowLayout>{
      for (var i = 0; i < allRows.length; i++) allRows[i].id.sha: layout[i],
    };
    var maxLanes = 1;
    for (final row in layout) {
      if (row.laneCount > maxLanes) maxLanes = row.laneCount;
    }
    final graphWidth = (maxLanes * 14.0 + 16).clamp(36.0, 160.0);

    return Column(
      children: [
        Container(
          height: 24,
          color: const Color(0xFFF0F0F0),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              SizedBox(
                width: graphWidth,
                child: const Text('Graph', style: _headerStyle),
              ),
              const Expanded(flex: 5, child: Text('Message', style: _headerStyle)),
              const Expanded(flex: 2, child: Text('Author', style: _headerStyle)),
              const SizedBox(
                width: 88,
                child: Text('Date', style: _headerStyle),
              ),
              const SizedBox(
                width: 72,
                child: Text('Commit', style: _headerStyle),
              ),
            ],
          ),
        ),
        Container(height: 1, color: const Color(0xFFC8C8C8)),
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
                      graph: layoutBySha[rev.id.sha],
                      graphWidth: graphWidth,
                      counts: switch (rev.kind) {
                        RevisionKind.workTree => repo.workTreeCounts,
                        RevisionKind.stagingArea => repo.indexCounts,
                        RevisionKind.commit => null,
                      },
                      onTap: () => ref
                          .read(repoControllerProvider.notifier)
                          .selectRevision(rev.id),
                      onContextMenu: (pos) => showRevisionContextMenu(
                        context: context,
                        ref: ref,
                        revision: rev,
                        globalPosition: pos,
                      ),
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
    required this.graph,
    required this.graphWidth,
    required this.counts,
    required this.onTap,
    required this.onContextMenu,
  });

  final GitRevision revision;
  final bool selected;
  final GraphRowLayout? graph;
  final double graphWidth;
  final ArtificialChangeCounts? counts;
  final VoidCallback onTap;
  final ValueChanged<Offset> onContextMenu;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? const Color(0xFFCCE8FF) : const Color(0xFFFFFFFF);

    return GestureDetector(
      onTap: onTap,
      onSecondaryTapDown: (details) => onContextMenu(details.globalPosition),
      child: Container(
        height: 22,
        color: bg,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            SizedBox(
              width: graphWidth,
              height: 22,
              child: _GraphCell(revision: revision, layout: graph),
            ),
            Expanded(
              flex: 5,
              child: Row(
                children: [
                  for (final name in revision.refNames.take(3))
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: _RefLabel(name),
                    ),
                  Flexible(
                    child: Text(
                      revision.subject,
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
                  if (counts != null) ...[
                    const SizedBox(width: 8),
                    _ChangeCountBadges(counts: counts!),
                  ],
                ],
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
            SizedBox(
              width: 88,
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

class _ChangeCountBadges extends StatelessWidget {
  const _ChangeCountBadges({required this.counts});

  final ArtificialChangeCounts counts;

  @override
  Widget build(BuildContext context) {
    if (!counts.hasChanges) {
      return const Icon(
        Icons.check_circle,
        size: 13,
        color: Color(0xFF2E8B57),
        key: Key('artificial-clean'),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (counts.changed > 0)
          _CountBadge(
            key: const Key('artificial-changed'),
            icon: Icons.check,
            color: const Color(0xFF2E8B57),
            count: counts.changed,
          ),
        if (counts.added > 0)
          _CountBadge(
            key: const Key('artificial-added'),
            icon: Icons.add_circle,
            color: const Color(0xFF1F8A4C),
            count: counts.added,
          ),
        if (counts.deleted > 0)
          _CountBadge(
            key: const Key('artificial-deleted'),
            icon: Icons.remove_circle,
            color: const Color(0xFFC0392B),
            count: counts.deleted,
          ),
      ],
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({
    super.key,
    required this.icon,
    required this.color,
    required this.count,
  });

  final IconData icon;
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 2),
          Text('$count', style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

class _RefLabel extends StatelessWidget {
  const _RefLabel(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final remote = name.contains('/');
    final tag = !remote && name.startsWith('v') && name.contains('.');
    final bg = tag
        ? const Color(0xFF6C757D)
        : remote
            ? const Color(0xFF2E86C1)
            : const Color(0xFF1F8A4C);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        name,
        style: const TextStyle(fontSize: 10, color: Color(0xFFFFFFFF)),
      ),
    );
  }
}

class _GraphCell extends StatelessWidget {
  const _GraphCell({required this.revision, required this.layout});

  final GitRevision revision;
  final GraphRowLayout? layout;

  @override
  Widget build(BuildContext context) {
    if (revision.kind == RevisionKind.workTree) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(left: 4),
          child: Icon(Icons.edit, size: 13, color: Color(0xFF2E8B57)),
        ),
      );
    }
    if (revision.kind == RevisionKind.stagingArea) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(left: 4),
          child: Icon(Icons.inbox, size: 13, color: Color(0xFF2E86C1)),
        ),
      );
    }
    return CustomPaint(
      painter: _GraphPainter(layout),
      size: Size.infinite,
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter(this.layout);

  final GraphRowLayout? layout;

  @override
  void paint(Canvas canvas, Size size) {
    final row = layout;
    if (row == null) return;
    const laneW = 14.0;
    double xOf(int col) => 8.0 + col * laneW;

    for (var i = 0; i < row.throughColumns.length; i++) {
      final col = row.throughColumns[i];
      final color = Color(
        RevisionGraphLayout.laneColors[
            row.throughColors[i] % RevisionGraphLayout.laneColors.length],
      );
      final paint = Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      final x = xOf(col);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (final link in row.mergeLinks) {
      final color = Color(
        RevisionGraphLayout
            .laneColors[row.nodeColor % RevisionGraphLayout.laneColors.length],
      );
      final paint = Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      final path = Path()
        ..moveTo(xOf(link.fromColumn), size.height / 2)
        ..quadraticBezierTo(
          xOf(link.toColumn),
          size.height / 2,
          xOf(link.toColumn),
          size.height,
        );
      canvas.drawPath(path, paint);
    }

    final nodeColor = Color(
      RevisionGraphLayout
          .laneColors[row.nodeColor % RevisionGraphLayout.laneColors.length],
    );
    final cx = xOf(row.nodeColumn);
    final cy = size.height / 2;
    canvas.drawCircle(Offset(cx, cy), 4.2, Paint()..color = nodeColor);
    canvas.drawCircle(
      Offset(cx, cy),
      4.2,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _GraphPainter oldDelegate) =>
      oldDelegate.layout != layout;
}
