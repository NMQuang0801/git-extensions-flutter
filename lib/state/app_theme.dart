import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// BOUNDARY: theme mode only. Do not mix with git state.
class AppThemeNotifier extends AsyncNotifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  Future<ThemeMode> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await prefs.setString(_key, raw);
    state = AsyncData(mode);
  }

  Future<void> toggleLightDark() async {
    final current = state.value ?? ThemeMode.light;
    await setMode(
      current == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }
}

final appThemeProvider =
    AsyncNotifierProvider<AppThemeNotifier, ThemeMode>(AppThemeNotifier.new);
