import 'package:file_picker/file_picker.dart';
import 'package:fluent_ui/fluent_ui.dart';

/// BOUNDARY: folder picking + visible errors.
/// macOS file_picker swallows entitlement failures and returns null —
/// always call [ensureReady] at startup and show errors here.
class FolderPicker {
  static Future<void> ensureReady() async {
    try {
      await FilePicker.skipEntitlementsChecks();
    } catch (_) {
      // Older plugin / non-macOS: ignore.
    }
  }

  /// Returns selected directory, or null if cancelled.
  /// Throws / shows dialog on real failures.
  static Future<String?> pick(
    BuildContext context, {
    String title = 'Select folder',
  }) async {
    try {
      final path = await FilePicker.getDirectoryPath(dialogTitle: title);
      return path;
    } catch (e) {
      if (context.mounted) {
        await _errorDialog(
          context,
          'Could not open folder picker',
          '$e\n\nYou can type the repository path instead.',
        );
        if (context.mounted) {
          return _fallbackPathDialog(context, title: title);
        }
      }
      return null;
    }
  }

  static Future<String?> _fallbackPathDialog(
    BuildContext context, {
    required String title,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => ContentDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Folder picker did not return a path. Enter the repository folder:',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            TextBox(
              controller: controller,
              placeholder: '/Users/you/Projects/my-repo',
            ),
          ],
        ),
        actions: [
          Button(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Open'),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty) return null;
    return result;
  }

  static Future<void> _errorDialog(
    BuildContext context,
    String title,
    String message,
  ) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => ContentDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
