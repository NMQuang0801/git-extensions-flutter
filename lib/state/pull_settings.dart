import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// BOUNDARY: default Pull toolbar action only.
enum PullDefaultAction { dialog, merge, rebase }

class PullSettingsNotifier extends AsyncNotifier<PullDefaultAction> {
  static const _key = 'pull_default_action';

  @override
  Future<PullDefaultAction> build() async {
    final prefs = await SharedPreferences.getInstance();
    return switch (prefs.getString(_key)) {
      'merge' => PullDefaultAction.merge,
      'rebase' => PullDefaultAction.rebase,
      _ => PullDefaultAction.dialog,
    };
  }

  Future<void> setAction(PullDefaultAction action) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, action.name);
    state = AsyncData(action);
  }
}

final pullSettingsProvider =
    AsyncNotifierProvider<PullSettingsNotifier, PullDefaultAction>(
  PullSettingsNotifier.new,
);
