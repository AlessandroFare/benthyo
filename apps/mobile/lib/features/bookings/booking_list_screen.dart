import 'package:flutter/services.dart';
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
import '../../core/widgets/app_network_image.dart';
import '../../core/utils/string_x.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ui_kit.dart';
import 'bookings_providers.dart';
import 'slot_rows.dart';

class BookingListScreen extends ConsumerWidget {
  const BookingListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(myBookingsProvider);

    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: AsyncValueWidget(
        value: bookingsAsync,
        onRetry: () => ref.invalidate(myBookingsProvider),
        loading: ListView(
          padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 16),
          children: [
            PageHeader(
              kicker: 'Departures',
              title: 'My bookings',
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/profile'),
            ),
            const SizedBox(height: 20),
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppSkeleton(
                  enabled: true,
                  child: Container(
                    height: 92,
                    decoration: BoxDecoration(
                      color:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                  ),
                ),
              ),
          ],
        ),
        isEmpty: (list) => list.isEmpty,
        empty: const EmptyState(
          icon: Icons.event_note_outlined,
          title: 'No bookings yet',
          subtitle: 'Browse available dive slots to book your next trip.',
        ),
        data: (bookings) {
          final languageCode = Localizations.localeOf(context).languageCode;
          return RefreshIndicator(
            color: Theme.of(context).colorScheme.secondary,
            onRefresh: () async {
              await HapticFeedback.selectionClick();
              ref.invalidate(myBookingsProvider);
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                topInset + 12,
                16,
                BottomPadding.of(context, minimum: AppSpacing.lg),
              ),
              itemCount: bookings.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: PageHeader(
                      kicker: 'Departures',
                      title: 'My bookings',
                      onBack: () => context.canPop()
                          ? context.pop()
                          : context.go('/trips'),
                    ),
                  );
                }
                final b = bookings[index - 1];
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

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _BookingRow(
                    slot: slot,
                    siteName: slotSiteName(slot),
                    siteHeroUrl: slotSiteHeroUrl(slot),
                    operatorName: operator['name'] as String? ?? 'Operator',
                    operatorLogoUrl: operatorLogoUrl(operator),
                    date: date,
                    status: status,
                    priceLabel: slotPriceLabel(
                      price,
                      b['currency'] as String? ?? 'eur',
                    ),
                    seats: (b['seats'] as num?)?.toInt() ?? 1,
                    bookingRef: _shortRef(b['id']),
                    // `cancel_booking` accepts a confirmed booking too: a free
                    // departure is confirmed the moment it is joined.
                    onCancel: status == 'pending_payment' ||
                            status == 'confirmed'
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
                            '${date != null ? date.formattedDate(languageCode) : tripDate}',
                          )}',
                  ),
                ).enter(context, order: index - 1);
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _cancelBooking(
    BuildContext context,
    WidgetRef ref,
    String bookingId,
  ) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cancel this booking?',
      message: 'Your seat is released. This cannot be undone.',
      confirmLabel: 'Cancel booking',
      destructive: true,
    );
    if (confirmed != true || !context.mounted) return;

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

/// A booking reference read from its id: first two uuid groups, grouped
/// like a printed code ("3F9A-21BC").
String? _shortRef(Object? id) {
  if (id is! String) return null;
  final parts = id.split('-');
  if (parts.length >= 2 && parts[0].length >= 4 && parts[1].length >= 4) {
    return '${parts[0].substring(0, 4)}-${parts[1].substring(0, 4)}';
  }
  return id.length <= 8 ? id : id.substring(0, 8);
}

class _BookingRow extends StatelessWidget {
  const _BookingRow({
    required this.slot,
    required this.siteName,
    this.siteHeroUrl,
    required this.operatorName,
    this.operatorLogoUrl,
    required this.date,
    required this.status,
    required this.priceLabel,
    this.seats = 1,
    this.bookingRef,
    this.onCancel,
    this.onAlbum,
    this.whatsappUrl,
  });

  final Map<String, dynamic> slot;
  final String siteName;
  final String? siteHeroUrl;
  final String operatorName;
  final String? operatorLogoUrl;
  final DateTime? date;
  final String status;
  final String priceLabel;
  final int seats;

  /// Short booking reference in mono, from the booking id.
  final String? bookingRef;
  final VoidCallback? onCancel;
  final VoidCallback? onAlbum;
  final String? whatsappUrl;

  @override
  Widget build(BuildContext context) {
    final (tone, label) = switch (status) {
      'confirmed' => (BadgeTone.ok, 'Confirmed'),
      'pending_payment' => (BadgeTone.warn, 'Pending payment'),
      'cancelled' => (BadgeTone.error, 'Cancelled'),
      'refunded' => (BadgeTone.neutral, 'Refunded'),
      _ => (BadgeTone.neutral, status.replaceAll('_', ' ')),
    };

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (siteHeroUrl != null)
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
                )
              else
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
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: inkOn(context),
                      ),
                    ),
                    const SizedBox(height: 2),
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
                            operatorName,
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
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        AppBadge(label: label, tone: tone),
                        AppBadge(
                          label: seats > 1
                              ? '$priceLabel · ×$seats seats'
                              : priceLabel,
                        ),
                      ],
                    ),
                    if (bookingRef != null && bookingRef!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'REF ${bookingRef!.toUpperCase()}',
                        style: TextStyle(
                          fontFamily: monoFont,
                          fontSize: 10.5,
                          letterSpacing: 0.6,
                          color: ink3On(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (DepartureDetails.has(slot)) ...[
            const SizedBox(height: 10),
            DepartureDetails(slot: slot),
          ],
          if (whatsappUrl != null || onAlbum != null || onCancel != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                if (whatsappUrl != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chat_outlined, size: 20),
                    tooltip: 'Message the center on WhatsApp',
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
                    style: TextButton.styleFrom(
                      foregroundColor: ink2On(context),
                    ),
                    onPressed: onCancel,
                    child: const Text('Cancel'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
