import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/models/dive_log.dart';
import '../../core/settings/units.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../dive_sites/dive_sites_providers.dart';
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
    final text = Theme.of(context).textTheme;

    return AppScaffold(
      title: 'Trip',
      body: AsyncValueWidget(
        value: tripAsync,
        data: (trip) {
          if (trip == null) {
            return const Center(child: Text('Trip not found'));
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
            stops.add((
              index: i + 1,
              point: LatLng(site.latitude!, site.longitude!),
              site: site,
            ));
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TRIP',
                      style: text.labelMedium?.copyWith(
                        color: AppColors.ink3,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(trip.name, style: text.displaySmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${dateFormat.format(trip.startDate)} – '
                      '${dateFormat.format(trip.endDate)}'
                      '${trip.region != null ? ' · ${trip.region}' : ''}',
                      style: text.bodySmall?.copyWith(color: AppColors.ink2),
                    ),
                    if (buddies.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'with ${buddies.join(', ')}',
                        style: text.bodyMedium?.copyWith(color: AppColors.ink),
                      ),
                    ],
                  ],
                ),
              ),
              if (stops.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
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
              const SizedBox(height: AppSpacing.md),
              _SegmentedSwitch(
                labels: const ['Plan', 'Timeline'],
                selected: _view,
                onSelected: (i) => setState(() => _view = i),
              ),
              if (_view == 0)
                _PlanTab(
                  trip: trip,
                  isLeader: trip.isLeader,
                  onOpenSite: (id) => _openSite(context, id),
                  onAddStop: _addStop,
                  onRemoveStop: (siteId) =>
                      ref.read(tripRepositoryProvider).removeSite(_tripId, siteId),
                )
              else
                _TimelineTab(
                  dives: dives,
                  loading: divesAsync.isLoading,
                  dateFormat: dateFormat,
                  onOpenDive: (id) => context.push('/dive-logs/$id'),
                ),
              SectionHeader(
                title: 'Divers',
                trailing: Text(
                  '${trip.members.length}',
                  style: text.labelMedium?.copyWith(
                    color: AppColors.ink3,
                    letterSpacing: 0,
                  ),
                ),
              ),
              if (trip.members.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Text(
                    'No divers added yet.',
                    style: text.bodySmall?.copyWith(color: AppColors.ink3),
                  ),
                ),
              for (final m in trip.members)
                _CrewRow(member: m, isMe: _isMe(m)),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _addToCalendar(trip),
                      icon: const Icon(Icons.calendar_month, size: 18),
                      label: const Text('Add to calendar'),
                    ),
                    if (trip.isLeader) ...[
                      const SizedBox(height: AppSpacing.sm),
                      OutlinedButton.icon(
                        onPressed: _inviteMember,
                        icon: const Icon(Icons.person_add, size: 18),
                        label: const Text('Invite a diver'),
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
    final siteId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _SitePickerSheet(),
    );
    if (siteId == null) return;
    try {
      await ref
          .read(tripRepositoryProvider)
          .addSite(tripId: _tripId, siteId: siteId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add the stop: $error')),
        );
      }
    }
  }

  Future<void> _inviteMember() async {
    final controller = TextEditingController();
    final username = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Invite diver'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Username'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Invite'),
          ),
        ],
      ),
    );
    if (username == null || username.isEmpty) return;
    try {
      await ref.read(tripRepositoryProvider).invite(_tripId, username);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invited @${username.replaceFirst('@', '')}')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not invite: $error')),
        );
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

/// Plan / Timeline toggle, matching the store panels.
class _SegmentedSwitch extends StatelessWidget {
  const _SegmentedSwitch({
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: AppColors.rule),
        ),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: GestureDetector(
                  onTap: () => onSelected(i),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: i == selected ? scheme.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.sm - 2),
                    ),
                    child: Text(
                      labels[i],
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: i == selected
                                ? scheme.onPrimary
                                : scheme.onSurface,
                          ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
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
    final text = Theme.of(context).textTheme;
    final units = ref.watch(unitsProvider);
    final maxDepth = dives
        .map((d) => d.maxDepthM)
        .fold<double>(0, (a, b) => a > b ? a : b);
    final minutes =
        dives.map((d) => d.durationMin).fold<int>(0, (a, b) => a + b);
    final summary = '${dives.length} ${dives.length == 1 ? 'dive' : 'dives'}, '
        '${units.depth(maxDepth)} deepest, '
        '${(minutes / 60).toStringAsFixed(1)} h underwater'
        '${speciesCount != null ? ', $speciesCount species' : ''}.\n'
        '${ApiConfig.shareLink('/trips/$tripId')}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.chartPanel,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.chartRule),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'TRIP RECAP',
              style: text.labelMedium?.copyWith(
                color: AppColors.data,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              summary,
              style: text.bodyMedium?.copyWith(
                color: AppColors.chartInk2,
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: () =>
                  SharePlus.instance.share(ShareParams(text: summary)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.chartInk,
                side: const BorderSide(color: AppColors.chartRule),
                minimumSize: const Size(0, 44),
              ),
              icon: const Icon(Icons.share, size: 18),
              label: const Text('Share recap'),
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
    final text = Theme.of(context).textTheme;
    final dateFormat = DateFormat.yMMMd();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Itinerary',
          trailing: isLeader
              ? TextButton.icon(
                  onPressed: onAddStop,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add stop'),
                )
              : Text(
                  '${trip.sites.length} '
                  '${trip.sites.length == 1 ? 'site' : 'sites'}',
                  style: text.labelMedium?.copyWith(
                    color: AppColors.ink3,
                    letterSpacing: 0,
                  ),
                ),
        ),
        if (trip.sites.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Text(
              'No sites added yet.',
              style: text.bodySmall?.copyWith(color: AppColors.ink3),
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
            onRemove: isLeader
                ? () => onRemoveStop(trip.sites[i].siteId)
                : null,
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
    final text = Theme.of(context).textTheme;
    final units = ref.watch(unitsProvider);
    if (loading && dives.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (dives.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Text(
          'No dives logged in this window yet. Log one and it lands here.',
          style: text.bodySmall?.copyWith(color: AppColors.ink3),
        ),
      );
    }
    return Column(
      children: [
        const SectionHeader(title: 'Dives logged'),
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
    final text = Theme.of(context).textTheme;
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(date, style: text.bodyMedium),
                    if (buddy != null)
                      Text(
                        'with $buddy',
                        style: text.labelSmall?.copyWith(
                          color: AppColors.ink3,
                        ),
                      ),
                  ],
                ),
              ),
              Text(depth, style: text.titleMedium),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '$minutes min',
                style: text.labelSmall?.copyWith(color: AppColors.ink3),
              ),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.ink3),
            ],
          ),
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
    final text = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        focusColor: AppColors.data.withValues(alpha: 0.12),
        hoverColor: AppColors.data.withValues(alpha: 0.08),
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
              SizedBox(
                width: 28,
                child: Text(
                  '$index',
                  style: text.displaySmall?.copyWith(
                    fontSize: 20,
                    color: AppColors.ink3,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: text.headlineMedium),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: text.labelSmall?.copyWith(color: AppColors.ink3),
                      ),
                  ],
                ),
              ),
              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove stop',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onRemove,
                ),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.ink3),
            ],
          ),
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
    final text = Theme.of(context).textTheme;
    final name = member.name ?? member.username ?? 'Diver';
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.rule)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.water,
              shape: BoxShape.circle,
              image: member.avatarUrl != null
                  ? DecorationImage(
                      image: NetworkImage(member.avatarUrl!),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: member.avatarUrl == null
                ? Text(
                    name.substring(0, 1).toUpperCase(),
                    style: text.labelMedium?.copyWith(color: AppColors.deep),
                  )
                : null,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              isMe ? '$name (you)' : name,
              style: text.bodyMedium,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (member.role == 'leader')
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Text(
                'LEADER',
                style: text.labelSmall?.copyWith(
                  color: AppColors.data,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          Text(
            'Waiver ${member.waiverSigned ? '✓' : '—'} · '
            'Medical ${member.medicalComplete ? '✓' : '—'}',
            style: text.labelSmall?.copyWith(
              fontSize: 11,
              color: AppColors.ink3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Site search for the "Add stop" flow, reading dive_sites directly.
class _SitePickerSheet extends ConsumerStatefulWidget {
  const _SitePickerSheet();

  @override
  ConsumerState<_SitePickerSheet> createState() => _SitePickerSheetState();
}

class _SitePickerSheetState extends ConsumerState<_SitePickerSheet> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(diveSiteSearchProvider(_query));
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: TextField(
                controller: _controller,
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Search dive sites',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: AsyncValueWidget(
                value: results,
                isEmpty: (items) => items.isEmpty,
                empty: const Center(
                  child: Text(
                    'No sites match',
                    style: TextStyle(color: AppColors.ink3),
                  ),
                ),
                data: (sites) => ListView.builder(
                  itemCount: sites.length,
                  itemBuilder: (context, i) => ListTile(
                    title: Text(sites[i].name),
                    subtitle: Text(
                      [sites[i].region, sites[i].countryCode]
                          .whereType<String>()
                          .join(' · '),
                    ),
                    onTap: () => Navigator.pop(context, sites[i].id),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
