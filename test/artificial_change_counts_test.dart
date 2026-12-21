import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/artificial_change_counts.dart';
import 'package:git_extensions_flutter/domain/git_item_status.dart';

void main() {
  test('worktree counts split changed, added, and deleted files', () {
    const status = [
      GitItemStatus(
        path: 'mod.txt',
        state: GitItemState.modified,
        unstaged: true,
      ),
      GitItemStatus(
        path: 'new.txt',
        state: GitItemState.untracked,
        unstaged: true,
      ),
      GitItemStatus(
        path: 'gone.txt',
        state: GitItemState.deleted,
        unstaged: true,
      ),
      GitItemStatus(
        path: 'staged.txt',
        state: GitItemState.added,
        staged: true,
      ),
    ];

    final workTree = ArtificialChangeCounts.fromStatus(status, index: false);
    expect(workTree.changed, 1);
    expect(workTree.added, 1);
    expect(workTree.deleted, 1);

    final index = ArtificialChangeCounts.fromStatus(status, index: true);
    expect(index.changed, 0);
    expect(index.added, 1);
    expect(index.deleted, 0);
  });
}
