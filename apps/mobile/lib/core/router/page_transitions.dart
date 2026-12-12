import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

/// Fade + slight vertical lift. Used for tab root pages.
/// Feels like the content surfaces from beneath the previous screen.
class FadeUpPageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeUpPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// Web and desktop switch instantly; transitions belong to touch platforms.
class NoPageTransitionsBuilder extends PageTransitionsBuilder {
  const NoPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}

/// Shared-axis horizontal slide. Used for drill-down detail routes
/// (e.g. dive log list → detail, species list → species detail).
/// Secondary animation provides the subtle push-back on the source page.
class SharedAxisHorizontalTransitionsBuilder extends PageTransitionsBuilder {
  const SharedAxisHorizontalTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _sharedAxisHorizontal(
      context: context,
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

Widget _sharedAxisHorizontal({
  required BuildContext context,
  required Animation<double> animation,
  required Animation<double> secondaryAnimation,
  required Widget child,
}) {
  if (MediaQuery.disableAnimationsOf(context)) return child;
  // Incoming page slides in from right + fades
  final enterCurve = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  // Source page slides slightly to the left while fading
  final exitCurve = CurvedAnimation(
    parent: secondaryAnimation,
    curve: Curves.easeOutCubic,
  );

  return SlideTransition(
    position: Tween<Offset>(
      begin: const Offset(1.0, 0),
      end: Offset.zero,
    ).animate(enterCurve),
    child: FadeTransition(
      opacity: Tween<double>(begin: 0.0, end: 1.0).animate(enterCurve),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(-0.12, 0),
        ).animate(exitCurve),
        child: child,
      ),
    ),
  );
}

/// A drill-down route for a catalogue item. Browsing into a site, species or
/// centre slides forward; back slides the other way, so the move has a
/// direction instead of a fade with no origin.
CustomTransitionPage<T> drillDownPage<T>({
  required LocalKey key,
  required Widget child,
  String? name,
}) {
  return CustomTransitionPage<T>(
    key: key,
    name: name,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        _sharedAxisHorizontal(
      context: context,
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    ),
  );
}

/// Scale + fade for modal-like flows (quick log, create, booking): they are
/// compositions, not places in a list, so they arrive from the centre instead
/// of sliding in from the side.
CustomTransitionPage<T> modalPage<T>({
  required LocalKey key,
  required Widget child,
  String? name,
}) {
  return CustomTransitionPage<T>(
    key: key,
    name: name,
    child: child,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return ScaleTransition(
        scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

/// Scale + fade. Used for modal-like screens (bottom-up feel, e.g. quick
/// log, settings overlays) so they feel distinct from lateral navigation.
class ScaleFadeTransitionsBuilder extends PageTransitionsBuilder {
  const ScaleFadeTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutQuart,
      reverseCurve: Curves.easeInQuart,
    );
    return ScaleTransition(
      scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
      child: FadeTransition(opacity: curved, child: child),
    );
  }
}
