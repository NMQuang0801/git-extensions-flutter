import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/main.dart';
import 'package:git_extensions_flutter/state/repo_controller.dart';
import 'package:git_extensions_flutter/ui/util/ge_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/temp_git_repo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpApp(WidgetTester tester, ProviderContainer container) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GitExtensionsApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('start page shows Git Extensions actions', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpApp(tester, container);

    expect(find.text('Git Extensions'), findsWidgets);
    expect(find.text('Open repository'), findsOneWidget);
    expect(find.text('Clone repository'), findsOneWidget);
    expect(find.text('Create new repository'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Commands'), findsOneWidget);
    expect(find.text('No recent repositories'), findsOneWidget);
  });

  testWidgets('toolbar Open button is present', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpApp(tester, container);
    expect(find.text('Open'), findsWidgets);
  });

  testWidgets('clone dialog opens from start page', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpApp(tester, container);

    await tester.tap(find.text('Clone repository'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Repository URL'), findsOneWidget);
    expect(find.text('Destination'), findsOneWidget);
    expect(find.text('Clone submodules (--recursive)'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('opening a real repo shows commit in revision grid', (
    tester,
  ) async {
    final repo = await tester.runAsync(
      () => TempGitRepo.create(prefix: 'ge_widget_'),
    );
    addTearDown(() async {
      await tester.runAsync(repo!.dispose);
    });
    await tester.runAsync(() async {
      await repo!.writeFile('a.txt', 'a\n');
      await repo.commitAll('widget-open-commit');
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpApp(tester, container);

    await tester.runAsync(
      () => container
          .read(repoControllerProvider.notifier)
          .openRepository(repo!.path),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final state = container.read(repoControllerProvider);
    expect(state.error, isNull, reason: state.error);
    expect(state.isOpen, isTrue);
    expect(find.textContaining('widget-open-commit'), findsWidgets);
    expect(find.text('Working directory'), findsOneWidget);
    expect(find.text('Branches'), findsOneWidget);
    expect(find.byKey(const Key('artificial-clean')), findsWidgets);
    expect(find.byKey(const Key('branch-select')), findsOneWidget);
    expect(find.byKey(const Key('pull-menu')), findsOneWidget);
    expect(find.byKey(const Key('git-shell')), findsOneWidget);
  });

  testWidgets('working directory shows changed added and deleted counts', (
    tester,
  ) async {
    final repo = await tester.runAsync(
      () => TempGitRepo.create(prefix: 'ge_widget_counts_'),
    );
    addTearDown(() async {
      await tester.runAsync(repo!.dispose);
    });
    await tester.runAsync(() async {
      await repo!.writeFile('keep.txt', 'keep\n');
      await repo.writeFile('gone.txt', 'gone\n');
      await repo.commitAll('counts-base');
      await repo.writeFile('keep.txt', 'changed\n');
      await repo.writeFile('new.txt', 'new\n');
      await File('${repo.path}${Platform.pathSeparator}gone.txt').delete();
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpApp(tester, container);
    await tester.runAsync(
      () => container
          .read(repoControllerProvider.notifier)
          .openRepository(repo!.path),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('artificial-changed')), findsWidgets);
    expect(find.byKey(const Key('artificial-added')), findsWidgets);
    expect(find.byKey(const Key('artificial-deleted')), findsWidgets);
  });

  testWidgets('pull menu and revision context menu open', (tester) async {
    final repo = await tester.runAsync(
      () => TempGitRepo.create(prefix: 'ge_widget_menu_'),
    );
    addTearDown(() async {
      await tester.runAsync(repo!.dispose);
    });
    await tester.runAsync(() async {
      await repo!.writeFile('a.txt', 'a\n');
      await repo.commitAll('menu-commit');
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpApp(tester, container);
    await tester.runAsync(
      () => container
          .read(repoControllerProvider.notifier)
          .openRepository(repo!.path),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(const Key('pull-menu')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Open pull dialog…'), findsOneWidget);
    expect(find.text('Pull - merge'), findsOneWidget);
    expect(find.text('Pull - rebase'), findsOneWidget);
    expect(find.text('Fetch all'), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byKey(const Key('branch-select')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Checkout branch…'), findsWidgets);
    await tester.tapAt(const Offset(8, 8));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(
      find.textContaining('menu-commit'),
      buttons: kSecondaryButton,
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Cherry pick this commit…'), findsOneWidget);
    expect(find.text('Create new branch here…'), findsOneWidget);
  });

  testWidgets('checkout branch dialog matches Windows options', (tester) async {
    final repo = await tester.runAsync(
      () => TempGitRepo.create(prefix: 'ge_widget_checkout_'),
    );
    addTearDown(() async {
      await tester.runAsync(repo!.dispose);
    });
    await tester.runAsync(() async {
      await repo!.writeFile('a.txt', 'a\n');
      await repo.commitAll('checkout-commit');
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpApp(tester, container);
    await tester.runAsync(
      () => container
          .read(repoControllerProvider.notifier)
          .openRepository(repo!.path),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(const Key('branch-select')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Checkout branch…').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Checkout branch'), findsOneWidget);
    expect(find.text('Local branch'), findsOneWidget);
    expect(find.text('Remote branch'), findsOneWidget);
    expect(find.text('Select branch'), findsOneWidget);
    expect(find.text("Don't change"), findsOneWidget);
    expect(find.text('Merge'), findsWidgets);
    expect(find.text('Stash'), findsWidgets);
    expect(find.text('Reset'), findsOneWidget);
    expect(find.text('Set as default'), findsOneWidget);
    expect(find.byKey(const Key('checkout-confirm')), findsOneWidget);

    await tester.tap(find.text('Remote branch'));
    await tester.pump();
    expect(find.text('Checkout the commit (in detached head)'), findsOneWidget);
    expect(find.text('Create local branch with custom name:'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('checkout-cancel')));
    await tester.tap(find.byKey(const Key('checkout-cancel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Local branch'), findsNothing);
  });

  testWidgets('opening empty repo does not show error bar', (tester) async {
    final dir = await tester.runAsync(
      () => TempGitRepo.create(prefix: 'ge_widget_empty_'),
    );
    addTearDown(() async {
      await tester.runAsync(dir!.dispose);
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpApp(tester, container);

    await tester.runAsync(
      () => container
          .read(repoControllerProvider.notifier)
          .openRepository(dir!.path),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final state = container.read(repoControllerProvider);
    expect(state.error, isNull, reason: state.error);
    expect(state.isOpen, isTrue);
    expect(find.text('Error'), findsNothing);
    expect(find.text('Working directory'), findsOneWidget);
  });

  testWidgets('left panel branches node can collapse and expand', (
    tester,
  ) async {
    final repo = await tester.runAsync(
      () => TempGitRepo.create(prefix: 'ge_widget_tree_'),
    );
    addTearDown(() async {
      await tester.runAsync(repo!.dispose);
    });
    await tester.runAsync(() async {
      await repo!.writeFile('a.txt', 'a\n');
      await repo.commitAll('tree-commit');
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpApp(tester, container);
    await tester.runAsync(
      () => container
          .read(repoControllerProvider.notifier)
          .openRepository(repo!.path),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('left-node-branches')), findsOneWidget);
    expect(find.byKey(const Key('left-leaf-master')), findsOneWidget);
    expect(find.byKey(const Key('left-collapse-all')), findsOneWidget);
    expect(find.image(const AssetImage(GeIcons.collapseAll)), findsWidgets);
    expect(find.image(const AssetImage(GeIcons.branchesRoot)), findsWidgets);

    await tester.tap(find.text('Branches'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const Key('left-leaf-master')), findsNothing);

    await tester.tap(find.text('Branches'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const Key('left-leaf-master')), findsOneWidget);

    await tester.tap(find.byKey(const Key('left-collapse-all')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const Key('left-leaf-master')), findsNothing);
    expect(find.text('Branches'), findsOneWidget);
  });

  testWidgets('windows git extensions icons are bundled', (tester) async {
    for (final asset in GeIcons.all) {
      final data = await rootBundle.load(asset);
      expect(data.lengthInBytes, greaterThan(0), reason: asset);
    }
  });
}
