import '../../domain/git_revision.dart';

/// BOUNDARY: lane assignment for the revision graph ONLY.
/// Wrong branch lines → fix HERE + revision_graph_test, not in row widgets.
class GraphLane {
  const GraphLane({required this.sha, required this.color});

  final String sha;
  final int color;
}

class GraphMergeLink {
  const GraphMergeLink({required this.fromColumn, required this.toColumn});

  final int fromColumn;
  final int toColumn;
}

class GraphRowLayout {
  const GraphRowLayout({
    required this.nodeColumn,
    required this.nodeColor,
    required this.throughColumns,
    required this.throughColors,
    required this.mergeLinks,
    required this.isArtificial,
  });

  final int nodeColumn;
  final int nodeColor;
  final List<int> throughColumns;
  final List<int> throughColors;
  final List<GraphMergeLink> mergeLinks;
  final bool isArtificial;

  int get laneCount {
    var max = nodeColumn;
    for (final c in throughColumns) {
      if (c > max) max = c;
    }
    for (final m in mergeLinks) {
      if (m.fromColumn > max) max = m.fromColumn;
      if (m.toColumn > max) max = m.toColumn;
    }
    return max + 1;
  }
}

class RevisionGraphLayout {
  static const laneColors = <int>[
    0xFF2E8B57,
    0xFFD4A017,
    0xFFE67E22,
    0xFF2E86C1,
    0xFF8E44AD,
    0xFFC0392B,
    0xFF16A085,
    0xFF7F8C8D,
  ];

  static List<GraphRowLayout> build(List<GitRevision> revisions) {
    final lanes = <GraphLane?>[];
    var nextColor = 0;
    final rows = <GraphRowLayout>[];

    int firstFree() {
      final i = lanes.indexWhere((l) => l == null);
      if (i >= 0) return i;
      lanes.add(null);
      return lanes.length - 1;
    }

    int colorForNew() {
      final c = nextColor % laneColors.length;
      nextColor++;
      return c;
    }

    for (final rev in revisions) {
      if (rev.isArtificial) {
        final through = <int>[];
        final colors = <int>[];
        for (var i = 0; i < lanes.length; i++) {
          final lane = lanes[i];
          if (lane == null) continue;
          through.add(i);
          colors.add(lane.color);
        }
        rows.add(
          GraphRowLayout(
            nodeColumn: 0,
            nodeColor: 0,
            throughColumns: through,
            throughColors: colors,
            mergeLinks: const [],
            isArtificial: true,
          ),
        );
        continue;
      }

      var col = lanes.indexWhere((l) => l?.sha == rev.id.sha);
      if (col < 0) {
        col = firstFree();
        lanes[col] = GraphLane(sha: rev.id.sha, color: colorForNew());
      }
      final nodeColor = lanes[col]!.color;

      final through = <int>[];
      final colors = <int>[];
      for (var i = 0; i < lanes.length; i++) {
        final lane = lanes[i];
        if (lane == null) continue;
        through.add(i);
        colors.add(lane.color);
      }

      final parents = rev.parentIds.map((p) => p.sha).toList();
      final mergeLinks = <GraphMergeLink>[];

      if (parents.isEmpty) {
        lanes[col] = null;
      } else {
        lanes[col] = GraphLane(sha: parents.first, color: nodeColor);
        for (final parent in parents.skip(1)) {
          var pCol = lanes.indexWhere((l) => l?.sha == parent);
          if (pCol < 0) {
            pCol = firstFree();
            lanes[pCol] = GraphLane(sha: parent, color: colorForNew());
          }
          mergeLinks.add(GraphMergeLink(fromColumn: col, toColumn: pCol));
        }
      }

      // Collapse duplicate parent SHAs, keep leftmost lane.
      final seen = <String>{};
      for (var i = 0; i < lanes.length; i++) {
        final lane = lanes[i];
        if (lane == null) continue;
        if (!seen.add(lane.sha)) {
          lanes[i] = null;
        }
      }
      while (lanes.isNotEmpty && lanes.last == null) {
        lanes.removeLast();
      }

      rows.add(
        GraphRowLayout(
          nodeColumn: col,
          nodeColor: nodeColor,
          throughColumns: through,
          throughColors: colors,
          mergeLinks: mergeLinks,
          isArtificial: false,
        ),
      );
    }
    return rows;
  }
}
