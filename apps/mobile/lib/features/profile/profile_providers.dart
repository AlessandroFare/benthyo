// Flutter's Material library exports a `Badge` widget; the project also
// defines a domain `Badge` model in core/models/life_list.dart. We hide
// Material's `Badge` here and import our own model under the `Badge` name.
import 'package:material_ui/material_ui.dart' hide Badge;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/life_list.dart';
import '../../core/supabase/supabase_client.dart';

class ProfileRepository {
  ProfileRepository(this._client);

  final SupabaseClient _client;

  Future<List<UserBadge>> fetchBadges(String userId) async {
    final data = await _client
        .from('user_badges')
        .select('*, badges(*)')
        .eq('user_id', userId)
        .order('earned_at', ascending: false);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(UserBadge.fromJson).toList();
  }

  Future<Badge?> fetchBadgeById(String badgeId) async {
    final data =
        await _client.from('badges').select().eq('id', badgeId).maybeSingle();
    if (data == null) return null;
    return Badge.fromJson(data);
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(supabaseClientProvider));
});

final userBadgesProvider = FutureProvider<List<UserBadge>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  return ref.watch(profileRepositoryProvider).fetchBadges(user.id);
});

final badgeProvider = FutureProvider.family<Badge?, String>((ref, id) {
  return ref.watch(profileRepositoryProvider).fetchBadgeById(id);
});

/// Every badge in the catalogue, for the dedicated badges page.
final badgeCatalogueProvider = FutureProvider<List<Badge>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final rows = await client.from('badges').select().order('tier').order('name');
  return [
    for (final row in rows as List)
      Badge.fromJson(Map<String, dynamic>.from(row as Map)),
  ];
});

enum AppThemeMode { system, light, dark, sunlight }

class SettingsNotifier extends StateNotifier<AppThemeMode> {
  SettingsNotifier() : super(AppThemeMode.system) {
    _load();
  }

  static const _key = 'theme_mode';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_key);
    if (value != null) {
      state = AppThemeMode.values.firstWhere(
        (e) => e.name == value,
        orElse: () => AppThemeMode.system,
      );
    }
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppThemeMode>((ref) {
  return SettingsNotifier();
});

final appThemeModeProvider = Provider<ThemeMode>((ref) {
  final setting = ref.watch(settingsProvider);
  return switch (setting) {
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
    // Sunlight is a light-family theme; we force the light slot and supply
    // the sunlight ThemeData into MaterialApp.theme (see main.dart).
    AppThemeMode.sunlight => ThemeMode.light,
    AppThemeMode.system => ThemeMode.system,
  };
});

/// True when the user has explicitly chosen the sunlight high-contrast
/// theme. main.dart uses this to swap the light-slot ThemeData.
final isSunlightThemeProvider = Provider<bool>((ref) {
  return ref.watch(settingsProvider) == AppThemeMode.sunlight;
});
