import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/models/dive_site_filters.dart';
import '../../core/models/enums.dart';

const _onboardingKey = 'onboarding_completed';

final onboardingCompletedProvider = FutureProvider<bool>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_onboardingKey) ?? false;
});

class OnboardingNotifier extends StateNotifier<bool> {
  OnboardingNotifier() : super(false);

  Future<void> complete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingKey, true);
    state = true;
  }

  Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_onboardingKey);
    state = false;
  }
}

final onboardingNotifierProvider =
    StateNotifierProvider<OnboardingNotifier, bool>((ref) {
  return OnboardingNotifier();
});

/// The two answers the flow asks for. Both are reused on the next screen: the
/// level sets the chart's difficulty, the intent picks the first win. Nothing
/// is asked that nothing uses.
enum DiverLevel { justStarting, openWater, advanced, technical }

extension DiverLevelX on DiverLevel {
  String get label {
    switch (this) {
      case DiverLevel.justStarting:
        return 'Just starting';
      case DiverLevel.openWater:
        return 'Open Water';
      case DiverLevel.advanced:
        return 'Advanced / AOW';
      case DiverLevel.technical:
        return 'Technical';
    }
  }

  /// The consequences, in the diver's words — and the exact filter the chart
  /// opens on.
  String get blurb {
    switch (this) {
      case DiverLevel.justStarting:
        return 'Sites an instructor can take you to';
      case DiverLevel.openWater:
        return 'Reefs and wrecks inside 18 m';
      case DiverLevel.advanced:
        return 'Deeper walls, wrecks and drift';
      case DiverLevel.technical:
        return 'Everything, the deep end included';
    }
  }

  /// What the chart opens on. Depth is the honest limit: the catalogue's
  /// difficulty field is sparse, so filtering an Open Water diver down to
  /// "beginner" would hide 49,000 sites they can actually dive.
  DiveSiteFilters get chartFilters {
    switch (this) {
      case DiverLevel.justStarting:
        return const DiveSiteFilters(difficulty: SiteDifficulty.beginner);
      case DiverLevel.openWater:
        return const DiveSiteFilters(maxDepth: 18);
      case DiverLevel.advanced:
        return const DiveSiteFilters(maxDepth: 30);
      case DiverLevel.technical:
        return DiveSiteFilters.empty;
    }
  }
}

enum DiverIntent { explore, log, book }

extension DiverIntentX on DiverIntent {
  String get label {
    switch (this) {
      case DiverIntent.explore:
        return 'Find a dive site';
      case DiverIntent.log:
        return 'Log a dive';
      case DiverIntent.book:
        return 'Book a boat';
    }
  }
}

final diverLevelProvider = StateProvider<DiverLevel?>((ref) => null);
final diverIntentProvider = StateProvider<DiverIntent?>((ref) => null);