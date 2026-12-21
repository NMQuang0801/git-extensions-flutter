import 'package:fluent_ui/fluent_ui.dart';

/// BOUNDARY: positioned context menu chrome only.
/// MenuFlyout must be shown through a Flyout so MenuInfoProvider exists.
Future<void> showGeContextMenu({
  required BuildContext context,
  required Offset globalPosition,
  required List<MenuFlyoutItemBase> Function(BuildContext menuContext)
      itemsBuilder,
}) async {
  final overlay = Overlay.of(context, rootOverlay: true);
  final controller = FlyoutController();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) {
      return Positioned(
        left: globalPosition.dx,
        top: globalPosition.dy,
        child: FlyoutTarget(
          controller: controller,
          child: const SizedBox(width: 1, height: 1),
        ),
      );
    },
  );

  overlay.insert(entry);
  await WidgetsBinding.instance.endOfFrame;
  try {
    await controller.showFlyout<void>(
      barrierDismissible: true,
      placementMode: FlyoutPlacementMode.bottomLeft,
      builder: (menuContext) => MenuFlyout(items: itemsBuilder(menuContext)),
    );
  } finally {
    entry.remove();
    controller.dispose();
  }
}

MenuFlyoutItem geMenuItem({
  required BuildContext menuContext,
  required String label,
  required VoidCallback? onPressed,
  Widget? leading,
  String? shortcut,
}) {
  return MenuFlyoutItem(
    leading: leading,
    text: Text(label),
    trailing: shortcut == null
        ? null
        : Text(
            shortcut,
            style: const TextStyle(fontSize: 11, color: Color(0xFF666666)),
          ),
    onPressed: onPressed,
  );
}
