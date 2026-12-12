import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/ui_kit.dart';

/// A dive site drawn from a slot: the linked catalogue site when the operator
/// pinned one, otherwise the free-text label they typed.
String slotSiteName(Map<String, dynamic> slot) {
  final site = slot['dive_site'] as Map<String, dynamic>?;
  return site?['name'] as String? ??
      slot['site_label'] as String? ??
      'Dive site';
}

/// Catalogue photo of the slot's pinned site (metadata.hero_image), for the
/// row thumb. Null when the slot has no pinned site or the site has no photo.
String? slotSiteHeroUrl(Map<String, dynamic> slot) {
  final site = slot['dive_site'] as Map<String, dynamic>?;
  final meta = site?['metadata'];
  if (meta is! Map) return null;
  final v = meta['hero_image'] as String?;
  return v == null || v.isEmpty ? null : v;
}

/// Harvested centre logo from the operator embed (same junk filter as
/// Operator.logoUrl), for the booking row mark.
String? operatorLogoUrl(Map<String, dynamic> operator) {
  final meta = operator['metadata'];
  if (meta is! Map) return null;
  final v = meta['logo_url'] as String?;
  if (v == null || v.isEmpty) return null;
  if (RegExp(
    r'facebook|instagram|youtube|twitter|google\.com/s2|gstatic',
    caseSensitive: false,
  ).hasMatch(v)) {
    return null;
  }
  return v;
}

/// A seat price. Zero is "Free" rather than "0.00": a centre running a
/// course trip or a club dive charges nothing to join.
String slotPriceLabel(int cents, String currency) {
  if (cents <= 0) return 'Free';
  return (cents / 100).humanizedCurrency(currency.toUpperCase());
}

/// The departure logistics a diver needs before the boat leaves: where to
/// meet, when it leaves and comes back, and what to bring. The centre fills
/// these on its dashboard; when it has filled none of them this draws nothing.
class DepartureDetails extends StatelessWidget {
  const DepartureDetails({super.key, required this.slot, this.title = false});

  final Map<String, dynamic> slot;

  /// The centred block on the booking screen reads with a heading; the
  /// booking row takes the bare lines.
  final bool title;

  static bool has(Map<String, dynamic>? slot) {
    if (slot == null) return false;
    final point = (slot['meeting_point'] as String?)?.trim();
    final checklist = slot['checklist'];
    return (point != null && point.isNotEmpty) ||
        slot['meeting_time'] != null ||
        slot['return_time'] != null ||
        (checklist is List && checklist.isNotEmpty);
  }

  /// Postgres `time` arrives as "07:45:00"; show the HH:mm part.
  static String? _time(Object? raw) =>
      raw is String && raw.length >= 5 ? raw.substring(0, 5) : null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final meeting = _time(slot['meeting_time']);
    final back = _time(slot['return_time']);
    final point = (slot['meeting_point'] as String?)?.trim();
    final checklist = (slot['checklist'] as List?)
            ?.whereType<String>()
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        const <String>[];

    final meetLine = [
      if (meeting != null) 'Meet $meeting',
      if (point != null && point.isNotEmpty) point,
      if (back != null) 'back $back',
    ].join(' · ');

    if (meetLine.isEmpty && checklist.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title) ...[
          Text('Everything for the day', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
        ],
        if (meetLine.isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.place_outlined,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  meetLine,
                  style: textTheme.bodySmall?.copyWith(height: 1.4),
                ),
              ),
            ],
          ),
        if (checklist.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.checklist, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Bring: ${checklist.join(', ')}',
                  style: textTheme.bodySmall?.copyWith(height: 1.4),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The departure rows, shared by the global slot browser and a centre's page
/// (which hides the operator name — it is the page's own name).
class SlotRows extends StatelessWidget {
  const SlotRows({
    super.key,
    required this.slots,
    required this.onBook,
    this.showOperator = true,
    this.bookedSlotIds = const {},
    this.waitlistedSlotIds = const {},
    this.onWaitlist,
    this.onLeaveWaitlist,
  });

  final List<Map<String, dynamic>> slots;

  /// Called with the slot id. Null on a row means it is full.
  final void Function(String slotId) onBook;
  final bool showOperator;

  /// The departures this diver already holds a seat on: their row reads
  /// "Booked" and cannot be joined twice (the RPC refuses too).
  final Set<String> bookedSlotIds;

  /// The departures this diver is queued on. A full row offers the waitlist
  /// instead of a dead button.
  final Set<String> waitlistedSlotIds;
  final void Function(String slotId)? onWaitlist;
  final void Function(String slotId)? onLeaveWaitlist;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final slot in slots)
          _SlotRow(
            siteName: slotSiteName(slot),
            siteHeroUrl: slotSiteHeroUrl(slot),
            operatorName: showOperator
                ? ((slot['operator'] as Map<String, dynamic>?)?['name']
                        as String? ??
                    'Operator')
                : null,
            operatorLogoUrl: showOperator
                ? operatorLogoUrl(
                    slot['operator'] as Map<String, dynamic>? ??
                        const <String, dynamic>{},
                  )
                : null,
            date: _parseDate(slot['trip_date'] as String?),
            departTime: _departTime(slot['depart_at'] as String?),
            priceLabel: slotPriceLabel(
              (slot['price_cents'] as num?)?.toInt() ?? 0,
              slot['currency'] as String? ?? 'eur',
            ),
            capacityLabel:
                '${((slot['booked_count'] as num?)?.toInt() ?? 0).humanizedCount()}/'
                '${(slot['max_capacity'] as num?)?.toInt() ?? 0} booked',
            booked: bookedSlotIds.contains(slot['id'] as String),
            waitlisted: waitlistedSlotIds.contains(slot['id'] as String),
            full: ((slot['booked_count'] as num?)?.toInt() ?? 0) >=
                ((slot['max_capacity'] as num?)?.toInt() ?? 0),
            onBook: () => onBook(slot['id'] as String),
            onWaitlist: onWaitlist == null
                ? null
                : () => onWaitlist!(slot['id'] as String),
            onLeaveWaitlist: onLeaveWaitlist == null
                ? null
                : () => onLeaveWaitlist!(slot['id'] as String),
          ),
      ],
    );
  }

  DateTime? _parseDate(String? value) =>
      value == null || value.isEmpty ? null : DateTime.tryParse(value);

  String? _departTime(String? departAt) {
    if (departAt == null || !departAt.contains('T')) return null;
    final time = departAt.split('T')[1];
    return time.length >= 5 ? time.substring(0, 5) : null;
  }
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({
    required this.siteName,
    this.siteHeroUrl,
    required this.operatorName,
    this.operatorLogoUrl,
    required this.date,
    required this.departTime,
    required this.priceLabel,
    required this.capacityLabel,
    required this.full,
    required this.booked,
    required this.waitlisted,
    this.onBook,
    this.onWaitlist,
    this.onLeaveWaitlist,
  });

  final String siteName;
  final String? siteHeroUrl;
  final String? operatorName;
  final String? operatorLogoUrl;
  final DateTime? date;
  final String? departTime;
  final String priceLabel;
  final String capacityLabel;
  final bool full;
  final bool booked;
  final bool waitlisted;
  final VoidCallback? onBook;
  final VoidCallback? onWaitlist;
  final VoidCallback? onLeaveWaitlist;

  @override
  Widget build(BuildContext context) {
    final label = booked
        ? 'Booked'
        : full
            ? (waitlisted ? 'On waitlist' : 'Waitlist')
            : 'Join';
    final chipTap = booked
        ? null
        : full
            ? (waitlisted ? onLeaveWaitlist : onWaitlist)
            : onBook;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 9),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (siteHeroUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: AppNetworkImage(
                  siteHeroUrl!,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  cacheWidth: 120,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(width: 12),
            ] else
              Container(
                width: 50,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: insetOn(context),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Column(
                  children: [
                    Text(
                      date != null ? DateFormat.d().format(date!) : '—',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        height: 1,
                        color: kickerOn(context),
                      ),
                    ),
                    if (date != null)
                      Text(
                        DateFormat.MMM().format(date!).toUpperCase(),
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                          color: kickerOn(context),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    siteName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: inkOn(context),
                    ),
                  ),
                  if (operatorName != null)
                    Row(
                      children: [
                        if (operatorLogoUrl != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            child: AppNetworkImage(
                              operatorLogoUrl!,
                              width: 18,
                              height: 18,
                              fit: BoxFit.contain,
                              cacheWidth: 54,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            operatorName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: ink2On(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 3),
                  Text(
                    '${date != null ? date!.formattedDate(Localizations.localeOf(context).languageCode) : 'Date TBC'}'
                    '${departTime != null ? ' · $departTime' : ''}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: ink3On(context),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      AppBadge(label: priceLabel),
                      // Full means waitlist-only: the one attention state
                      // this row carries (warn pair, 03 §1.4).
                      AppBadge(
                        label: capacityLabel,
                        tone: full ? BadgeTone.warn : BadgeTone.neutral,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // AppChip's GestureDetector carries no button role (core debt,
            // 03-sealife): give the tappable chip its button + label here.
            if (chipTap == null)
              AppChip(
                label: label,
                selected: !booked && !full,
                onTap: chipTap,
              )
            else
              Semantics(
                button: true,
                label: label,
                excludeSemantics: true,
                onTap: chipTap,
                child: AppChip(
                  label: label,
                  selected: !booked && !full,
                  onTap: chipTap,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
