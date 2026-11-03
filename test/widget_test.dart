import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/main.dart';

void main() {
  testWidgets('app boots to welcome shell', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: GitExtensionsApp()));
    // ensureGitPath() runs Process — give it time under fake_async.
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('Git Extensions'), findsWidgets);
  });
}
