import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// BOUNDARY: persistence for recent repo paths only.
class RecentReposNotifier extends AsyncNotifier<List<String>> {
  static const _key = 'recent_repos';

  @override
  Future<List<String>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key) ?? const [];
  }

  Future<void> add(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final normalized = path.replaceAll('\\', '/');
    final previous = state.value ?? const <String>[];
    final list = <String>[
      normalized,
      ...previous.where((p) => p != normalized),
    ].take(20).toList();
    await prefs.setStringList(_key, list);
    state = AsyncData(list);
  }
}

final recentReposProvider =
    AsyncNotifierProvider<RecentReposNotifier, List<String>>(
  RecentReposNotifier.new,
);
