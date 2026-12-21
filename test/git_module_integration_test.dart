import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/git_item_status.dart';
import 'package:git_extensions_flutter/domain/git_revision.dart';
import 'package:git_extensions_flutter/git/module.dart';
import 'package:path/path.dart' as p;

import 'support/temp_git_repo.dart';

void main() {
  late TempGitRepo repo;

  setUp(() async {
    repo = await TempGitRepo.create();
  });

  tearDown(() async {
    await repo.dispose();
  });

  test('empty repo can load status/refs/stashes without crashing callers', () async {
    final status = await repo.module.loadStatus();
    expect(status, isEmpty);

    final stashes = await repo.module.loadStashes();
    expect(stashes, isEmpty);

    final revisions = await repo.module.loadRevisions();
    expect(revisions, isEmpty);

    expect(await repo.module.currentBranch(), 'master');
    expect(await repo.module.loadRefs(), isEmpty);
    expect(await repo.module.loadConflicts(), isEmpty);
    expect(await repo.module.loadSubmodules(), isEmpty);
    expect(await repo.module.fileHistory('missing.txt'), isEmpty);
  });

  test('empty repo can stage, unstage, and make the first commit', () async {
    await repo.writeFile('first.txt', 'hello\n');
    var status = await repo.module.loadStatus();
    expect(status.single.state, GitItemState.untracked);

    await repo.module.stage(['first.txt']);
    status = await repo.module.loadStatus();
    expect(status.single.staged, isTrue);

    await repo.module.unstage(['first.txt']);
    status = await repo.module.loadStatus();
    expect(status.single.unstaged, isTrue);

    await repo.commitAll('first commit');
    expect(await repo.module.loadStatus(), isEmpty);
    final revisions = await repo.module.loadRevisions();
    expect(revisions, hasLength(1));
    expect(revisions.first.subject, 'first commit');
    expect(await repo.module.currentBranch(), 'master');
  });

  test('commit, status, log, branch, checkout', () async {
    await repo.writeFile('readme.txt', 'hello\n');
    var status = await repo.module.loadStatus();
    expect(status.any((s) => s.path.contains('readme.txt')), isTrue);
    expect(status.first.state, GitItemState.untracked);

    await repo.commitAll('Initial commit');
    status = await repo.module.loadStatus();
    expect(status, isEmpty);

    final revisions = await repo.module.loadRevisions();
    expect(revisions, isNotEmpty);
    expect(revisions.first.subject, 'Initial commit');
    expect(revisions.first.author, 'Test User');

    await repo.module.createBranch('feature');
    expect(await repo.module.currentBranch(), 'feature');

    final refs = await repo.module.loadRefs();
    expect(refs.any((r) => r.shortName == 'feature'), isTrue);
    expect(refs.any((r) => r.shortName == 'master'), isTrue);

    await repo.module.checkout('master');
    expect(await repo.module.currentBranch(), 'master');
  });

  test('stage and unstage', () async {
    await repo.writeFile('a.txt', 'a\n');
    await repo.commitAll('base');

    await repo.writeFile('a.txt', 'b\n');
    await repo.module.stage(['a.txt']);
    var status = await repo.module.loadStatus();
    expect(status.single.staged, isTrue);

    await repo.module.unstage(['a.txt']);
    status = await repo.module.loadStatus();
    expect(status.single.unstaged, isTrue);
  });

  test('stash push apply drop', () async {
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('base');
    await repo.writeFile('f.txt', '2\n');

    await repo.module.stashPush(message: 'wip');
    expect(await repo.module.loadStatus(), isEmpty);
    final stashes = await repo.module.loadStashes();
    expect(stashes, hasLength(1));

    await repo.module.stashApply(0);
    final status = await repo.module.loadStatus();
    expect(status, isNotEmpty);

    await repo.module.stashDrop(0);
    expect(await repo.module.loadStashes(), isEmpty);
  });

  test('tag create, merge fast-forward, delete branch', () async {
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('base');
    await repo.module.createTag('v1.0');

    await repo.module.createBranch('feature');
    await repo.writeFile('f.txt', '2\n');
    await repo.commitAll('feature work');

    await repo.module.checkout('master');
    await repo.module.merge('feature');
    final revisions = await repo.module.loadRevisions();
    expect(revisions.first.subject, 'feature work');

    await repo.module.deleteBranch('feature');
    final refs = await repo.module.loadRefs();
    expect(refs.any((r) => r.shortName == 'feature'), isFalse);
    expect(refs.any((r) => r.shortName == 'v1.0'), isTrue);
  });

  test('merge conflict is detected and can resolve ours', () async {
    await repo.writeFile('conflict.txt', 'base\n');
    await repo.commitAll('base');

    await repo.module.createBranch('feature');
    await repo.writeFile('conflict.txt', 'feature\n');
    await repo.commitAll('feature change');

    await repo.module.checkout('master');
    await repo.writeFile('conflict.txt', 'master\n');
    await repo.commitAll('master change');

    expect(
      () => repo.module.merge('feature'),
      throwsA(anything),
    );
    // merge throws; conflicts should still be listed
    try {
      await repo.module.merge('feature');
    } catch (_) {}

    final conflicts = await repo.module.loadConflicts();
    expect(conflicts.map((c) => c.path), contains('conflict.txt'));

    await repo.module.resolveOurs('conflict.txt');
    expect(await repo.module.loadConflicts(), isEmpty);
    await repo.module.commit(message: 'resolve conflict');
  });

  test('cherry-pick and reset', () async {
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('c1');
    await repo.module.createBranch('feature');
    await repo.writeFile('f.txt', '2\n');
    await repo.commitAll('c2');
    final featureSha = (await repo.module.loadRevisions()).first.id.sha;

    await repo.module.checkout('master');
    await repo.module.cherryPick(featureSha);
    expect((await repo.module.loadRevisions()).first.subject, 'c2');

    await repo.module.resetTo('HEAD~1', mode: 'hard');
    expect((await repo.module.loadRevisions()).first.subject, 'c1');
  });

  test('file history and blame', () async {
    await repo.writeFile('hist.txt', 'one\n');
    await repo.commitAll('add hist');
    await repo.writeFile('hist.txt', 'one\ntwo\n');
    await repo.commitAll('edit hist');

    final history = await repo.module.fileHistory('hist.txt');
    expect(history.length, greaterThanOrEqualTo(2));

    final blame = await repo.module.blame('hist.txt');
    expect(blame, isNotEmpty);
    expect(blame.first.author, 'Test User');
  });

  test('clone local repository', () async {
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('base');

    final parent = await Directory.systemTemp.createTemp('ge_clone_parent_');
    addTearDown(() async {
      try {
        await parent.delete(recursive: true);
      } catch (_) {}
    });
    final dest = p.join(parent.path, 'cloned');

    await GitModule.cloneRepository(
      gitPath: repo.gitPath,
      url: repo.path,
      destination: dest,
    );

    final root = await GitModule.resolveRepoRoot(
      gitPath: repo.gitPath,
      path: dest,
    );
    expect(Directory(root).existsSync(), isTrue);
    expect(File(p.join(dest, 'f.txt')).existsSync(), isTrue);
  });

  test('diff for worktree and commit details helpers', () async {
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('base');
    await repo.writeFile('f.txt', '2\n');

    final workDiff = await repo.module.diffForSelection(
      revision: GitRevision.workTree(),
    );
    expect(workDiff, contains('f.txt'));

    final changed = await repo.module.changedFiles(GitRevision.workTree());
    expect(changed.map((f) => f.path), contains('f.txt'));
    final fileDiff = await repo.module.diffForSelection(
      revision: GitRevision.workTree(),
      path: 'f.txt',
    );
    expect(fileDiff, contains('+2'));

    final rev = (await repo.module.loadRevisions()).first;
    final body = await repo.module.commitBody(rev.id.sha);
    expect(body, contains('base'));
    final tree = await repo.module.fileTree(rev.id.sha);
    expect(tree, contains('f.txt'));
    final commitFiles = await repo.module.changedFiles(rev);
    expect(commitFiles.map((f) => f.path), contains('f.txt'));
    final commitDiff = await repo.module.diffForSelection(
      revision: rev,
      path: 'f.txt',
    );
    expect(commitDiff, contains('f.txt'));
  });

  test('untracked files appear in worktree changed list', () async {
    await repo.writeFile('tracked.txt', '1\n');
    await repo.commitAll('base');
    await repo.writeFile('fresh.txt', 'hello\n');
    final files = await repo.module.changedFiles(GitRevision.workTree());
    expect(files.any((f) => f.path == 'fresh.txt' && f.status == '?'), isTrue);
    final patch = await repo.module.diffForSelection(
      revision: GitRevision.workTree(),
      path: 'fresh.txt',
    );
    expect(patch, contains('+hello'));
  });

  test('rename branch, remotes, fetch pull push', () async {
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('base');

    await repo.module.createBranch('feature');
    await repo.module.renameBranch('feature', 'topic');
    expect(await repo.module.currentBranch(), 'topic');
    await repo.module.checkout('master');

    final bare = await Directory.systemTemp.createTemp('ge_bare_');
    addTearDown(() async {
      try {
        await bare.delete(recursive: true);
      } catch (_) {}
    });
    await repo.module.executable.execute(
      ['init', '--bare', bare.path],
      throwOnError: true,
    );

    await repo.module.remoteAdd('origin', bare.path);
    expect(await repo.module.remotes(), contains('origin'));
    await repo.module.push(remote: 'origin', branch: 'master');

    final cloneParent = await Directory.systemTemp.createTemp('ge_pull_');
    addTearDown(() async {
      try {
        await cloneParent.delete(recursive: true);
      } catch (_) {}
    });
    final clonePath = p.join(cloneParent.path, 'copy');
    await GitModule.cloneRepository(
      gitPath: repo.gitPath,
      url: bare.path,
      destination: clonePath,
    );

    await repo.writeFile('f.txt', '2\n');
    await repo.commitAll('second');
    await repo.module.push(remote: 'origin', branch: 'master');

    final cloned = await TempGitRepo.openExisting(
      gitPath: repo.gitPath,
      path: clonePath,
    );
    addTearDown(cloned.dispose);

    await cloned.module.fetch(remote: 'origin');
    await cloned.module.pull(remote: 'origin', branch: 'master');
    final pulled = await cloned.module.loadRevisions();
    expect(pulled.first.subject, 'second');

    await repo.module.remoteRemove('origin');
    expect(await repo.module.remotes(), isEmpty);
  });

  test('rebase onto updated master', () async {
    await repo.writeFile('base.txt', 'base\n');
    await repo.commitAll('base');

    await repo.module.createBranch('feature');
    await repo.writeFile('feature.txt', 'f\n');
    await repo.commitAll('feature work');

    await repo.module.checkout('master');
    await repo.writeFile('master.txt', 'm\n');
    await repo.commitAll('master work');

    await repo.module.checkout('feature');
    await repo.module.rebase('master');
    expect(await repo.module.currentBranch(), 'feature');
    final subjects =
        (await repo.module.loadRevisions()).map((r) => r.subject).toList();
    expect(subjects, containsAll(['feature work', 'master work', 'base']));
  });

  test('detached HEAD reports HEAD as current branch', () async {
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('base');
    final sha = (await repo.module.loadRevisions()).first.id.sha;
    await repo.module.checkoutRevision(sha);
    expect(await repo.module.currentBranch(), 'HEAD');
  });

  test('initRepository creates a usable repo', () async {
    final dir = await Directory.systemTemp.createTemp('ge_init_');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    await GitModule.initRepository(gitPath: repo.gitPath, path: dir.path);
    final root = await GitModule.resolveRepoRoot(
      gitPath: repo.gitPath,
      path: dir.path,
    );
    expect(root.replaceAll('\\', '/'), contains(dir.path.split(Platform.pathSeparator).last));
  });
}
