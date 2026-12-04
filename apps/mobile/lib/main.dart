import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'core/assets/asset_prewarm.dart';
import 'core/changelog/changelog_gate.dart';
import 'core/errors/friendly_error_view.dart';
import 'core/map/dive_map_tile_cache.dart';
import 'core/router/app_router.dart';
import 'core/router/page_transitions.dart';
import 'core/router/route_title.dart';
import 'core/sound/app_sound.dart';
import 'core/sound/tap_sound_region.dart';
import 'core/supabase/supabase_client.dart';
import 'core/theme/always_scrollbar_behavior.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/font_preload.dart';
import 'features/dive_logs/guest_draft_providers.dart';
import 'features/profile/profile_providers.dart';

const _sentryDsn = String.fromEnvironment('SENTRY_DSN', defaultValue: '');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (details) => FriendlyErrorView(details: details);

  if (_sentryDsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) {
        options.dsn = _sentryDsn;
        options.tracesSampleRate = 0.1;
      },
      appRunner: _boot,
    );
    return;
  }

  await _boot();
}

/// Everything runApp needs, then the first frame. The glass shader pre-warm is
/// deliberately *after* that frame: awaiting it here blocked the first paint
/// for ~0.7–0.9 s on every cold start (shader compile on the main isolate).
Future<void> _boot() async {
  await Future.wait([
    initializeDateFormatting(),
    initializeSupabase(),
    DiveMapTileCache.initialize(),
    AppSound.instance.init(),
    preloadBenthyoFonts(),
  ]);
  runApp(_app());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // First glass surface may compile a shader once; it draws a frame later
    // instead of holding the whole app on a blank screen.
    unawaited(
      LiquidGlassWidgets.initialize(enablePerformanceMonitor: false).catchError(
        (Object error) => debugPrint('[LiquidGlass] pre-warm failed: $error'),
      ),
    );
  });
}

/// Wraps the app in the liquid-glass scopes so `Glass*` widgets resolve a
/// theme, follow the Material light/dark mode, and degrade on reduce-motion /
/// reduce-transparency.
///
/// Glass is pinned to the dark variant: the nav and the map chrome are one
/// dark instrument material on every page, and letting a light page resolve
/// the light glass variant turned the nav a washed-out grey.
Widget _app() => LiquidGlassWidgets.wrap(
      theme: const GlassThemeData(brightness: Brightness.dark),
      respectSystemAccessibility: true,
      child: const ProviderScope(child: BenthyoApp()),
    );

class BenthyoApp extends ConsumerWidget {
  const BenthyoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(autoSyncCoordinatorProvider);
    // Claims dives logged before the visitor had an account.
    ref.watch(guestDraftAdopterProvider);

    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(appThemeModeProvider);
    final isSunlight = ref.watch(isSunlightThemeProvider);

    // When the user selects the sunlight high-contrast theme we feed the
    // sunlight ThemeData into the light slot and pin themeMode to light.
    final lightBase = isSunlight ? AppTheme.sunlight() : AppTheme.light();
    final lightTheme = lightBase.copyWith(
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: kIsWeb
              ? NoPageTransitionsBuilder()
              : FadeUpPageTransitionsBuilder(),
          TargetPlatform.android: kIsWeb
              ? NoPageTransitionsBuilder()
              : FadeUpPageTransitionsBuilder(),
          TargetPlatform.macOS: NoPageTransitionsBuilder(),
          TargetPlatform.windows: NoPageTransitionsBuilder(),
          TargetPlatform.linux: NoPageTransitionsBuilder(),
        },
      ),
    );
    final darkTheme = AppTheme.dark().copyWith(
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: kIsWeb
              ? NoPageTransitionsBuilder()
              : FadeUpPageTransitionsBuilder(),
          TargetPlatform.android: kIsWeb
              ? NoPageTransitionsBuilder()
              : FadeUpPageTransitionsBuilder(),
          TargetPlatform.macOS: NoPageTransitionsBuilder(),
          TargetPlatform.windows: NoPageTransitionsBuilder(),
          TargetPlatform.linux: NoPageTransitionsBuilder(),
        },
      ),
    );

    return MaterialApp.router(
      scrollBehavior: const AlwaysScrollbarBehavior(),
      title: 'Benthyo',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      routerConfig: router,
      themeAnimationDuration: Duration.zero,
      // One place for the tap sound: every button, InkWell and nav item.
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(maxScaleFactor: 1.1),
          ),
          child: RouteTitle(
            child: ChangelogGate(
              child: AssetPrewarm(
                child: TapSoundRegion(child: child ?? const SizedBox.shrink()),
              ),
            ),
          ),
        );
      },
    );
  }
}
