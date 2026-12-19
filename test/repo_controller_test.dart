import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/git_revision.dart';
import 'package:git_extensions_flutter/state/repo_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/temp_git_repo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('openRepository loads worktree/index rows and commit', () async {
    final repo = await TempGitRepo.create(prefix: 'ge_ctrl_');
    addTearDown(repo.dispose);
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('hello from controller');

    final container = ProviderContainer();
    addTearDown(container.dispose);

    final ctrl = container.read(repoControllerProvider.notifier);
    await ctrl.openRepository(repo.path);

    final state = container.read(repoControllerProvider);
    expect(state.error, isNull, reason: state.error);
    expect(state.isOpen, isTrue);
    expect(state.revisions.length, greaterThanOrEqualTo(3));
    expect(state.revisions[0].kind, RevisionKind.workTree);
    expect(state.revisions[1].kind, RevisionKind.stagingArea);
    expect(
      state.revisions.any((r) => r.subject == 'hello from controller'),
      isTrue,
    );
    expect(state.currentBranch, isNotNull);
  });

  test('open non-repo surfaces error', () async {
    final dir = await Directory.systemTemp.createTemp('ge_not_repo_');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(repoControllerProvider.notifier).openRepository(dir.path);
    final state = container.read(repoControllerProvider);
    expect(state.isOpen, isFalse);
    expect(state.error, isNotNull);
  });

  test('initAndOpen works on empty repository', () async {
    final dir = await Directory.systemTemp.createTemp('ge_init_open_');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(repoControllerProvider.notifier).initAndOpen(dir.path);
    final state = container.read(repoControllerProvider);
    expect(state.error, isNull, reason: state.error);
    expect(state.isOpen, isTrue);
    expect(state.revisions, hasLength(2));
    expect(state.revisions.first.kind, RevisionKind.workTree);
    expect(state.currentBranch, isNot(equals('DETACHED')));
    expect(state.currentBranch, isNotEmpty);
  });

  test('initAndOpen then first commit refreshes history', () async {
    final dir = await Directory.systemTemp.createTemp('ge_first_commit_');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ctrl = container.read(repoControllerProvider.notifier);
    await ctrl.initAndOpen(dir.path);
    var state = container.read(repoControllerProvider);
    expect(state.error, isNull, reason: state.error);

    final module = state.module!;
    await module.executable.execute(
      ['config', 'user.email', 'test@example.com'],
      throwOnError: true,
    );
    await module.executable.execute(
      ['config', 'user.name', 'Test User'],
      throwOnError: true,
    );
    await module.executable.execute(
      ['config', 'commit.gpgsign', 'false'],
      throwOnError: true,
    );

    await File('${dir.path}${Platform.pathSeparator}a.txt').writeAsString('a\n');
    await module.stage(['a.txt']);
    await module.commit(message: 'hello empty');
    await ctrl.refreshAfterMutation();

    state = container.read(repoControllerProvider);
    expect(state.error, isNull, reason: state.error);
    expect(state.status, isEmpty);
    expect(
      state.revisions.any((r) => r.subject == 'hello empty'),
      isTrue,
    );
  });

  test('cloneAndOpen loads cloned history', () async {
    final repo = await TempGitRepo.create(prefix: 'ge_clone_src_');
    addTearDown(repo.dispose);
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('cloned commit');

    final parent = await Directory.systemTemp.createTemp('ge_clone_dst_');
    addTearDown(() async {
      try {
        await parent.delete(recursive: true);
      } catch (_) {}
    });
    final dest = '${parent.path}${Platform.pathSeparator}copy';

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(repoControllerProvider.notifier).cloneAndOpen(
          url: repo.path,
          destination: dest,
        );
    final state = container.read(repoControllerProvider);
    expect(state.error, isNull, reason: state.error);
    expect(state.isOpen, isTrue);
    expect(
      state.revisions.any((r) => r.subject == 'cloned commit'),
      isTrue,
    );
  });

  test('filter keeps artificial rows and matches subject', () async {
    final repo = await TempGitRepo.create(prefix: 'ge_filter_');
    addTearDown(repo.dispose);
    await repo.writeFile('f.txt', '1\n');
    await repo.commitAll('unique-subject-xyz');

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ctrl = container.read(repoControllerProvider.notifier);
    await ctrl.openRepository(repo.path);
    ctrl.setFilter('unique-subject-xyz');
    final filtered = container.read(repoControllerProvider).filteredRevisions;
    expect(filtered.any((r) => r.isArtificial), isTrue);
    expect(filtered.any((r) => r.subject.contains('unique-subject-xyz')), isTrue);
  });
}
