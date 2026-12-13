import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/mascot/benthyo_mascot.dart';
import '../../core/models/citizen_science_impact.dart';
import '../../core/models/dive_log.dart';
import '../../core/models/enums.dart';
import '../../core/models/life_list.dart';
import '../../core/models/user_profile.dart';
import '../../core/settings/units.dart';
import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/edge_fade.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/icon_chip.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/wave_header.dart';
import '../../core/supabase/supabase_client.dart';
import '../auth/auth_providers.dart';
import '../dive_logs/dive_logs_providers.dart';
import '../dive_logs/paper_logbook_providers.dart';
import '../life_list/life_list_providers.dart';
import '../sightings/sightings_providers.dart';
import '../social/widgets/profile_qr_sheet.dart';
import 'profile_providers.dart';

// --- Derived stats provider ---------------------------------------------------

/// Computes quick stats from the user's dive log list: max depth, total
/// bottom time (minutes), and the current consecutive-day dive streak.
final _profileDiveStatsProvider = Provider((ref) {
  final logsAsync = ref.watch(diveLogsProvider);
  // DIVES counts the paper logbook too (profile.totalDives), so HOURS must
  // include it or the two stats describe different lifetimes.
  final priorMinutes =
      ref.watch(paperLogbookProvider).valueOrNull?.priorBottomTimeMinutes ?? 0;
  return logsAsync.whenData((logs) {
    if (logs.isEmpty) {
      return _DiveStats(
        maxDepthM: 0,
        totalMinutes: priorMinutes,
        streakDays: 0,
        recentLogs: const [],
      );
    }

    double maxDepth = 0;
    int totalMin = 0;
    for (final l in logs) {
      if (l.maxDepthM > maxDepth) maxDepth = l.maxDepthM;
      totalMin += l.durationMin;
    }

    // Sort by date ascending to compute streak.
    final sorted = [...logs]..sort((a, b) => a.diveDate.compareTo(b.diveDate));
    final days = sorted
        .map((l) => DateTime(l.diveDate.year, l.diveDate.month, l.diveDate.day))
        .toSet()
        .toList()
      ..sort();

    int streak = 0;
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    // Walk backwards from today/yesterday.
    DateTime cursor = days.last == todayDate
        ? todayDate
        : (days.last == todayDate.subtract(const Duration(days: 1))
                ? todayDate.subtract(const Duration(days: 1))
                : null) ??
            DateTime(0);

    if (cursor.year > 1) {
      for (var i = days.length - 1; i >= 0; i--) {
        if (days[i] == cursor) {
          streak++;
          cursor = cursor.subtract(const Duration(days: 1));
        } else {
          break;
        }
      }
    }

    final recent = (logs.length > 3 ? logs.sublist(0, 3) : logs);

    return _DiveStats(
      maxDepthM: maxDepth,
      totalMinutes: totalMin + priorMinutes,
      streakDays: streak,
      recentLogs: recent,
    );
  });
});

class _DiveStats {
  const _DiveStats({
    required this.maxDepthM,
    required this.totalMinutes,
    required this.streakDays,
    required this.recentLogs,
  });

  final double maxDepthM;
  final int totalMinutes;
  final int streakDays;
  final List<DiveLog> recentLogs;
}

// --- Screen -------------------------------------------------------------------

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final badgesAsync = ref.watch(userBadgesProvider);
    final lifeListAsync = ref.watch(lifeListProvider);
    final statsAsync = ref.watch(_profileDiveStatsProvider);
    final impactAsync = ref.watch(citizenScienceImpactProvider);
    final units = ref.watch(unitsProvider);

    return AppScaffold(
      scrollController: TabScrollRegistry.controllerFor('/profile'),
      showBack: false,
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/profile'),
      body: AsyncValueWidget(
        value: profileAsync,
        loading: const _ProfileSkeleton(),
        onRetry: () => ref.invalidate(userProfileProvider),
        data: (profile) {
          if (profile == null) {
            return EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Profile not found',
              subtitle: 'Unable to load your profile data.',
              actionLabel: 'Try again',
              onAction: () => ref.invalidate(userProfileProvider),
            );
          }

          // Null until the provider lands: never a fake 0 (01b). The stats
          // grid shows a skeleton while loading and '—' on error.
          final speciesCount = lifeListAsync.valueOrNull?.length;
          final stats = statsAsync.whenOrNull(data: (s) => s);
          final logs = stats?.recentLogs ?? const <DiveLog>[];
          final lifeList = lifeListAsync.whenOrNull(data: (ll) => ll) ??
              const <UserLifeListEntry>[];

          return ListView(
            controller: TabScrollRegistry.controllerFor('/profile'),
            physics: const BouncingScrollPhysics(),
            // The nav floats; let the last action clear it.
            padding: const EdgeInsets.only(bottom: 104),
            children: [
              _ProfileHeader(
                profile: profile,
                streakDays: stats?.streakDays ?? 0,
                onQr: () => showProfileQrSheet(context, ref),
              ),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: (statsAsync.isLoading && stats == null) ||
                        (lifeListAsync.isLoading && speciesCount == null)
                    ? ExcludeSemantics(
                        child: AppSkeleton(
                          enabled: true,
                          child: _StatsGrid(
                            totalDives: 0,
                            speciesCount: 0,
                            maxDepthM: 0,
                            units: units,
                            totalHours: 0,
                            diveDepths: const [],
                            diveMinutes: const [],
                            diveCounts: const [],
                            speciesSeen: const [],
                          ),
                        ),
                      )
                    : _StatsGrid(
                        totalDives: profile.totalDives,
                        speciesCount: speciesCount,
                        maxDepthM: stats?.maxDepthM,
                        units: units,
                        totalHours: stats == null
                            ? null
                            : (stats.totalMinutes / 60).floorToDouble(),
                        diveDepths: _diveSeries(logs, (l) => l.maxDepthM),
                        diveMinutes:
                            _diveSeries(logs, (l) => l.durationMin.toDouble()),
                        diveCounts: _countSeries(logs.length),
                        speciesSeen: _speciesSeries(lifeList),
                      ),
              ),
              if (statsAsync.isLoading && stats == null) ...[
                const SectionHeader(title: 'Recent dives'),
                SizedBox(
                  height: 112,
                  child: ExcludeSemantics(
                    child: AppSkeleton(
                      enabled: true,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        itemCount: 3,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: AppSpacing.sm),
                        itemBuilder: (ctx, i) => Container(
                          width: 130,
                          padding:
                              const EdgeInsets.all(AppSpacing.sm + 2),
                          decoration: BoxDecoration(
                            color: cardOn(context),
                            borderRadius:
                                BorderRadius.circular(AppRadius.lg),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '01/01/2026',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: ink3On(context)),
                              ),
                              Text(
                                '20 m',
                                style: Theme.of(context).textTheme.displayMedium,
                              ),
                              Text(
                                '40 min',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: ink2On(context)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (stats != null && stats.recentLogs.isNotEmpty) ...[
                SectionHeader(
                  title: 'Recent dives',
                  trailing: TextButton(
                    onPressed: () => context.push('/dive-logs'),
                    child: const Text('See all'),
                  ),
                ),
                SizedBox(
                  height: 112,
                  child: EdgeFade(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      itemCount: stats.recentLogs.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpacing.sm),
                      itemBuilder: (ctx, i) => _RecentDiveCard(
                          log: stats.recentLogs[i], units: units),
                    ),
                  ),
                ),
              ],
              impactAsync.whenOrNull(
                    data: (impact) =>
                        impact != null && impact.totalSightings > 0
                            ? Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  AppSpacing.md,
                                  AppSpacing.md,
                                  AppSpacing.lg,
                                ),
                                child: _CitizenScienceBanner(impact: impact),
                              )
                            : null,
                  ) ??
                  const SizedBox.shrink(),
              SectionHeader(
                title: 'My Activity',
                trailing: TextButton(
                  onPressed: () => context.push('/life-list'),
                  child: const Text('Life list'),
                ),
              ),
              _NavItem(
                icon: Icons.bookmark_border,
                label: 'Saved sites',
                onTap: () => context.push('/saved-sites'),
              ),
              _NavItem(
                icon: Icons.store_outlined,
                label: 'Dive operators',
                onTap: () => context.push('/operators'),
              ),
              _NavItem(
                icon: Icons.luggage_outlined,
                label: 'Trips',
                onTap: () => context.push('/trips'),
              ),
              _NavItem(
                icon: Icons.sailing_outlined,
                label: 'Departures',
                subtitle: 'Join a dive centre trip',
                onTap: () => context.push('/slots'),
              ),
              _NavItem(
                icon: Icons.calendar_today_outlined,
                label: 'Bookings',
                onTap: () => context.push('/bookings'),
              ),
              _NavItem(
                icon: Icons.emoji_events_outlined,
                label: 'Challenges',
                subtitle: 'Monthly leaderboards',
                onTap: () => context.push('/challenges'),
              ),
              _NavItem(
                icon: Icons.scuba_diving_outlined,
                label: 'Gear & maintenance',
                onTap: () => context.push('/gear'),
              ),
              _NavItem(
                icon: Icons.photo_library_outlined,
                label: 'All photos',
                onTap: () => context.push('/photos'),
              ),
              _NavItem(
                icon: Icons.public_outlined,
                label: 'Public logbook',
                subtitle: ApiConfig.shareLink('/u/${profile.username}')
                    .replaceFirst('https://', ''),
                onTap: () => context.push('/u/${profile.username}'),
              ),
              _NavItem(
                icon: Icons.qr_code_scanner,
                label: 'Verify a dive',
                subtitle: 'Instructors: scan a diver\'s code',
                onTap: () => context.push('/verify'),
              ),
              _NavItem(
                icon: Icons.forum_outlined,
                label: 'Messages',
                subtitle: 'Chat with your dive buddies',
                onTap: () => context.push('/messages'),
              ),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(title: 'Badges'),
              AsyncValueWidget(
                value: badgesAsync,
                loading: const _BadgesSkeleton(),
                onRetry: () => ref.invalidate(userBadgesProvider),
                isEmpty: (badges) => badges.isEmpty,
                empty: const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: EmptyState(
                    icon: Icons.military_tech_outlined,
                    title: 'No badges yet',
                    subtitle: 'Complete dives and sightings to earn badges.',
                  ),
                ),
                data: (badges) => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: badges.map((ub) {
                      final badge = ub.badge;
                      if (badge == null) return const SizedBox.shrink();
                      // Visual chip stays compact; the hit area grows to
                      // 48 px (AppChip precedent, 03 §3).
                      return ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Center(
                          child: ActionChip(
                        avatar: badge.iconUrl != null
                            ? ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                                child: CachedNetworkImage(
                                  imageUrl: badge.iconUrl!,
                                  width: 20,
                                  height: 20,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => ColoredBox(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                  ),
                                  errorWidget: (_, __, ___) => Icon(
                                    Icons.broken_image_outlined,
                                    size: 16,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              )
                            : Icon(
                                _tierIcon(ub.badge?.tier ?? 1),
                                size: 16,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            label: Text(badge.name),
                            onPressed: () =>
                                context.push('/badges/${badge.id}'),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: OutlinedButton.icon(
                  onPressed: () async {
                    // A sign-out wipes the offline queue. Warn when that would
                    // throw away dives the user cannot get back.
                    final pending =
                        await ref.read(syncManagerProvider).pendingCount();
                    if (!context.mounted) return;
                    if (pending > 0) {
                      final leave = await showAppConfirmDialog(
                        context,
                        title: 'Sign out now?',
                        message:
                            '$pending dive${pending == 1 ? '' : 's'} not synced yet '
                            'will be discarded. Connect to the internet and use '
                            'Sync now in Settings to keep them.',
                        confirmLabel: 'Sign out anyway',
                        cancelLabel: 'Keep me signed in',
                        destructive: true,
                      );
                      if (leave != true) return;
                    }
                    await ref.read(authRepositoryProvider).signOut();
                    if (context.mounted) context.go('/login');
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          );
        },
      ),
    );
  }
}

IconData _tierIcon(int tier) {
  return switch (tier) {
    3 => Icons.workspace_premium_outlined,
    2 => Icons.star_outline,
    _ => Icons.military_tech_outlined,
  };
}

/// Typed loading placeholder for the badges wrap: three pill chips in the
/// loaded chips' 48 px hit rows. Dummy strings are paint only (AppSkeleton
/// bones them; semantics excluded).
class _BadgesSkeleton extends StatelessWidget {
  const _BadgesSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  height: 48,
                  alignment: Alignment.center,
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: insetOn(context),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text(
                      'Badge name',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Profile header -----------------------------------------------------------

List<double> _diveSeries(
  List<DiveLog> logs,
  double Function(DiveLog) value,
) {
  if (logs.length < 2) return const [];
  final sorted = [...logs]..sort((a, b) => a.diveDate.compareTo(b.diveDate));
  return [for (final log in sorted) value(log)];
}

/// Cumulative dive count: the line the logbook draws as it fills.
List<double> _countSeries(int count) =>
    count < 2 ? const [] : [for (var i = 1; i <= count; i++) i.toDouble()];

/// New species per calendar month. One month is a dot, not a trend.
List<double> _speciesSeries(List<UserLifeListEntry> entries) {
  if (entries.length < 2) return const [];
  final byMonth = <int, int>{};
  for (final entry in entries) {
    final key = entry.firstSeenAt.year * 12 + entry.firstSeenAt.month;
    byMonth[key] = (byMonth[key] ?? 0) + 1;
  }
  if (byMonth.length < 2) return const [];
  final keys = byMonth.keys.toList()..sort();
  return [for (final key in keys) byMonth[key]!.toDouble()];
}

/// Root loading placeholder: deep header band, stats grid and nav rows at
/// their loaded heights, so the profile lands without a blank flash or a
/// jump. Dummy strings are paint only (semantics excluded).
class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            Container(
              color: AppColors.deep,
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.paddingOf(context).top + 8,
                20,
                64,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.abyss,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.abyss,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.abyss,
                      border: Border.all(color: AppColors.sun, width: 3),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Diver name',
                    style: text.displayMedium?.copyWith(fontSize: 34),
                  ),
                  const SizedBox(height: 2),
                  Text('@username', style: text.bodySmall),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    height: 26,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text('Certification', style: text.labelSmall),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    height: 48,
                    width: 240,
                    decoration: BoxDecoration(
                      color: AppColors.signal,
                      borderRadius: BorderRadius.circular(AppRadius.cta),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Padding(
              padding:
                  EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: _StatsGrid(
                totalDives: 0,
                speciesCount: 0,
                maxDepthM: 0,
                units: Units(UnitSystem.metric),
                totalHours: 0,
                diveDepths: [],
                diveMinutes: [],
                diveCounts: [],
                speciesSeen: [],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            for (var i = 0; i < 5; i++)
              Container(
                height: 56,
                margin: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: cardOn(context),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
            const SizedBox(height: 104),
          ],
        ),
      ),
    );
  }
}

// --- Profile header -----------------------------------------------------------

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.profile,
    required this.streakDays,
    required this.onQr,
  });

  final UserProfile profile;
  final int streakDays;
  final VoidCallback onQr;

  /// The avatar plate when there is no (working) photo: initials on navy.
  Widget _initialsPlate(String initials, TextTheme text) {
    return ColoredBox(
      color: AppColors.navy,
      child: Center(
        child: Text(
          initials,
          style: text.displayMedium?.copyWith(
            color: Colors.white,
            fontSize: 34,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final topInset = MediaQuery.paddingOf(context).top;
    final cert = profile.certificationLevel == CertLevel.none
        ? 'Not certified'
        : '${profile.certificationLevel.label} · '
            '${profile.certificationAgency.dbValue}';
    final nameParts = (profile.fullName ?? '').trim().split(RegExp(r'\s+'));
    final initials = nameParts.first.isEmpty
        ? profile.username[0].toUpperCase()
        : nameParts.take(2).map((p) => p[0]).join().toUpperCase();

    Widget circleButton(IconData icon, String tooltip, VoidCallback onTap) {
      return AppIconButton(
        icon: icon,
        tooltip: tooltip,
        onTap: onTap,
        dark: true,
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: WaveHeader(
        deep: true,
        image: const AssetImage('assets/heroes/profile-mola.jpg'),
        padding: EdgeInsets.fromLTRB(20, topInset + 8, 20, 64),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                Row(
                  children: [
                    circleButton(Icons.qr_code_2, 'My diver card', onQr),
                    const Spacer(),
                    circleButton(
                      Icons.settings_outlined,
                      'Settings',
                      () => context.push('/settings'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.sun, width: 3),
                  ),
                  child: ClipOval(
                    child: SizedBox(
                      width: 84,
                      height: 84,
                      child: profile.avatarUrl != null
                          ? CachedNetworkImage(
                              imageUrl: profile.avatarUrl!,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => _initialsPlate(
                                initials,
                                text,
                              ),
                              errorWidget: (_, __, ___) => _initialsPlate(
                                initials,
                                text,
                              ),
                            )
                          : _initialsPlate(initials, text),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  profile.fullName ?? profile.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.displayMedium?.copyWith(
                    color: Colors.white,
                    fontSize: 34,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '@${profile.username}',
                  style: text.bodySmall?.copyWith(color: AppColors.mint),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _HeaderPill(label: cert),
                    if (streakDays > 0)
                      _HeaderPill(
                        label: '$streakDays-day streak',
                        color: AppColors.sun,
                        ink: AppColors.mintInk,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: () => context.push('/dive-logs/quick'),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Quick log'),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/profile/edit'),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit profile'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        // Solid white: alpha 0.5 measured 1.93–2.39:1 on the
                        // deep header gradient; solid is ≥3.53:1 (override).
                        side: const BorderSide(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            // Nudi rides the crest: the wave band is painted after this, so its
            // foot disappears behind the water line where the page begins.
            Positioned(
              right: -6,
              bottom: -40,
              child: IgnorePointer(
                child: BenthyoMascot(mood: MascotMood.idle, width: 96),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.label, this.color, this.ink});

  final String label;
  final Color? color;
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color ?? AppColors.mint,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: ink ?? AppColors.mintInk,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({
    required this.totalDives,
    required this.speciesCount,
    required this.maxDepthM,
    required this.units,
    required this.totalHours,
    required this.diveDepths,
    required this.diveMinutes,
    required this.diveCounts,
    required this.speciesSeen,
  });

  final int totalDives;

  /// Null while the source provider has no data yet (loading/error): the
  /// card shows '—', never a fake 0.
  final int? speciesCount;
  final double? maxDepthM;
  final Units units;
  final double? totalHours;
  final List<double> diveDepths;
  final List<double> diveMinutes;
  final List<double> diveCounts;
  final List<double> speciesSeen;

  @override
  Widget build(BuildContext context) {
    final depthValue = maxDepthM == null
        ? '—'
        : units.displayDepth(maxDepthM!).toString();
    final hero = _StatCard(
      label: 'Dives logged',
      value: '$totalDives',
      series: diveCounts,
      hero: true,
    );
    final cards = [
      _StatCard(
        label: 'Species',
        value: speciesCount?.toString() ?? '—',
        series: speciesSeen,
      ),
      _StatCard(
        label: 'Max depth',
        value: maxDepthM == null ? '—' : '$depthValue ${units.depthUnit}',
        series: diveDepths,
      ),
      _StatCard(
        label: 'Hours',
        value: totalHours?.toInt().toString() ?? '—',
        series: diveMinutes,
      ),
    ];

    return Column(
      children: [
        hero,
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: cards[i]),
            ],
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.series,
    this.hero = false,
  });

  final String label;
  final String value;
  final List<double> series;

  /// The one gradient card of the page, carrying the headline number.
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = hero ? Colors.white : inkOn(context);
    final sub = hero ? AppColors.mint : ink2On(context);
    final bars =
        hero ? AppColors.mint : Theme.of(context).colorScheme.secondary;

    return Container(
      padding: EdgeInsets.fromLTRB(14, hero ? 16 : 12, 14, hero ? 14 : 12),
      decoration: BoxDecoration(
        gradient: hero ? AppColors.deepCtaGradient : null,
        color: hero ? null : cardOn(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: hero ? null : Border.all(color: ruleOn(context)),
        boxShadow: softShadow(context),
      ),
      child: hero
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        value,
                        maxLines: 1,
                        style: text.headlineLarge?.copyWith(
                          fontSize: 44,
                          fontWeight: FontWeight.w700,
                          height: 0.95,
                          color: fg,
                        ),
                      ),
                    ),
                    _SparkArea(values: series, color: bars),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    fontSize: 12.5,
                    letterSpacing: 0.2,
                    color: sub,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: text.headlineLarge?.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: fg,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    fontSize: 12,
                    color: sub,
                  ),
                ),
                const SizedBox(height: 8),
                _SparkArea(values: series, color: bars, width: double.infinity),
              ],
            ),
    );
  }
}

/// A smoothed area sparkline with an end dot: the shape of the recent series,
/// not a row of anonymous sticks.
class _SparkArea extends StatelessWidget {
  const _SparkArea({
    required this.values,
    required this.color,
    this.width = 74,
  });

  final List<double> values;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) {
    final tail = values.length > 8 ? values.sublist(values.length - 8) : values;
    if (tail.isEmpty) return SizedBox(width: width, height: 26);
    return SizedBox(
      width: width,
      height: 26,
      child: CustomPaint(painter: _SparkAreaPainter(tail, color)),
    );
  }
}

class _SparkAreaPainter extends CustomPainter {
  _SparkAreaPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    var max = 0.0;
    for (final v in values) {
      if (v > max) max = v;
    }
    final scale = max <= 0 ? 1.0 : max;
    final step = values.length <= 1 ? 0.0 : size.width / (values.length - 1);
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(
          i * step,
          size.height - 3 - (size.height - 6) * (values[i] / scale),
        ),
    ];

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final point = points[i];
      final midX = (prev.dx + point.dx) / 2;
      line.cubicTo(midX, prev.dy, midX, point.dy, point.dx, point.dy);
    }

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.30), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(points.last, 2.4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkAreaPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

// --- Recent dive card (horizontal scroll) ------------------------------------

class _RecentDiveCard extends StatelessWidget {
  const _RecentDiveCard({required this.log, required this.units});

  final DiveLog log;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final date = '${log.diveDate.day.toString().padLeft(2, '0')}/'
        '${log.diveDate.month.toString().padLeft(2, '0')}/'
        '${log.diveDate.year}';

    return Container(
      width: 130,
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: cardOn(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: softShadow(context, y: 6, blur: 16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            date,
            style: textTheme.labelSmall?.copyWith(
              color: ink3On(context),
              letterSpacing: 0.4,
            ),
          ),
          Text(
            units.depth(log.maxDepthM),
            style: textTheme.displayMedium,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${log.durationMin} min',
                style: textTheme.labelSmall?.copyWith(
                  color: ink2On(context),
                ),
              ),
              const SizedBox(height: 6),
              _DepthBar(depthM: log.maxDepthM),
            ],
          ),
        ],
      ),
    );
  }
}

class _DepthBar extends StatelessWidget {
  const _DepthBar({required this.depthM});

  final double depthM;

  @override
  Widget build(BuildContext context) {
    final fill = (depthM / 40).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: LinearProgressIndicator(
        value: fill,
        minHeight: 2,
        backgroundColor: ruleOn(context),
        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.deep),
      ),
    );
  }
}

// --- Nav item -----------------------------------------------------------------

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        // One label for the whole row (dive-log list precedent): screen
        // readers should not stitch icon, label and subtitle fragments.
        child: Semantics(
          button: true,
          label: subtitle == null ? label : '$label, $subtitle',
          onTap: onTap,
          child: ExcludeSemantics(
            child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: ruleOn(context))),
          ),
          child: Row(
            children: [
              IconChip(
                child: Icon(icon,
                    size: 18, color: Theme.of(context).colorScheme.secondary),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: Theme.of(context).textTheme.bodyMedium),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: ink3On(context),
                            ),
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: ink3On(context),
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

// --- Citizen science impact banner --------------------------------------------

class _CitizenScienceBanner extends StatelessWidget {
  const _CitizenScienceBanner({required this.impact});

  final CitizenScienceImpact impact;

  void _share() {
    final parts = <String>[];
    if (impact.inatContributed > 0) {
      parts.add('${impact.inatContributed} to iNaturalist');
    }
    if (impact.gbifContributed > 0) {
      parts.add('${impact.gbifContributed} to GBIF');
    }
    final dbText = parts.isEmpty
        ? 'global ocean biodiversity databases'
        : parts.join(' and ');

    SharePlus.instance.share(
      ShareParams(
        text:
            'I\'ve logged ${impact.totalSightings} marine sightings on benthyo, '
            'contributing $dbText. '
            'Help protect the ocean \u2014 track your dives at benthyo.com',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: AppColors.deepCtaGradient,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: [
          BoxShadow(
            color: AppColors.deep.withValues(alpha: 0.35),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Kicker('Citizen science', color: AppColors.mint),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${impact.totalSightings}',
                style: textTheme.headlineLarge?.copyWith(
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'marine sightings logged',
                    style: textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (impact.hasContributed)
            Text(
              [
                if (impact.inatContributed > 0)
                  'iNaturalist · ${impact.inatContributed}',
                if (impact.gbifContributed > 0)
                  'GBIF · ${impact.gbifContributed}',
              ].join('    '),
              style: textTheme.labelSmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.78),
                letterSpacing: 0.4,
              ),
            )
          else
            Text(
              'Enable data sharing in Settings to contribute to iNaturalist and GBIF.',
              style: textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          AppGhostButton(
            label: 'Share your impact',
            icon: Icons.share_outlined,
            glass: true,
            onTap: _share,
          ),
        ],
      ),
    );
  }
}

/// Six soft bars instead of a one-pixel sparkline: at 22 px a line carries no
/// information, a short bar run does (the last bar is the current value).
