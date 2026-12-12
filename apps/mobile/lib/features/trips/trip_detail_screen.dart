import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/models/dive_log.dart';
import '../../core/settings/units.dart';
import '../../core/sound/app_sound.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/ui_kit.dart';
import '../dive_sites/widgets/site_picker_sheet.dart';
import '../social/widgets/diver_search_sheet.dart';
import 'trip_providers.dart';
import 'trip_route_map.dart';

class TripDetailScreen extends ConsumerStatefulWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends ConsumerState<TripDetailScreen> {
  /// Plan is the itinerary; Timeline is what was actually dived.
  int _view = 0;

  String get _tripId => widget.tripId;

  @override
  Widget build(BuildContext context) {
    final tripAsync = ref.watch(tripDetailProvider(_tripId));
    final divesAsync = ref.watch(tripDivesProvider(_tripId));
    final speciesAsync = ref.watch(tripSpeciesProvider(_tripId));
    final dateFormat = DateFormat.yMMMd();

    return Scaffold(
      body: AsyncValueWidget(
        value: tripAsync,
        loading: const _TripDetailSkeleton(),
        onRetry: () => ref.invalidate(tripDetailProvider(_tripId)),
        data: (trip) {
          if (trip == null) {
            return EmptyState(
              icon: Icons.explore_outlined,
              title: 'Trip not found',
              subtitle: 'This trip may have been deleted.',
              actionLabel: 'Go back',
              onAction: () => context.canPop() ? context.pop() : null,
            );
          }
          final dives = divesAsync.valueOrNull ?? const [];
          final speciesCount = speciesAsync.valueOrNull?.length;
          final buddies = trip.members
              .where((m) => m.username != null && !_isMe(m))
              .map((m) => m.name ?? '@${m.username}')
              .whereType<String>()
              .toList();

          final stops = <({int index, LatLng point, TripSite site})>[];
          for (var i = 0; i < trip.sites.length; i++) {
            final site = trip.sites[i];
            if (site.latitude == null || site.longitude == null) continue;
            stops.add(
              (
                index: i + 1,
                point: LatLng(site.latitude!, site.longitude!),
                site: site,
              ),
            );
          }

          return ListView(
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 12,
              bottom: BottomPadding.of(context, minimum: AppSpacing.xl),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: PageHeader(
                  kicker: 'Trip',
                  title: trip.name,
                  subtitle: '${dateFormat.format(trip.startDate)} – '
                      '${dateFormat.format(trip.endDate)}'
                      '${trip.region != null ? ' · ${trip.region}' : ''}',
                  onBack: () =>
                      context.canPop() ? context.pop() : context.go('/trips'),
                ).enter(context),
              ),
              if (buddies.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Kicker(
                    'with ${buddies.join(', ')}',
                    color: ink2On(context),
                  ),
                ),
              if (stops.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: TripRouteMap(
                    points: [
                      for (final s in stops) (index: s.index, point: s.point),
                    ],
                    heroImages: [for (final s in stops) s.site.heroImage],
                    onStopTap: (i) => _openSite(context, stops[i].site.siteId),
                  ),
                ),
              if (dives.isNotEmpty)
                _RecapCard(
                  tripId: _tripId,
                  dives: dives,
                  speciesCount: speciesCount,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                // Underline tabs like the dive-site detail (Airbnb category
                // pattern, REDESIGN/04 §2) instead of the filled pill.
                child: _UnderlineTabs(
                  items: const ['Plan', 'Timeline'],
                  index: _view,
                  onChanged: (i) {
                    AppSound.play(SoundMoment.toggle);
                    setState(() => _view = i);
                  },
                ),
              ),
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppDurations.base,
                switchInCurve: AppCurves.standard,
                switchOutCurve: AppCurves.standard,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    for (final child in previousChildren) child,
                    if (currentChild != null) currentChild,
                  ],
                ),
                child: KeyedSubtree(
                  key: ValueKey(_view),
                  child: _view == 0
                      ? _PlanTab(
                          trip: trip,
                          isLeader: trip.isLeader,
                          onOpenSite: (id) => _openSite(context, id),
                          onAddStop: _addStop,
                          onRemoveStop: (siteId) =>
                              _removeStop(context, siteId),
                        )
                      : _TimelineTab(
                          dives: dives,
                          loading: divesAsync.isLoading,
                          dateFormat: dateFormat,
                          onOpenDive: (id) => context.push('/dive-logs/$id'),
                        ),
                ),
              ),
              _SectionLabel(
                'Divers',
                trailing:
                    Kicker('${trip.members.length}', color: ink3On(context)),
              ),
              if (trip.members.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Text(
                    'No divers added yet.',
                    style: TextStyle(
                      fontSize: 13,
                      color: ink3On(context),
                    ),
                  ),
                ),
              for (final m in trip.members) _CrewRow(member: m, isMe: _isMe(m)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppGhostButton(
                      label: 'Add to calendar',
                      icon: Icons.calendar_month,
                      onTap: () => _addToCalendar(trip),
                    ),
                    if (trip.isLeader) ...[
                      const SizedBox(height: 10),
                      AppCta(
                        label: 'Invite a diver',
                        icon: Icons.person_add,
                        deep: true,
                        onTap: _inviteMember,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  bool _isMe(TripMember member) {
    final me = ref.read(currentUserProvider);
    return me != null && member.userId == me.id;
  }

  void _openSite(BuildContext context, String? siteId) {
    if (siteId != null) context.push('/dive-sites/$siteId');
  }

  Future<void> _addStop() async {
    final site = await SitePickerSheet.pick(context);
    if (site == null) return;
    try {
      await ref
          .read(tripRepositoryProvider)
          .addSite(tripId: _tripId, siteId: site.id);
    } catch (error) {
      if (mounted) {
        AppMessenger.error(context, "Couldn't add the stop. Try again.");
      }
    }
  }

  Future<void> _removeStop(BuildContext context, String siteId) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Remove this stop?',
      message:
          'The site leaves the trip plan. Logged dives stay in the logbook.',
      confirmLabel: 'Remove stop',
      destructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(tripRepositoryProvider).removeSite(_tripId, siteId);
      if (context.mounted) AppMessenger.success(context, 'Stop removed.');
    } catch (error) {
      if (context.mounted) {
        AppMessenger.error(context, "Couldn't remove the stop. Try again.");
      }
    }
  }

  Future<void> _inviteMember() async {
    final userId = await DiverSearchSheet.pick(
      context,
      kicker: 'TRIP',
      title: 'Invite a diver',
    );
    if (userId == null) return;
    try {
      final client = ref.read(supabaseClientProvider);
      final row = await client
          .from('users')
          .select('username')
          .eq('id', userId)
          .maybeSingle();
      final username = (row?['username'] as String?)?.trim();
      if (username == null || username.isEmpty) {
        if (mounted) {
          AppMessenger.error(context, 'This diver has no username yet.');
        }
        return;
      }
      await ref.read(tripRepositoryProvider).invite(_tripId, username);
      if (mounted) {
        AppSound.play(SoundMoment.success);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invited @$username')),
        );
      }
    } catch (error) {
      if (mounted) {
        AppMessenger.error(context, "Couldn't invite the diver. Try again.");
      }
    }
  }

  /// Builds the calendar file on the device and shares it, so the button works
  /// with the API undeployed.
  Future<void> _addToCalendar(TripDetail trip) async {
    final fmt = DateFormat('yyyyMMdd');
    final ics = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Benthyo//Trip//EN',
      'BEGIN:VEVENT',
      'UID:$_tripId@benthyo.com',
      'DTSTAMP:${fmt.format(DateTime.now())}T000000Z',
      'DTSTART;VALUE=DATE:${fmt.format(trip.startDate)}',
      'DTEND;VALUE=DATE:${fmt.format(trip.endDate.add(const Duration(days: 1)))}',
      'SUMMARY:${_escapeIcs(trip.name)}',
      if (trip.region != null) 'LOCATION:${_escapeIcs(trip.region!)}',
      'END:VEVENT',
      'END:VCALENDAR',
    ].join('\r\n');

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            utf8.encode(ics),
            name: 'trip_$_tripId.ics',
            mimeType: 'text/calendar',
          ),
        ],
        subject: '${trip.name} — Benthyo',
      ),
    );
  }
}

String _escapeIcs(String value) =>
    value.replaceAll(r'\', r'\\').replaceAll(',', r'\,').replaceAll(';', r'\;');

/// Typed loading placeholder shaped like the loaded page (header, featured
/// map/recap block, Plan/Timeline tabs, itinerary rows). Dummy strings are
/// paint only: AppSkeleton bones them and semantics are excluded.
class _TripDetailSkeleton extends StatelessWidget {
  const _TripDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Widget row() => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 26,
                  child: Text(
                    '1',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: kickerOn(context),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Stop name',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: inkOn(context),
                        ),
                      ),
                      Text(
                        'Region',
                        maxLines: 1,
                        style: textTheme.bodySmall?.copyWith(
                          color: ink3On(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: ListView(
          padding: EdgeInsets.only(
            top: MediaQuery.paddingOf(context).top + 12,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Trip',
                    style: textTheme.labelSmall?.copyWith(
                      color: ink3On(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Trip name',
                    maxLines: 1,
                    style: textTheme.headlineMedium!.copyWith(
                      fontSize: 24,
                      color: inkOn(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Jan 1, 2026 – Jan 7, 2026',
                    maxLines: 1,
                    style: TextStyle(fontSize: 13, color: ink2On(context)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  color: insetOn(context),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    for (final label in const ['Plan', 'Timeline'])
                      Expanded(
                        child: Center(
                          child: Text(
                            label,
                            style: textTheme.bodyMedium!.copyWith(
                              fontSize: 14,
                              color: inkOn(context),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            row(),
            row(),
            row(),
          ],
        ),
      ),
    );
  }
}

/// Plan/Timeline switch as Airbnb category tabs: 2px ink underline on a
/// hairline rule, 48px hit height. Same labels/styles as the site detail.
class _UnderlineTabs extends StatelessWidget {
  const _UnderlineTabs({
    required this.items,
    required this.index,
    required this.onChanged,
  });

  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: ruleOn(context))),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                label: items[i],
                onTap: () => onChanged(i),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: SizedBox(
                    height: 48,
                    child: Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: Text(
                              items[i],
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium!
                                  .copyWith(
                                    fontSize: 14,
                                    fontWeight: i == index
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: i == index
                                        ? inkOn(context)
                                        : ink3On(context),
                                  ),
                            ),
                          ),
                        ),
                        Container(
                          height: 2,
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          color: i == index
                              ? inkOn(context)
                              : Colors.transparent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A `.k` section label with the mockup's 22/10 rhythm.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title, {this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
        child: SectionTitle(title, trailing: trailing),
      );
}

class _RecapCard extends ConsumerWidget {
  const _RecapCard({
    required this.tripId,
    required this.dives,
    this.speciesCount,
  });

  final String tripId;
  final List<DiveLog> dives;
  final int? speciesCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final maxDepth =
        dives.map((d) => d.maxDepthM).fold<double>(0, (a, b) => a > b ? a : b);
    final minutes =
        dives.map((d) => d.durationMin).fold<int>(0, (a, b) => a + b);
    final summary = '${dives.length} ${dives.length == 1 ? 'dive' : 'dives'}, '
        '${units.depth(maxDepth)} deepest, '
        '${(minutes / 60).toStringAsFixed(1)} h underwater'
        '${speciesCount != null ? ', $speciesCount species' : ''}.\n'
        '${ApiConfig.shareLink('/trips/$tripId')}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: AppCard(
        color: insetOn(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Kicker('Trip recap', color: kickerOn(context)),
            const SizedBox(height: 8),
            Text(
              summary,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: inkOn(context),
              ),
            ),
            const SizedBox(height: 12),
            AppChip(
              label: 'Share recap',
              leading: const Icon(Icons.share, size: 15, color: AppColors.deep),
              onTap: () => SharePlus.instance.share(ShareParams(text: summary)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanTab extends StatelessWidget {
  const _PlanTab({
    required this.trip,
    required this.isLeader,
    required this.onOpenSite,
    required this.onAddStop,
    required this.onRemoveStop,
  });

  final TripDetail trip;
  final bool isLeader;
  final ValueChanged<String> onOpenSite;
  final VoidCallback onAddStop;
  final ValueChanged<String> onRemoveStop;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat.yMMMd();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionLabel(
          'Itinerary',
          trailing: isLeader
              ? AppChip(
                  label: 'Add stop',
                  leading:
                      const Icon(Icons.add, size: 15, color: AppColors.deep),
                  onTap: onAddStop,
                )
              : Kicker(
                  '${trip.sites.length} '
                  '${trip.sites.length == 1 ? 'site' : 'sites'}',
                  color: ink3On(context),
                ),
        ),
        if (trip.sites.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              'No sites added yet.',
              style: TextStyle(
                fontSize: 13,
                color: ink3On(context),
              ),
            ),
          ),
        for (var i = 0; i < trip.sites.length; i++)
          _StopRow(
            index: i + 1,
            name: trip.sites[i].name,
            subtitle: trip.sites[i].plannedDate != null
                ? 'Planned ${dateFormat.format(trip.sites[i].plannedDate!)}'
                : trip.sites[i].region,
            onTap: () => onOpenSite(trip.sites[i].siteId),
            onRemove:
                isLeader ? () => onRemoveStop(trip.sites[i].siteId) : null,
          ),
      ],
    );
  }
}

class _TimelineTab extends ConsumerWidget {
  const _TimelineTab({
    required this.dives,
    required this.loading,
    required this.dateFormat,
    required this.onOpenDive,
  });

  final List<DiveLog> dives;
  final bool loading;
  final DateFormat dateFormat;
  final ValueChanged<String> onOpenDive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    if (loading && dives.isEmpty) {
      // Typed rows like the loaded timeline, not a bare spinner.
      return ExcludeSemantics(
        child: AppSkeleton(
          enabled: true,
          child: Column(
            children: [
              for (var i = 0; i < 3; i++)
                _TimelineRow(
                  date: 'Jan 1, 2026',
                  depth: '20 m',
                  minutes: 40,
                  buddy: 'Buddy',
                  onTap: () {},
                ),
            ],
          ),
        ),
      );
    }
    if (dives.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 42, 16, 4),
        child: Text(
          'No dives logged in this window yet. Log one and it lands here.',
          style: TextStyle(
            fontSize: 13,
            color: ink3On(context),
          ),
        ),
      );
    }
    return Column(
      children: [
        const _SectionLabel('Dives logged'),
        for (final d in dives)
          _TimelineRow(
            date: dateFormat.format(d.diveDate),
            depth: units.depth(d.maxDepthM),
            minutes: d.durationMin,
            buddy: d.buddyName,
            onTap: () => onOpenDive(d.id),
          ),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.date,
    required this.depth,
    required this.minutes,
    required this.onTap,
    this.buddy,
  });

  final String date;
  final String depth;
  final int minutes;
  final String? buddy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    date,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: inkOn(context),
                    ),
                  ),
                  if (buddy != null)
                    Kicker('with $buddy', color: ink3On(context)),
                ],
              ),
            ),
            Text(
              depth,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.deep,
              ),
            ),
            const SizedBox(width: 8),
            Kicker('$minutes min', color: ink3On(context)),
            Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
          ],
        ),
      ),
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.index,
    required this.name,
    required this.onTap,
    this.subtitle,
    this.onRemove,
  });

  final int index;
  final String name;
  final String? subtitle;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                '$index',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: kickerOn(context),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: inkOn(context),
                    ),
                  ),
                  if (subtitle != null)
                    Kicker(subtitle!, color: ink3On(context)),
                ],
              ),
            ),
            if (onRemove != null)
              Semantics(
                button: true,
                label: 'Remove stop',
                onTap: onRemove,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onRemove,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Icon(
                        Icons.close,
                        size: 18,
                        color: ink3On(context),
                      ),
                    ),
                  ),
                ),
              ),
            Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
          ],
        ),
      ),
    );
  }
}

class _CrewRow extends StatelessWidget {
  const _CrewRow({required this.member, required this.isMe});

  final TripMember member;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final name = member.name ?? member.username ?? 'Diver';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppColors.water,
                shape: BoxShape.circle,
                image: member.avatarUrl != null
                    ? DecorationImage(
                        image: CachedNetworkImageProvider(member.avatarUrl!),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: member.avatarUrl == null
                  ? Text(
                      name.substring(0, 1).toUpperCase(),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: kickerOn(context),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isMe ? '$name (you)' : name,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: inkOn(context),
                ),
              ),
            ),
            if (member.role == 'leader') ...[
              const AppBadge(label: 'Leader'),
              const SizedBox(width: 8),
            ],
            Kicker(
              'Waiver ${member.waiverSigned ? '✓' : '—'} · '
              'Medical ${member.medicalComplete ? '✓' : '—'}',
              color: ink3On(context),
              fontSize: 9.5,
            ),
          ],
        ),
      ),
    );
  }
}
