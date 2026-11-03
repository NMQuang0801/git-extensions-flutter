import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/app_theme.dart';
import 'ui/browse/browse_page.dart';

/// App entry. Keep thin — wiring only (like GitExtensions Program.Main).
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: GitExtensionsApp()));
}

class GitExtensionsApp extends ConsumerWidget {
  const GitExtensionsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appThemeProvider).value ?? ThemeMode.light;

    return FluentApp(
      title: 'Git Extensions (Flutter)',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: FluentThemeData(
        brightness: Brightness.light,
        accentColor: Colors.blue,
        visualDensity: VisualDensity.compact,
        scaffoldBackgroundColor: const Color(0xFFFFFFFF),
      ),
      darkTheme: FluentThemeData(
        brightness: Brightness.dark,
        accentColor: Colors.blue,
        visualDensity: VisualDensity.compact,
      ),
      home: const BrowsePage(),
    );
  }
}
