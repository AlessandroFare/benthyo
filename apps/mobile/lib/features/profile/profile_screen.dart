import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/models/citizen_science_impact.dart';
import '../../core/models/dive_log.dart';
import '../../core/models/enums.dart';
import '../../core/models/user_profile.dart';
import '../../core/settings/units.dart';
import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/utils/string_x.dart';
import '../../core/widgets/edge_fade.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/count_up.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/icon_chip.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/supabase/supabase_client.dart';
import '../auth/auth_providers.dart';
import '../dive_logs/dive_logs_providers.dart';
import '../dive_logs/paper_logbook_providers.dart';
import '../life_list/life_list_providers.dart';
import '../sightings/sightings_providers.dart';
import '../social/widgets/profile_qr_sheet.dart';
import 'profile_providers.dart';

// ─── Derived stats provider ───────────────────────────────────────────────────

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

// ─── Screen ───────────────────────────────────────────────────────────────────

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
      title: 'Profile',
      scrollController: TabScrollRegistry.controllerFor('/profile'),
      showBack: false,
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/profile'),
      actions: [
        IconButton(
          icon: const Icon(Icons.qr_code_2),
          tooltip: 'My diver card',
          onPressed: () => showProfileQrSheet(context, ref),
        ),
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => context.push('/settings'),
        ),
      ],
      body: AsyncValueWidget(
        value: profileAsync,
        data: (profile) {
          if (profile == null) {
            return const EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Profile not found',
              subtitle: 'Unable to load your profile data.',
            );
          }

          final speciesCount =
              lifeListAsync.whenOrNull(data: (ll) => ll.length) ?? 0;
          final stats = statsAsync.whenOrNull(data: (s) => s);

          return ListView(
            controller: TabScrollRegistry.controllerFor('/profile'),
            physics: const BouncingScrollPhysics(),
            // The nav floats; let the last action clear it.
            padding: const EdgeInsets.only(bottom: 104),
            children: [
              _ProfileHeader(
                profile: profile,
                streakDays: stats?.streakDays ?? 0,
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: _StatsGrid(
                  totalDives: profile.totalDives,
                  speciesCount: speciesCount,
                  maxDepthM: stats?.maxDepthM ?? 0,
                  units: units,
                  totalHours: ((stats?.totalMinutes ?? 0) / 60).floorToDouble(),
                ),
              ),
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
                    itemBuilder: (ctx, i) =>
                        _RecentDiveCard(log: stats.recentLogs[i], units: units),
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
                      return ActionChip(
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
                        onPressed: () => context.push('/badges/${badge.id}'),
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

// ─── Profile header ───────────────────────────────────────────────────────────

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile, required this.streakDays});

  final UserProfile profile;
  final int streakDays;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final headerButtonStyle = OutlinedButton.styleFrom(
      foregroundColor: AppColors.chartInk,
      side: const BorderSide(color: AppColors.chartRule),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
    );
    final cert = profile.certificationLevel == CertLevel.none
        ? 'NOT CERTIFIED'
        : '${profile.certificationLevel.dbValue.toUpperCase()} · '
            '${profile.certificationAgency.dbValue.toUpperCase()}';
    // A diver is known by their name, not by their handle's first letter.
    final nameParts = (profile.fullName ?? '').trim().split(RegExp(r'\s+'));
    final initials = nameParts.first.isEmpty
        ? profile.username[0].toUpperCase()
        : nameParts.take(2).map((p) => p[0]).join().toUpperCase();

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.chartPanel,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.data.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Container(
                  width: 64,
                  height: 64,
                  color: AppColors.chartInset,
                  child: profile.avatarUrl != null
                      ? Image(
                          image: CachedNetworkImageProvider(
                            profile.avatarUrl!,
                          ),
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                        )
                      : Center(
                          child: Text(
                            initials,
                            style: textTheme.headlineLarge?.copyWith(
                              color: AppColors.chartInk,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DIVER',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.data,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profile.fullName ?? profile.username,
                      style: textTheme.headlineLarge?.copyWith(
                        color: AppColors.chartInk,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '@${profile.username}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.chartInk2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (profile.bio.isUsable) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              profile.bio!,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.chartInk2,
                height: 1.4,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.chartRule)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    cert,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.chartInk2,
                      letterSpacing: 1.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (streakDays > 0) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    width: 6,
                    height: 6,
                    color: AppColors.signal,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$streakDays-DAY STREAK',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.chartInk,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/dive-logs/quick'),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Quick log'),
                  style: headerButtonStyle,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/profile/edit'),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit profile'),
                  style: headerButtonStyle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── 4-stat grid ─────────────────────────────────────────────────────────────

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({
    required this.totalDives,
    required this.speciesCount,
    required this.maxDepthM,
    required this.units,
    required this.totalHours,
  });

  final int totalDives;
  final int speciesCount;
  final double maxDepthM;
  final Units units;
  final double totalHours;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _StatTile(label: 'DIVES', value: totalDives),
      _StatTile(label: 'SPECIES', value: speciesCount),
      _StatTile(
        label: 'MAX DEPTH',
        value: units.displayDepth(maxDepthM),
        suffix: ' ${units.depthUnit}',
        depthM: maxDepthM,
      ),
      _StatTile(label: 'HOURS', value: totalHours.toInt()),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Row(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            Expanded(child: tiles[i]),
            if (i < tiles.length - 1) const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    this.suffix = '',
    this.depthM,
  });

  final String label;
  final int value;
  final String suffix;

  /// Only depth carries a bar: it is the one stat with an honest scale
  /// (shared _DepthBar, 40 m = full). The others have no denominator.
  final double? depthM;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.raised,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.rule),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: CountUp(
              value: value,
              suffix: suffix,
              style: text.displayMedium,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            style: text.labelSmall?.copyWith(
              color: ink3On(context),
              letterSpacing: 0.8,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          if (depthM != null)
            _DepthBar(depthM: depthM!)
          else
            const SizedBox(height: 2),
        ],
      ),
    );
  }
}

// ─── Recent dive card (horizontal scroll) ────────────────────────────────────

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
        color: AppColors.raised,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.rule),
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
        backgroundColor: AppColors.rule,
        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.deep),
      ),
    );
  }
}

// ─── Nav item ─────────────────────────────────────────────────────────────────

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
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.rule)),
          ),
          child: Row(
            children: [
              IconChip(
                child: Icon(icon, size: 18, color: AppColors.deep),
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
    );
  }
}

// ─── Citizen science impact banner ────────────────────────────────────────────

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
        color: AppColors.chartPanel,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.data.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CITIZEN SCIENCE',
            style: textTheme.labelMedium?.copyWith(
              color: AppColors.data,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${impact.totalSightings}',
                style: textTheme.headlineLarge?.copyWith(
                  color: AppColors.chartInk,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'marine sightings logged',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.chartInk2,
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
                color: AppColors.chartInk2,
                letterSpacing: 0.4,
              ),
            )
          else
            Text(
              'Enable data sharing in Settings to contribute to iNaturalist and GBIF.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.chartInk2,
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: _share,
              icon: const Icon(Icons.share_outlined, size: 16),
              label: const Text('Share your impact'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.chartInk,
                side: const BorderSide(color: AppColors.chartRule),
                textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
