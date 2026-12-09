import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../sound/sheet_sound_observer.dart';
import 'page_transitions.dart';

import '../../features/auth/auth_providers.dart';
import '../../features/auth/check_email_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/profile_setup_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/dive_logs/dive_log_create_screen.dart';
import '../../features/dive_logs/training_verification_flow.dart';
import '../../features/dive_logs/dive_log_detail_screen.dart';
import '../../features/dive_logs/dive_log_import_screen.dart';
import '../../features/dive_logs/dive_log_list_screen.dart';
import '../../features/dive_logs/verify_dive_screen.dart';
import '../../features/dive_sites/dive_site_detail_screen.dart';
import '../../features/dive_sites/explore_directory_screen.dart';
import '../../features/dive_sites/map_screen.dart';
import '../../features/dive_sites/saved_sites_screen.dart';
import '../../features/dive_sites/suggest_site_screen.dart';
import '../../features/life_list/life_list_screen.dart';
import '../../features/operators/operator_detail_screen.dart';
import '../../features/operators/operator_claim_screen.dart';
import '../../features/operators/operator_list_screen.dart';
import '../../features/operators/waiver_sign_screen.dart';
import '../../features/profile/badge_detail_screen.dart';
import '../../features/profile/badges_screen.dart';
import '../../features/profile/dive_signals_screen.dart';
import '../../features/profile/my_photos_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/gear/gear_list_screen.dart';
import '../../features/profile/public_profile_screen.dart';
import '../../features/medical/medical_form_screen.dart';
import '../../features/trips/trip_detail_screen.dart';
import '../../features/trips/trip_list_screen.dart';
import '../../features/profile/settings_screen.dart';
import '../../features/sightings/add_sighting_screen.dart';
import '../../features/sightings/sightings_feed_screen.dart';
import '../../features/species/marine_life_screen.dart';
import '../../features/species/species_detail_screen.dart';
import '../../features/species/species_identify_screen.dart';
import '../../features/search/global_search_screen.dart';
import '../../features/dive_logs/quick_log_screen.dart';
import '../../features/profile/cert_card_scan_screen.dart';
import '../../features/profile/certifications_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/social/notifications_screen.dart';
import '../../features/social/social_feed_screen.dart';
import '../../features/social/messages_screen.dart';
import '../../features/social/chat_screen.dart';
import '../../features/dive_logs/ble_sync_screen.dart';
import '../../features/operators/marketplace_screen.dart';
import '../../features/species/species_quiz_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/onboarding/onboarding_providers.dart';
import '../../features/bookings/slot_browser_screen.dart';
import '../../features/bookings/booking_create_screen.dart';
import '../../features/bookings/booking_list_screen.dart';
import '../../features/bookings/trip_album_screen.dart';
import '../../features/challenges/challenges_screen.dart';
import '../supabase/supabase_client.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();
final _sheetSoundObserver = SheetSoundObserver();

/// Target of a shared link, held in memory while auth settles: the router
/// re-resolves the original route after the auth check and drops the query
/// string, so the target cannot survive in the URL.
String? _pendingLink;

final appRouterProvider = Provider<GoRouter>((ref) {
  // The router is built ONCE. Watching auth/profile here rebuilt the whole
  // GoRouter on every change they make (a settings switch invalidating the
  // profile reset navigation to '/' and then '/map'). _RouterRefresh
  // already re-runs the redirect when those providers change, and the
  // redirect reads their current values instead of captured ones.
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    // Every modal sheet sounds its own "open" moment, wherever it is shown.
    observers: [_sheetSoundObserver],
    initialLocation: '/',
    refreshListenable: _RouterRefresh(ref),
    redirect: (context, state) async {
      // Only force profile setup once the profile fetch has settled. While
      // it is loading (or failed because the device is offline) the app
      // must not bounce a returning diver into onboarding.
      final authState = ref.read(authStateProvider);
      final profileAsync = ref.read(userProfileProvider);
      // Only force profile setup once the profile fetch has settled. While
      // it is loading (or failed because the device is offline) the app
      // must not bounce a returning diver into onboarding. valueOrNull
      // keeps the previous profile during a reload: without it, a refresh
      // reads as "known but incomplete" and loops protected routes through
      // /profile-setup.
      final profileKnown = profileAsync.hasValue;
      final profileComplete =
          profileAsync.valueOrNull?.isProfileComplete ?? false;
      final location = state.matchedLocation;
      final isLoading = authState.isLoading;

      if (isLoading) {
        // Hold the target while auth settles; `location` stays '/' so the
        // splash is what the diver sees either way.
        if (location != '/') _pendingLink = state.uri.toString();
        return location == '/' ? null : '/';
      }

      final authenticated = authState.valueOrNull?.session != null;
      final isAuthRoute = location == '/login' ||
          location == '/welcome' ||
          location == '/register' ||
          location.startsWith('/check-email');
      final publicRoute = isPublicRoute(location);
      final isSplash = location == '/';
      final isOnboarding = location == '/onboarding';
      final isProfileSetup = location == '/profile-setup';

      if (isOnboarding) return null;

      if (!authenticated) {
        if (isAuthRoute || isSplash || publicRoute) {
          if (isSplash) {
            final completed =
                await ref.read(onboardingCompletedProvider.future);
            if (!completed) return '/onboarding';
          }
          return null;
        }
        // Keep where the visitor was trying to go: after sign-in they land
        // back on it instead of the map.
        final next = _pendingLink ?? state.uri.toString();
        _pendingLink = null;
        return '/login?next=${Uri.encodeComponent(next)}';
      }

      if (profileKnown && !profileComplete && !isProfileSetup) {
        return '/profile-setup';
      }

      if (profileComplete && (isAuthRoute || isProfileSetup || isSplash)) {
        final next = _pendingLink ?? _nextRoute(state);
        _pendingLink = null;
        return next ?? '/map';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) =>
            SplashScreen(next: _pendingLink ?? _nextRoute(state)),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginScreen(
          next: _nextRoute(state),
        ),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/check-email',
        builder: (context, state) => CheckEmailScreen(
          email: state.uri.queryParameters['email'] ?? '',
        ),
      ),
      GoRoute(
        path: '/profile-setup',
        builder: (context, state) => const ProfileSetupScreen(),
      ),
      GoRoute(
        path: '/map',
        builder: (context, state) => MapScreen(
          locateOnOpen: state.uri.queryParameters['locate'] == '1',
        ),
      ),
      GoRoute(
        path: '/explore',
        builder: (context, state) => ExploreDirectoryScreen(
          latitude: double.tryParse(state.uri.queryParameters['lat'] ?? ''),
          longitude: double.tryParse(state.uri.queryParameters['lng'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const GlobalSearchScreen(),
      ),
      GoRoute(
        path: '/suggest-site',
        builder: (context, state) => SuggestSiteScreen(
          initialLat: double.tryParse(
            state.uri.queryParameters['lat'] ?? '',
          ),
          initialLng: double.tryParse(
            state.uri.queryParameters['lng'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/dive-sites/:id',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: DiveSiteDetailScreen(
            siteId: state.pathParameters['id']!,
          ),
        ),
      ),
      GoRoute(
        path: '/saved-sites',
        builder: (context, state) => const SavedSitesScreen(),
      ),
      GoRoute(
        path: '/species',
        builder: (context, state) => const MarineLifeScreen(),
      ),
      GoRoute(
        path: '/species/quiz',
        builder: (context, state) => const SpeciesQuizScreen(),
      ),
      GoRoute(
        path: '/species/identify',
        builder: (context, state) => SpeciesIdentifyScreen(
          initialQuery: state.uri.queryParameters['q'] ?? '',
          imagePath: state.uri.queryParameters['path'],
        ),
      ),
      GoRoute(
        path: '/species/:id',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: SpeciesDetailScreen(
            speciesId: state.pathParameters['id']!,
          ),
        ),
      ),
      GoRoute(
        path: '/sightings',
        builder: (context, state) => const SightingsFeedScreen(),
      ),
      GoRoute(
        path: '/sightings/add',
        pageBuilder: (context, state) => modalPage<Object?>(
          key: state.pageKey,
          child: AddSightingScreen(
            initialSiteId: state.uri.queryParameters['siteId'],
            initialSpeciesId: state.uri.queryParameters['speciesId'],
            initialPhotoUrl: state.uri.queryParameters['photoUrl'] != null
                ? Uri.decodeComponent(state.uri.queryParameters['photoUrl']!)
                : null,
            initialDiveLogId: state.uri.queryParameters['diveLogId'],
          ),
        ),
      ),
      GoRoute(
        path: '/dive-logs',
        builder: (context, state) => const DiveLogListScreen(),
      ),
      GoRoute(
        path: '/dive-logs/quick',
        pageBuilder: (context, state) => modalPage<Object?>(
          key: state.pageKey,
          child: QuickLogScreen(
            initialSiteId: state.uri.queryParameters['siteId'],
          ),
        ),
      ),
      GoRoute(
        path: '/dive-logs/import',
        builder: (context, state) => const DiveLogImportScreen(),
      ),
      GoRoute(
        path: '/dive-logs/create',
        pageBuilder: (context, state) => modalPage<Object?>(
          key: state.pageKey,
          child: DiveLogCreateScreen(
            initialSiteId: state.uri.queryParameters['siteId'],
          ),
        ),
      ),
      GoRoute(
        path: '/dive-logs/ble',
        builder: (context, state) => const BleSyncScreen(),
      ),
      GoRoute(
        path: '/dive-logs/:id/edit',
        builder: (context, state) => DiveLogEditScreen(
          logId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/dive-logs/:id/submit',
        builder: (context, state) => SubmitForVerificationScreen(
          logId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/dive-logs/:id',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: DiveLogDetailScreen(
            logId: state.pathParameters['id']!,
          ),
        ),
      ),
      GoRoute(
        path: '/verify',
        builder: (context, state) => const VerifyDiveScreen(),
      ),
      GoRoute(
        path: '/life-list',
        builder: (context, state) => const LifeListScreen(),
      ),
      GoRoute(
        path: '/operators',
        builder: (context, state) => const OperatorListScreen(),
      ),
      GoRoute(
        path: '/operators/:id',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: OperatorDetailScreen(
            operatorId: state.pathParameters['id']!,
          ),
        ),
        routes: [
          GoRoute(
            path: 'claim',
            builder: (context, state) => OperatorClaimScreen(
              operatorId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/waiver/:slug',
        builder: (context, state) => WaiverSignScreen(
          operatorSlug: state.pathParameters['slug']!,
        ),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/badges',
        builder: (context, state) => const BadgesScreen(),
      ),
      GoRoute(
        path: '/signals',
        builder: (context, state) => const DiveSignalsScreen(),
      ),
      GoRoute(
        path: '/badges/:id',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: BadgeDetailScreen(
            badgeId: state.pathParameters['id']!,
          ),
        ),
      ),
      GoRoute(
        path: '/feed',
        builder: (context, state) => const SocialFeedScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/feed/post/:id',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: FeedPostScreen(
            postId: state.pathParameters['id']!,
          ),
        ),
      ),
      GoRoute(
        path: '/messages',
        builder: (context, state) => const MessagesScreen(),
      ),
      GoRoute(
        path: '/messages/op/:operatorId',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: ChatScreen(
            operatorId: state.pathParameters['operatorId']!,
            conversationId: state.uri.queryParameters['conv'],
            title: state.uri.queryParameters['name'] ?? 'Chat',
          ),
        ),
      ),
      GoRoute(
        path: '/messages/:recipientId',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: ChatScreen(
            recipientId: state.pathParameters['recipientId']!,
            conversationId: state.uri.queryParameters['conv'],
            title: state.uri.queryParameters['name'] ?? 'Chat',
          ),
        ),
      ),
      GoRoute(
        path: '/marketplace',
        builder: (context, state) => const MarketplaceScreen(),
      ),
      GoRoute(
        path: '/cert-card',
        builder: (context, state) => const CertCardScanScreen(),
      ),
      GoRoute(
        path: '/certifications',
        builder: (context, state) => const CertificationsScreen(),
      ),
      GoRoute(
        path: '/slots',
        builder: (context, state) =>
            SlotBrowserScreen(siteId: state.uri.queryParameters['siteId']),
      ),
      GoRoute(
        path: '/book/:slotId',
        pageBuilder: (context, state) => modalPage<Object?>(
          key: state.pageKey,
          child: BookingCreateScreen(
            slotId: state.pathParameters['slotId']!,
          ),
        ),
      ),
      GoRoute(
        path: '/bookings',
        builder: (context, state) => const BookingListScreen(),
      ),
      GoRoute(
        path: '/album/:slotId',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: TripAlbumScreen(
            slotId: state.pathParameters['slotId']!,
          ),
        ),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/photos',
        builder: (context, state) => const MyPhotosScreen(),
      ),
      GoRoute(
        path: '/u/:username',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: PublicProfileScreen(
            username: state.pathParameters['username']!,
          ),
        ),
      ),
      GoRoute(
        path: '/gear',
        builder: (context, state) => const GearListScreen(),
      ),
      GoRoute(
        path: '/trips/:id',
        pageBuilder: (context, state) => drillDownPage<Object?>(
          key: state.pageKey,
          child: TripDetailScreen(
            tripId: state.pathParameters['id']!,
          ),
        ),
      ),
      GoRoute(
        path: '/medical',
        builder: (context, state) => MedicalFormScreen(
          tripId: state.uri.queryParameters['tripId'],
          operatorId: state.uri.queryParameters['operatorId'],
        ),
      ),
      GoRoute(
        path: '/trips',
        builder: (context, state) => const TripListScreen(),
      ),
      GoRoute(
        path: '/challenges',
        builder: (context, state) => const ChallengesScreen(),
      ),
    ],
  );
});

class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(this.ref) {
    ref.listen(authStateProvider, (_, __) => notifyListeners());
    ref.listen(userProfileProvider, (_, __) => notifyListeners());
  }

  final Ref ref;
}

/// Screens a signed-out visitor may read: the chart, a dive site, the species
/// catalogue and the sightings feed are public data (App Store 5.1.1). Writes
/// and personal screens still go through sign-in.
bool isPublicRoute(String location) {
  if (location.startsWith('/u/')) return true;
  if (location.startsWith('/feed/post/')) return true;
  if (location == '/map' ||
      location == '/species' ||
      location == '/sightings') {
    return true;
  }
  if (location.startsWith('/dive-sites/')) return true;
  // A departure album opens from a QR the centre shows: a guest reads it
  // without an account, and only the people on the trip can add photos.
  if (location.startsWith('/album/')) return true;
  if (location.startsWith('/dive-logs/')) {
    // A shared dive (`/dive-logs/:id`) opens when its diver keeps a public
    // logbook, and a visitor may log a dive (`/dive-logs/create`) before
    // signing up; the other perform sub-routes still need an account.
    final rest = location.substring('/dive-logs/'.length);
    return rest.isNotEmpty &&
        !rest.contains('/') &&
        !const {'import', 'quick', 'ble'}.contains(rest);
  }
  if (location.startsWith('/species/')) {
    final id = location.substring('/species/'.length);
    return id.isNotEmpty && id != 'identify' && id != 'quiz';
  }
  return false;
}

/// In-app return path carried by a sign-in redirect; only same-app paths.
String? _nextRoute(GoRouterState state) {
  final next = state.uri.queryParameters['next'];
  if (next == null || !next.startsWith('/') || next.startsWith('//')) {
    return null;
  }
  return next;
}
