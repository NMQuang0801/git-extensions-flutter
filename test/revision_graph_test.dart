import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/git_revision.dart';
import 'package:git_extensions_flutter/domain/object_id.dart';
import 'package:git_extensions_flutter/ui/revision_grid/revision_graph.dart';

GitRevision commit(String sha, List<String> parents, String subject) {
  return GitRevision(
    id: ObjectId.parse(sha),
    parentIds: parents.map(ObjectId.parse).toList(),
    author: 'A',
    authorEmail: 'a@a.a',
    authorDate: DateTime.utc(2024),
    subject: subject,
  );
}

void main() {
  const m = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  const a = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
  const b = 'cccccccccccccccccccccccccccccccccccccccc';
  const c = 'dddddddddddddddddddddddddddddddddddddddd';

  test('linear history stays on one lane', () {
    final rows = RevisionGraphLayout.build([
      commit(a, [c], 'A'),
      commit(c, [], 'C'),
    ]);
    expect(rows[0].nodeColumn, 0);
    expect(rows[1].nodeColumn, 0);
    expect(rows[0].laneCount, 1);
  });

  test('merge opens a second lane', () {
    final rows = RevisionGraphLayout.build([
      commit(m, [a, b], 'merge'),
      commit(a, [c], 'A'),
      commit(b, [c], 'B'),
      commit(c, [], 'C'),
    ]);
    expect(rows[0].nodeColumn, 0);
    expect(rows[0].mergeLinks, isNotEmpty);
    expect(rows[1].nodeColumn, 0);
    expect(rows[2].nodeColumn, 1);
    expect(rows[3].nodeColumn, 0);
  });
}
