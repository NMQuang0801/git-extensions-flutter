import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/main.dart';
import 'package:git_extensions_flutter/state/repo_controller.dart';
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
    if (!Platform.isMacOS) {
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Commands'), findsOneWidget);
    }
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

  testWidgets('opening a real repo shows commit in revision grid', (tester) async {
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
}
