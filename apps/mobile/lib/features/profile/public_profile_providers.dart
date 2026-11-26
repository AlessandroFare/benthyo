import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/enums.dart';
import '../../core/supabase/supabase_client.dart';

class PublicDiveSummary {
  const PublicDiveSummary({
    required this.id,
    required this.diveDate,
    required this.maxDepthM,
    required this.durationMin,
  });

  final String id;
  final DateTime diveDate;
  final double maxDepthM;
  final int durationMin;

  factory PublicDiveSummary.fromJson(Map<String, dynamic> json) =>
      PublicDiveSummary(
        id: json['id'] as String,
        diveDate: DateTime.parse(json['dive_date'] as String),
        maxDepthM: (json['max_depth_m'] as num).toDouble(),
        durationMin: (json['duration_min'] as num).toInt(),
      );
}

class LifeListEntry {
  const LifeListEntry({required this.scientificName, this.commonName});

  final String scientificName;
  final String? commonName;

  factory LifeListEntry.fromJson(Map<String, dynamic> json) {
    final species = json['species'] as Map<String, dynamic>?;
    return LifeListEntry(
      scientificName: species?['scientific_name'] as String? ?? 'Unknown',
      commonName: species?['common_name'] as String?,
    );
  }
}

class PublicLogbookData {
  const PublicLogbookData({
    required this.profile,
    required this.isPublic,
    required this.dives,
    required this.lifeList,
    this.verification,
  });

  final PublicProfile profile;
  final bool isPublic;
  final List<PublicDiveSummary> dives;
  final List<LifeListEntry> lifeList;
  final PublicVerification? verification;
}

class PublicProfile {
  const PublicProfile({
    this.id,
    required this.username,
    this.fullName,
    this.avatarUrl,
    required this.totalDives,
    required this.certificationLevel,
  });

  final String? id;
  final String username;
  final String? fullName;
  final String? avatarUrl;
  final int totalDives;
  final CertLevel certificationLevel;

  factory PublicProfile.fromJson(Map<String, dynamic> json) => PublicProfile(
        id: json['id'] as String?,
        username: json['username'] as String,
        fullName: json['full_name'] as String?,
        avatarUrl: json['avatar_url'] as String?,
        totalDives: (json['total_dives'] as num?)?.toInt() ?? 0,
        certificationLevel:
            CertLevelX.fromDb(json['certification_level'] as String? ?? 'OW'),
      );
}

class PublicVerification {
  const PublicVerification({required this.level});

  final int level;

  factory PublicVerification.fromJson(Map<String, dynamic> json) =>
      PublicVerification(level: (json['level'] as num?)?.toInt() ?? 1);
}

/// The public profile, read straight from Supabase. The old API route was the
/// only reader and it is not deployed, so the page was blank in production.
final publicLogbookProvider =
    FutureProvider.family<PublicLogbookData?, String>((ref, username) async {
  final client = ref.watch(supabaseClientProvider);
  final row = await client
      .from('users')
      .select()
      .eq('username', username)
      .maybeSingle();
  if (row == null) return null;

  final profile = PublicProfile.fromJson(row);
  final isPublic = row['public_logbook'] == true;
  if (!isPublic) {
    return PublicLogbookData(
      profile: profile,
      isPublic: false,
      dives: const [],
      lifeList: const [],
    );
  }

  final dives = await client
      .from('dive_logs')
      .select('id, dive_date, max_depth_m, duration_min')
      .eq('user_id', profile.id!)
      .order('dive_date', ascending: false)
      .limit(20);
  final lifeList = await client
      .from('user_life_list')
      .select('*, species:species(id, scientific_name, common_name)')
      .eq('user_id', profile.id!)
      .order('first_seen_at', ascending: false)
      .limit(50);

  Map<String, dynamic>? verification;
  try {
    final rpc = await client.rpc<dynamic>(
      'diver_verification_level',
      params: {'p_user_id': profile.id},
    );
    if (rpc is Map) verification = Map<String, dynamic>.from(rpc);
  } catch (_) {
    // Level is decoration; the page still reads without it.
  }

  return PublicLogbookData(
    profile: profile,
    isPublic: true,
    dives: (dives as List)
        .map((e) => PublicDiveSummary.fromJson(e as Map<String, dynamic>))
        .toList(),
    lifeList: (lifeList as List)
        .map((e) => LifeListEntry.fromJson(e as Map<String, dynamic>))
        .toList(),
    verification: verification != null
        ? PublicVerification.fromJson(verification)
        : null,
  );
});

/// A diver's feed posts, for the Posts tab.
final publicPostsProvider = FutureProvider.family<List<Map<String, dynamic>>,
    String>((ref, username) async {
  final profile = (await ref.watch(publicLogbookProvider(username).future))?.profile;
  if (profile?.id == null) return const [];
  final client = ref.watch(supabaseClientProvider);
  final data = await client
      .from('social_feed_posts')
      .select('*, site:dive_sites(name, slug)')
      .eq('user_id', profile!.id!)
      .order('created_at', ascending: false)
      .limit(30);
  return (data as List).cast<Map<String, dynamic>>();
});

/// Every photo this diver has shared: dive media and feed photos together.
final publicPhotosProvider = FutureProvider.family<List<String>, String>(
  (ref, username) async {
    final profile =
        (await ref.watch(publicLogbookProvider(username).future))?.profile;
    if (profile?.id == null) return const [];
    final client = ref.watch(supabaseClientProvider);

    final divePhotos = await client
        .from('dive_logs')
        .select('media_urls')
        .eq('user_id', profile!.id!)
        .not('media_urls', 'is', null)
        .order('dive_date', ascending: false)
        .limit(60);
    final postPhotos = await client
        .from('social_feed_posts')
        .select('photo_url')
        .eq('user_id', profile.id!)
        .not('photo_url', 'is', null)
        .order('created_at', ascending: false)
        .limit(60);

    final urls = <String>[];
    for (final row in (divePhotos as List).cast<Map<String, dynamic>>()) {
      for (final url in (row['media_urls'] as List<dynamic>? ?? [])) {
        if (url is String && url.isNotEmpty) urls.add(url);
      }
    }
    for (final row in (postPhotos as List).cast<Map<String, dynamic>>()) {
      final url = row['photo_url'] as String?;
      if (url != null && url.isNotEmpty) urls.add(url);
    }
    return urls;
  },
);

class FollowState {
  const FollowState({
    required this.followers,
    required this.following,
    required this.isFollowing,
  });

  final int followers;
  final int following;
  final bool isFollowing;

  static const empty = FollowState(followers: 0, following: 0, isFollowing: false);
}

final followStateProvider =
    FutureProvider.family<FollowState, String>((ref, username) async {
  final profile =
      (await ref.watch(publicLogbookProvider(username).future))?.profile;
  if (profile?.id == null) return FollowState.empty;
  final client = ref.watch(supabaseClientProvider);
  final me = ref.watch(currentUserProvider);

  final followerRows = await client
      .from('user_follows')
      .select('follower_id')
      .eq('following_id', profile!.id!);
  final followingRows = await client
      .from('user_follows')
      .select('following_id')
      .eq('follower_id', profile.id!);

  final followers = (followerRows as List).length;
  final following = (followingRows as List).length;
  final isFollowing = me != null &&
      (followerRows as List)
          .cast<Map<String, dynamic>>()
          .any((r) => r['follower_id'] == me.id);

  return FollowState(
    followers: followers,
    following: following,
    isFollowing: isFollowing,
  );
});

final followRepositoryProvider = Provider<FollowRepository>(
  (ref) => FollowRepository(ref),
);

class FollowRepository {
  FollowRepository(this._ref);

  final Ref _ref;

  SupabaseClient get _client => _ref.read(supabaseClientProvider);

  Future<void> setFollowing(String targetUserId, bool following) async {
    final me = _ref.read(currentUserProvider);
    if (me == null || me.id == targetUserId) return;
    if (following) {
      await _client.from('user_follows').upsert({
        'follower_id': me.id,
        'following_id': targetUserId,
      });
    } else {
      await _client
          .from('user_follows')
          .delete()
          .eq('follower_id', me.id)
          .eq('following_id', targetUserId);
    }
    _ref.invalidate(followStateProvider);
  }
}
