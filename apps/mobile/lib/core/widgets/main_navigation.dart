import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../icons/benthyo_icons.dart';
import '../navigation/tab_scroll_registry.dart';
import '../supabase/supabase_client.dart';
import '../theme/app_theme.dart';
import 'press_scale.dart';

class MainNavigationBar extends ConsumerWidget {
  const MainNavigationBar({super.key, required this.currentRoute});

  /// The tab screen this bar sits on, e.g. `/map`. Selecting by route (not
  /// index) keeps the highlight right when the signed-out bar is shorter.
  final String currentRoute;

  static const _signedInTabs = <_NavTab>[
    _NavTab(
      glyph: BenthyoGlyph.compass,
      label: 'Explore',
      tooltip: 'Explore dive sites on the map',
      route: '/map',
    ),
    _NavTab(
      glyph: BenthyoGlyph.logbook,
      label: 'My Dives',
      tooltip: 'Your dive logbook',
      route: '/dive-logs',
    ),
    _NavTab(
      glyph: BenthyoGlyph.entryBoat,
      label: 'Trips',
      tooltip: 'Your trips and bookings',
      route: '/trips',
    ),
    _NavTab(
      glyph: BenthyoGlyph.shell,
      label: 'Sea life',
      tooltip: 'Species catalogue and sightings',
      route: '/species',
    ),
    _NavTab(
      glyph: BenthyoGlyph.profile,
      label: 'Profile',
      tooltip: 'Your profile and settings',
      route: '/profile',
    ),
  ];

  /// Signed out, the chart, the field guide and the sightings feed are public
  /// reads; logging needs an account, so the last tab opens sign-in and
  /// returns to the screen the visitor was reading.
  static const _guestTabs = <_NavTab>[
    _NavTab(
      glyph: BenthyoGlyph.compass,
      label: 'Explore',
      tooltip: 'Explore dive sites on the map',
      route: '/map',
    ),
    _NavTab(
      glyph: BenthyoGlyph.shell,
      label: 'Sea life',
      tooltip: 'Species catalogue and sightings',
      route: '/species',
    ),
    _NavTab(
      glyph: BenthyoGlyph.profile,
      label: 'Sign in',
      tooltip: 'Sign in to log dives',
      route: '/welcome',
    ),
  ];

  /// The bar is one glass surface in both themes: frosted white with the
  /// app's teal over the pale pages, deep abyss glass over the chart. It
  /// floats, so the selected tab is a glass pill that slides between cells.
  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  void _go(BuildContext context, _NavTab tab) {
    HapticFeedback.selectionClick();
    if (tab.route == currentRoute) {
      TabScrollRegistry.reselect(tab.route);
      return;
    }
    if (tab.route == '/login' || tab.route == '/welcome') {
      // Push, so the chart stays behind and back returns to it.
      context.push('/welcome');
      return;
    }
    context.go(tab.route);
  }

  /// The inner display puts the system column on the right (a wide right
  /// inset). There the tabs belong in a vertical rail beside the column, not
  /// stretched across the bottom of a 951pt screen.
  static bool useRail(BuildContext context) {
    final media = MediaQuery.of(context);
    return media.size.width >= 700 && media.padding.right >= 60;
  }

  /// Width reserved for the rail *and* the system column it sits beside.
  static double railWidth(BuildContext context) =>
      88 + MediaQuery.paddingOf(context).right;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(currentUserProvider) != null;
    final tabs = signedIn ? _signedInTabs : _guestTabs;
    final currentIndex = tabs.indexWhere((tab) => tab.route == currentRoute);
    final labelStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
          fontSize: 10.5,
          letterSpacing: 0,
          fontWeight: FontWeight.w600,
        );

    if (useRail(context)) {
      final inset = MediaQuery.paddingOf(context).right;
      return Padding(
        padding: EdgeInsets.fromLTRB(8, 16, inset, 16),
        child: Center(
          child: SizedBox(
            width: 74,
            child: _NavSurface(
              radius: AppRadius.hero,
              height: 56.0 * tabs.length,
              child: _NavTrack(
                tabs: tabs,
                currentIndex: currentIndex,
                axis: Axis.vertical,
                labelStyle: labelStyle,
                onTap: (tab) => _go(context, tab),
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        child: _NavSurface(
          radius: AppRadius.xl,
          height: 70,
          child: _NavTrack(
            tabs: tabs,
            currentIndex: currentIndex,
            axis: Axis.horizontal,
            labelStyle: labelStyle,
            onTap: (tab) => _go(context, tab),
          ),
        ),
      ),
    );
  }
}

/// The floating glass platter. `GlassTheme` is pinned to dark app-wide, so the
/// tint is explicit per theme and the floating shadow is painted by us (the
/// package only draws its drop shadow on a light glass theme).
class _NavSurface extends StatelessWidget {
  const _NavSurface({
    required this.radius,
    required this.child,
    this.height,
  });

  final double radius;
  final Widget child;
  final double? height;

  // Light: frosted white with the app's teal. bodyMode.clear keeps the white
  // exact over the dark chart; adaptive would hold the backdrop's luminance
  // and the "light" bar would come out dark.
  static const _frostGlass = LiquidGlassSettings(
    glassColor: Color(0xE8FBFDFD),
    bodyMode: GlassBodyMode.clear,
    thickness: 24,
    blur: 6,
    refractiveIndex: 1.18,
    chromaticAberration: 0.002,
    saturation: 1.15,
    lightAngle: 1.5707963267948966,
    lightIntensity: 0.2,
    ambientStrength: 0.1,
    fresnelStrength: 0.35,
    rimShade: 0.5,
    rimShadeEnds: 0.3,
    rimLight: 0.8,
    shadowElevation: 0,
  );

  // Dark: deep abyss glass, the app's abyss tint instead of neutral black.
  static const _abyssGlass = LiquidGlassSettings(
    glassColor: Color(0xC70A2D3A),
    thickness: 28,
    blur: 5,
    frost: 8,
    frostOpacity: 0.65,
    frostClamp: -0.45,
    frostWeight: 0.5,
    blurWeight: 2.5,
    refractiveIndex: 1.24,
    lensModel: GlassLensModel.paraxial,
    chromaticAberration: 0,
    edgeAbsorption: 0.035,
    lightAngle: -1.5707963267948966,
    lightIntensity: 0,
    ambientStrength: 0.05,
    fresnelStrength: 0,
    rimShade: 1.0,
    rimShadeEnds: 0.0,
    rimLight: 1.15,
    bodyShade: 0.28,
    sizeAdaptive: true,
    shadowElevation: 0,
  );

  @override
  Widget build(BuildContext context) {
    final dark = MainNavigationBar._isDark(context);
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  boxShadow: dark
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 36,
                            offset: const Offset(0, 16),
                          ),
                        ]
                      : [
                          BoxShadow(
                            color: AppColors.ink.withValues(alpha: 0.18),
                            blurRadius: 36,
                            offset: const Offset(0, 16),
                          ),
                          BoxShadow(
                            color: AppColors.ink.withValues(alpha: 0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                ),
                child: GlassContainer(
                  useOwnLayer: true,
                  quality: GlassQuality.standard,
                  clipBehavior: Clip.antiAlias,
                  shape: LiquidRoundedSuperellipse(borderRadius: radius),
                  settings: dark ? _abyssGlass : _frostGlass,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: child,
            ),
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: _RimHighlight(radius: radius, dark: dark),
            ),
          ),
        ],
      ),
    );
  }
}

/// A hairline of light along the glass edge: on the Standard quality path the
/// package does not draw its own rim light.
class _RimHighlight extends StatelessWidget {
  const _RimHighlight({required this.radius, required this.dark});

  final double radius;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _RimPainter(
          radius: radius,
          colors: dark
              ? [
                  Colors.white.withValues(alpha: 0.18),
                  Colors.white.withValues(alpha: 0.02),
                ]
              : [
                  Colors.white.withValues(alpha: 0.90),
                  Colors.white.withValues(alpha: 0.25),
                ],
        ),
      ),
    );
  }
}

class _RimPainter extends CustomPainter {
  const _RimPainter({required this.radius, required this.colors});

  final double radius;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.4);
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(math.max(0, radius - 0.4)),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_RimPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.colors != colors;
}

/// The row/column of tabs plus the one sliding indicator they share. The pill
/// lives here, not in each item, so it travels from the old tab to the new.
class _NavTrack extends StatefulWidget {
  const _NavTrack({
    required this.tabs,
    required this.currentIndex,
    required this.axis,
    required this.labelStyle,
    required this.onTap,
  });

  final List<_NavTab> tabs;
  final int currentIndex;
  final Axis axis;
  final TextStyle? labelStyle;
  final ValueChanged<_NavTab> onTap;

  @override
  State<_NavTrack> createState() => _NavTrackState();
}

class _NavTrackState extends State<_NavTrack>
    with SingleTickerProviderStateMixin {
  // Slower than AppDurations.slow so a multi-cell jump reads as liquid, faster
  // than the native trailing settle so the bar never lags a tap.
  static const _travel = Duration(milliseconds: 480);

  /// The tab the previous bar instance ended on. Each tab screen builds its
  /// own bar, so without this the pill would snap on every route change
  /// instead of flowing across pages; the new instance starts its flight
  /// from here.
  static int? _lastIndex;
  static int _lastCount = -1;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _travel,
  )..value = 1;

  int _from = 0;
  int _to = 0;
  bool _reduce = false;

  bool get _horizontal => widget.axis == Axis.horizontal;

  @override
  void initState() {
    super.initState();
    final index = widget.currentIndex;
    final previous = _lastIndex;
    if (previous != null &&
        _lastCount == widget.tabs.length &&
        previous != index &&
        previous >= 0 &&
        previous < widget.tabs.length &&
        index >= 0 &&
        index < widget.tabs.length) {
      _from = previous;
      _to = index;
      _controller.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_reduce) _controller.forward();
      });
    } else {
      _from = _to = index;
      _controller.value = 1;
    }
    if (index >= 0) {
      _lastIndex = index;
      _lastCount = widget.tabs.length;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void didUpdateWidget(_NavTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tabs.length != oldWidget.tabs.length) {
      // Sign-in/out swaps 5 tabs for 3: snap instead of sliding to a gone cell.
      _from = _to = widget.currentIndex;
      _controller.value = 1;
      _lastIndex = widget.currentIndex >= 0 ? widget.currentIndex : _lastIndex;
      _lastCount = widget.tabs.length;
      return;
    }
    if (widget.currentIndex == oldWidget.currentIndex) return;
    _from = _to;
    _to = widget.currentIndex;
    if (widget.currentIndex >= 0) {
      _lastIndex = widget.currentIndex;
      _lastCount = widget.tabs.length;
    }
    if (_reduce || _from < 0 || _to < 0) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.tabs.length;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final extent =
            _horizontal ? constraints.maxWidth : constraints.maxHeight;
        final cell = n == 0 ? 0.0 : extent / n;

        // Bottom: 70 tall -> 56 x (cell-10) pill at y 7. Rail: 56 cell ->
        // 48 x 62 pill at x 6.
        Rect rectFor(int i) {
          final index = i.clamp(0, n - 1);
          return _horizontal
              ? Rect.fromLTWH(
                  index * cell + 5,
                  7,
                  cell - 10,
                  constraints.maxHeight - 14,
                )
              : Rect.fromLTWH(
                  6,
                  index * cell + 4,
                  constraints.maxWidth - 12,
                  cell - 8,
                );
        }

        final index = widget.currentIndex;
        final hasSelection = index >= 0 && index < n;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (hasSelection)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => Stack(
                        children: [
                          Positioned.fromRect(
                            rect: _animRect(
                              from: rectFor(_from),
                              to: rectFor(_to),
                              t: _reduce ? 1 : _controller.value,
                            ),
                            child: _IndicatorPill(
                              dark: dark,
                              radius: _horizontal ? 20 : 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (_horizontal)
              Row(
                children: [
                  for (var i = 0; i < n; i++)
                    Expanded(
                      child: _NavItem(
                        tab: widget.tabs[i],
                        selected: i == index,
                        labelStyle: widget.labelStyle,
                        onTap: () => widget.onTap(widget.tabs[i]),
                      ),
                    ),
                ],
              )
            else
              Column(
                children: [
                  for (var i = 0; i < n; i++)
                    SizedBox(
                      height: 56,
                      child: _NavItem(
                        tab: widget.tabs[i],
                        selected: i == index,
                        labelStyle: widget.labelStyle,
                        onTap: () => widget.onTap(widget.tabs[i]),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  /// Animated as two independent edges: the edge facing the destination leads
  /// with emphasized easing, the trailing edge follows with the spring curve,
  /// lagging then overshooting. The gap between them is the stretch, and the
  /// pill thins at mid-flight: the jelly.
  Rect _animRect({
    required Rect from,
    required Rect to,
    required double t,
  }) {
    if (t >= 1) return to;

    final forward = _horizontal
        ? to.center.dx >= from.center.dx
        : to.center.dy >= from.center.dy;
    final lead = AppCurves.emphasized.transform(t);
    final trail = AppCurves.spring.transform(t);

    double start(Rect r) => _horizontal ? r.left : r.top;
    double end(Rect r) => _horizontal ? r.right : r.bottom;
    double lerp(double a, double b, double x) => a + (b - a) * x;

    final s = lerp(start(from), start(to), forward ? trail : lead);
    final e = lerp(end(from), end(to), forward ? lead : trail);
    final thin = 2 * math.sin(math.pi * t);

    return _horizontal
        ? Rect.fromLTRB(s, to.top + thin, math.max(e, s + 20), to.bottom - thin)
        : Rect.fromLTRB(
            to.left + thin, s, to.right - thin, math.max(e, s + 20));
  }
}

/// The sliding selection pill: a plain gradient overlay on the glass, never a
/// nested glass control (the package degrades nested glass by design).
class _IndicatorPill extends StatelessWidget {
  const _IndicatorPill({required this.dark, required this.radius});

  final bool dark;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? [
                  AppColors.data.withValues(alpha: 0.16),
                  Colors.white.withValues(alpha: 0.04),
                ]
              : [
                  Colors.white.withValues(alpha: 0.55),
                  AppColors.deep.withValues(alpha: 0.13),
                ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? 0.14 : 0.85),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: dark
                ? Colors.black.withValues(alpha: 0.25)
                : AppColors.ink.withValues(alpha: 0.07),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.selected,
    required this.labelStyle,
    required this.onTap,
  });

  final _NavTab tab;
  final bool selected;
  final TextStyle? labelStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // In dark, deep2 is unreadable on the abyss glass; data is the teal that
    // survives there. In light, the mockup's ink teal.
    final color =
        selected ? (dark ? AppColors.data : AppColors.deep2) : ink3On(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final motion = reduce ? Duration.zero : const Duration(milliseconds: 220);

    return Semantics(
      button: true,
      selected: selected,
      label: tab.tooltip,
      child: Tooltip(
        message: tab.tooltip,
        child: InkResponse(
          onTap: onTap,
          containedInkWell: true,
          highlightShape: BoxShape.rectangle,
          child: PressScale(
            scale: 0.96,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: selected ? 2.15 : 1.85),
                    duration: motion,
                    curve: AppCurves.spring,
                    builder: (context, weight, _) => AnimatedScale(
                      scale: selected ? 1.06 : 1,
                      duration: motion,
                      curve: AppCurves.spring,
                      child: BenthyoIcon(
                        glyph: tab.glyph,
                        size: 21,
                        color: color,
                        strokeWidth: weight,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedDefaultTextStyle(
                        duration: motion,
                        curve: AppCurves.standard,
                        style: (labelStyle ?? const TextStyle()).copyWith(
                          color: color,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                        child: Text(tab.label, maxLines: 1),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTab {
  const _NavTab({
    required this.glyph,
    required this.label,
    required this.tooltip,
    required this.route,
  });

  final BenthyoGlyph glyph;
  final String label;
  final String tooltip;
  final String route;
}
