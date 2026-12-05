import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/api_config.dart';
import '../../core/sound/app_sound.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/string_x.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import 'bookings_providers.dart';
import 'slot_rows.dart';

class BookingListScreen extends ConsumerWidget {
  const BookingListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(myBookingsProvider);

    return AppScaffold(
      title: 'My bookings',
      body: AsyncValueWidget(
        value: bookingsAsync,
        onRetry: () => ref.invalidate(myBookingsProvider),
        loading: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          itemCount: 5,
          itemBuilder: (_, __) => Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: ShimmerSkeleton(
              child: Container(
                height: 72,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
            ),
          ),
        ),
        isEmpty: (list) => list.isEmpty,
        empty: const EmptyState(
          icon: Icons.event_note_outlined,
          title: 'No bookings yet',
          subtitle: 'Browse available dive slots to book your next trip.',
        ),
        data: (bookings) => ListView.builder(
          padding: EdgeInsets.only(
            bottom: BottomPadding.of(context),
          ),
          itemCount: bookings.length,
          itemBuilder: (context, index) {
            final b = bookings[index];
            final slot = b['slot'] as Map<String, dynamic>? ?? {};
            final operator = b['operator'] as Map<String, dynamic>? ?? {};
            final status =
                (b['status'] as String?).orPlaceholder('unknown');
            final tripDate = slot['trip_date'] as String? ?? '';
            final price = (b['price_cents'] as num?)?.toInt() ?? 0;
            final slotId = b['slot_id'] as String?;
            final date =
                tripDate.isNotEmpty ? DateTime.tryParse(tripDate) : null;

            final phone = operator['phone'] as String?;
            final digits = phone?.replaceAll(RegExp(r'[^\d]'), '') ?? '';

            return _BookingRow(
              slot: slot,
              siteName: slotSiteName(slot),
              operatorName: operator['name'] as String? ?? 'Operator',
              date: date,
              status: status,
              priceLabel:
                  slotPriceLabel(price, b['currency'] as String? ?? 'eur'),
              seats: (b['seats'] as num?)?.toInt() ?? 1,
              // `cancel_booking` accepts a confirmed booking too: a free
              // departure is confirmed the moment it is joined.
              onCancel: status == 'pending_payment' || status == 'confirmed'
                  ? () => _cancelBooking(context, ref, b['id'] as String)
                  : null,
              onAlbum: slotId != null &&
                      status != 'cancelled' &&
                      status != 'refunded'
                  ? () => context.push('/album/$slotId')
                  : null,
              whatsappUrl: digits.isEmpty
                  ? null
                  : 'https://wa.me/$digits?text=${Uri.encodeComponent(
                      'Hi, about my Benthyo booking for '
                      '${slotSiteName(slot)} on '
                      '${date != null ? date.formattedDate(Localizations.localeOf(context).languageCode) : tripDate}',
                    )}',
            );
          },
        ),
      ),
    );
  }

  Future<void> _cancelBooking(
      BuildContext context, WidgetRef ref, String bookingId,) async {
    final token =
        ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
    if (token == null) return;

    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/bookings/$bookingId/cancel'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (res.statusCode >= 200 && res.statusCode < 300) {
      ref.invalidate(myBookingsProvider);
      if (context.mounted) {
        AppSound.play(SoundMoment.success);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking cancelled')),
        );
      }
    } else if (context.mounted) {
      // Silence here made a failed cancel look like it worked.
      AppSound.play(SoundMoment.error);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Cancellation didn't go through. Check your connection and try again.",
          ),
        ),
      );
    }
  }
}

class _BookingRow extends StatelessWidget {
  const _BookingRow({
    required this.slot,
    required this.siteName,
    required this.operatorName,
    required this.date,
    required this.status,
    required this.priceLabel,
    this.seats = 1,
    this.onCancel,
    this.onAlbum,
    this.whatsappUrl,
  });

  final Map<String, dynamic> slot;
  final String siteName;
  final String operatorName;
  final DateTime? date;
  final String status;
  final String priceLabel;
  final int seats;
  final VoidCallback? onCancel;
  final VoidCallback? onAlbum;
  final String? whatsappUrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final (filled, statusColor) = switch (status) {
      'confirmed' => (true, scheme.primary),
      'cancelled' => (false, scheme.error),
      _ => (false, scheme.onSurfaceVariant),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: scheme.outline),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  date != null ? DateFormat.d().format(date!) : '—',
                  style: textTheme.titleMedium,
                ),
                if (date != null)
                  Text(
                    DateFormat.MMM().format(date!).toUpperCase(),
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 9,
                      letterSpacing: 0.8,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  siteName,
                  style: textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  operatorName,
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: filled ? statusColor : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: filled ? statusColor : scheme.outline,
                        ),
                      ),
                      child: Text(
                        status.replaceAll('_', ' ').toUpperCase(),
                        style: textTheme.labelSmall?.copyWith(
                          color: filled ? scheme.onPrimary : statusColor,
                          fontSize: 9,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        priceLabel,
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (seats > 1) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '×$seats seats',
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
                if (DepartureDetails.has(slot)) ...[
                  const SizedBox(height: AppSpacing.sm),
                  DepartureDetails(slot: slot),
                ],
                if (whatsappUrl != null || onAlbum != null || onCancel != null)
                  Row(
                    children: [
                      if (whatsappUrl != null)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.chat_outlined, size: 20),
                          tooltip: 'Message the centre on WhatsApp',
                          onPressed: () => launchUrl(
                            Uri.parse(whatsappUrl!),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      if (onAlbum != null)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.photo_library_outlined, size: 20),
                          tooltip: 'Trip album',
                          onPressed: onAlbum,
                        ),
                      const Spacer(),
                      if (onCancel != null)
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: scheme.error),
                          onPressed: onCancel,
                          child: const Text('Cancel'),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
