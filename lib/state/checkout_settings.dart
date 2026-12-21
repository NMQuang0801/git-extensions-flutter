import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// BOUNDARY: default local-changes action for the checkout dialog.
enum CheckoutLocalChanges { dontChange, merge, stash, reset }

class CheckoutSettingsNotifier extends AsyncNotifier<CheckoutLocalChanges> {
  static const _key = 'checkout_local_changes';

  @override
  Future<CheckoutLocalChanges> build() async {
    final prefs = await SharedPreferences.getInstance();
    return switch (prefs.getString(_key)) {
      'merge' => CheckoutLocalChanges.merge,
      'stash' => CheckoutLocalChanges.stash,
      _ => CheckoutLocalChanges.dontChange,
    };
  }

  Future<void> setAction(CheckoutLocalChanges action) async {
    if (action == CheckoutLocalChanges.reset) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, action.name);
    state = AsyncData(action);
  }
}

final checkoutSettingsProvider =
    AsyncNotifierProvider<CheckoutSettingsNotifier, CheckoutLocalChanges>(
      CheckoutSettingsNotifier.new,
    );
