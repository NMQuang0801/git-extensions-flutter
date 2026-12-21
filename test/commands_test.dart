import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/git/commands.dart';

void main() {
  test('clone includes branch and recursive flags', () {
    expect(
      Commands.clone(
        url: 'https://example.com/repo.git',
        directoryName: 'repo',
        branch: 'main',
        recursive: true,
      ),
      [
        'clone',
        '--recursive',
        '--branch',
        'main',
        'https://example.com/repo.git',
        'repo',
      ],
    );
  });

  test('commit amend flag', () {
    expect(
      Commands.commit(message: 'msg', amend: true),
      ['commit', '--amend', '-m', 'msg'],
    );
  });

  test('stash push with message and untracked', () {
    expect(
      Commands.stashPush(message: 'wip', includeUntracked: true),
      ['stash', 'push', '-u', '-m', 'wip'],
    );
  });

  test('reset modes and tag create', () {
    expect(Commands.resetTo('HEAD~1', mode: 'hard'), ['reset', '--hard', 'HEAD~1']);
    expect(Commands.createTag('v1'), ['tag', 'v1']);
    expect(
      Commands.createTag('v1', message: 'release'),
      ['tag', '-a', 'v1', '-m', 'release'],
    );
  });

  test('status uses porcelain v2 and -z', () {
    expect(
      Commands.statusPorcelain(),
      ['status', '--porcelain=2', '-z', '--untracked-files=all'],
    );
  });

  test('branch show-current for unborn HEAD', () {
    expect(Commands.branchShowCurrent(), ['branch', '--show-current']);
  });

  test('fetch pull push remotes', () {
    expect(Commands.fetch(), ['fetch']);
    expect(Commands.fetch(remote: 'origin'), ['fetch', 'origin']);
    expect(Commands.fetch(all: true), ['fetch', '--all']);
    expect(Commands.fetch(all: true, prune: true), [
      'fetch',
      '--all',
      '--prune',
    ]);
    expect(Commands.pull(remote: 'origin', branch: 'master'), [
      'pull',
      'origin',
      'master',
    ]);
    expect(Commands.pull(rebase: true), ['pull', '--rebase']);
    expect(Commands.pull(rebase: false), ['pull', '--no-rebase']);
    expect(Commands.push(forceWithLease: true), ['push', '--force-with-lease']);
    expect(Commands.remoteAdd('origin', 'https://example.com/r.git'), [
      'remote',
      'add',
      'origin',
      'https://example.com/r.git',
    ]);
  });

  test('commit name-status and per-file patch', () {
    expect(
      Commands.commitNameStatus('abc'),
      ['show', '--name-status', '--format=', '-M', 'abc'],
    );
    expect(
      Commands.commitPatch('abc', path: 'a.txt'),
      ['show', '--format=', '--unified=3', '-M', 'abc', '--', 'a.txt'],
    );
    expect(Commands.diffNameStatus(cached: true), [
      'diff',
      '--name-status',
      '-M',
      '--cached',
    ]);
  });

  test('branch start point, revert, archive, and hard reset', () {
    expect(
      Commands.createBranch('topic', startPoint: 'abc123'),
      ['checkout', '-b', 'topic', 'abc123'],
    );
    expect(Commands.revert('abc123'), ['revert', '--no-edit', 'abc123']);
    expect(
      Commands.archiveZip('abc123', 'out.zip'),
      ['archive', '--format=zip', '-o', 'out.zip', 'abc123'],
    );
    expect(Commands.resetHardHead(), ['reset', '--hard', 'HEAD']);
    expect(Commands.forceBranch('main', 'abc123'), [
      'branch',
      '-f',
      'main',
      'abc123',
    ]);
  });

  test('checkout branch supports remote tracking and local changes', () {
    expect(Commands.checkoutBranch('main'), ['checkout', 'main']);
    expect(
      Commands.checkoutBranch(
        'origin/main',
        resetBranch: 'main',
        track: true,
      ),
      ['checkout', '-B', 'main', '--track', 'origin/main'],
    );
    expect(
      Commands.checkoutBranch(
        'origin/main',
        createBranch: 'origin_main',
        track: true,
        merge: true,
      ),
      ['checkout', '--merge', '-b', 'origin_main', '--track', 'origin/main'],
    );
    expect(
      Commands.checkoutBranch('origin/main', force: true),
      ['checkout', '--force', 'origin/main'],
    );
  });
}
