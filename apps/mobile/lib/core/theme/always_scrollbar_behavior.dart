import 'package:material_ui/material_ui.dart';

/// Adds a scrollbar to vertical scrollables on every platform through the
/// app theme. Widgets that must stay thumb-free (PageView, NestedScrollView,
/// editable text, dropdowns) override the inherited behaviour themselves.
class AlwaysScrollbarBehavior extends MaterialScrollBehavior {
  const AlwaysScrollbarBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return Scrollbar(
      controller: details.controller,
      child: child,
    );
  }
}