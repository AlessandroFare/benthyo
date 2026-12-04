import 'package:flutter/widgets.dart';

/// One scroll controller per bottom-bar tab, app-lifetime. The bar is always
/// mounted, so the controllers are never disposed while a page uses them.
class TabScrollRegistry {
  TabScrollRegistry._();

  static final Map<String, ScrollController> _controllers = {};

  static ScrollController controllerFor(String route) =>
      _controllers.putIfAbsent(route, ScrollController.new);

  /// Tapping the open tab scrolls it back to the top. The map has no
  /// scrollable, so its call is a no-op.
  static void reselect(String route) {
    final controller = _controllers[route];
    if (controller == null || !controller.hasClients) return;
    if (controller.offset <= 0) return;
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }
}