import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/api_config.dart';
import '../../core/phones/phone_input_formatter.dart';
import '../../core/sound/app_sound.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/sound/tap_sound_region.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/geo_utils.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/app_scaffold.dart';
import 'bookings_providers.dart';
import 'slot_rows.dart';

class BookingCreateScreen extends ConsumerStatefulWidget {
  const BookingCreateScreen({super.key, required this.slotId});

  final String slotId;

  @override
  ConsumerState<BookingCreateScreen> createState() =>
      _BookingCreateScreenState();
}

class _BookingCreateScreenState extends ConsumerState<BookingCreateScreen> {
  final _phoneController = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _joined = false;
  int _seats = 1;
  String? _creditId;

  /// The seat can be a fun diver, a Discover Scuba (baptism) or a companion who
  /// stays on the boat. Only the fun diver needs the documents.
  String _participantKind = 'diver';

  /// A paid seat is held, not paid: the API returns a Stripe client secret and
  /// the webhook confirms it, but the app has no card entry yet.
  bool _paymentPending = false;
  String? _bookingId;
  String _paymentMode = 'centre';

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _book() async {
    final token =
        ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
    if (token == null) {
      context.go('/login');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/bookings'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'slot_id': widget.slotId,
          'seats': _seats,
          'participant_kind': _participantKind,
          if (_phoneController.text.trim().isNotEmpty)
            'diver_phone': _phoneController.text.trim(),
          if (_creditId != null) 'credit_id': _creditId,
        }),
      );

      if (res.statusCode >= 400) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        AppSound.play(SoundMoment.error);
        setState(() => _error = body['message'] as String? ?? 'Booking failed');
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final checkoutUrl = data['checkout_url'] as String?;
      final mode = data['payment_mode'] as String? ?? 'centre';
      // The departures list and My bookings cache their rows: drop them so the
      // seat count and the new booking show on return.
      ref.invalidate(availableSlotsProvider);
      ref.invalidate(myBookingsProvider);
      final bookingId = data['booking_id'] as String?;
      AppSound.play(SoundMoment.success);
      setState(() {
        _joined = true;
        // Only an online payment leaves the seat waiting; pay-at-the-centre
        // seats are already confirmed.
        _paymentPending = checkoutUrl != null;
        _bookingId = bookingId;
        _paymentMode = mode;
      });
      if (checkoutUrl != null) {
        await launchUrl(Uri.parse(checkoutUrl), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      AppSound.play(SoundMoment.error);
      setState(() => _error = '$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  /// Coming back from the centre's Stripe page. The redirect proves nothing,
  /// so the API asks Stripe whether the session was paid.
  Future<void> _checkPayment() async {
    final token =
        ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
    if (token == null || _bookingId == null) return;
    setState(() => _loading = true);
    try {
      final res = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/bookings/$_bookingId/verify-payment'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode >= 400) {
        throw Exception('Could not check the payment');
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final paid = body['status'] == 'confirmed';
      if (!paid) {
        throw Exception('Stripe has not received the payment yet');
      }
      ref.invalidate(myBookingsProvider);
      setState(() => _paymentPending = false);
    } catch (e) {
      if (mounted) {
        AppMessenger.error(
        context,
        '$e'.replaceFirst('Exception: ', ''),
      );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _redeemCode() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        title: const Text('Redeem a code'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Package or voucher code',
          ),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Redeem'),
          ),
        ],
      ),
    );
    final trimmed = code?.trim() ?? '';
    if (trimmed.isEmpty) return;
    try {
      final label = await redeemCreditCode(trimmed);
      ref.invalidate(myCreditsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label added to your packages')),
        );
      }
    } catch (error) {
      if (mounted) {
        AppMessenger.error(
          context,
          '$error'.replaceFirst('Bad state: ', ''),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // A seat already held for this departure (from a previous visit or
    // another device) opens straight into the joined state, so the diver
    // cannot book a second seat.
    final alreadyBooked = activeBookedSlotIds(
      ref.watch(myBookingsProvider).valueOrNull ?? const [],
    ).contains(widget.slotId);
    final joined = _joined || alreadyBooked;

    // Usable packages and vouchers; a credit caps the seats at its own dives.
    final credits = [
      for (final c in ref.watch(myCreditsProvider).valueOrNull ??
          const <DiverCredit>[])
        if (c.usable) c,
    ];
    DiverCredit? selectedCredit;
    for (final c in credits) {
      if (c.id == _creditId) selectedCredit = c;
    }
    final maxSeats = selectedCredit == null
        ? 8
        : selectedCredit.divesLeft.clamp(1, 8);
    final seats = _seats.clamp(1, maxSeats);
    final warnings = _participantKind == 'diver'
        ? (ref.watch(slotWarningsProvider(widget.slotId)).valueOrNull ?? const [])
        : const <Map<String, dynamic>>[];

    // The sea on the trip date, when the slot is pinned to a site inside the
    // forecast week. Shown before the seat: a diver about to book wants to
    // know the boat may not go.
    Map<String, dynamic>? slot;
    for (final row in ref.watch(availableSlotsProvider(null)).valueOrNull ??
        const <Map<String, dynamic>>[]) {
      if (row['id'] == widget.slotId) {
        slot = row;
        break;
      }
    }
    final site = slot?['dive_site'] as Map<String, dynamic>?;
    final sitePoint = parseGeography(site?['location']);
    final siteLat = sitePoint?.latitude;
    final siteLng = sitePoint?.longitude;
    final tripDate = DateTime.tryParse(slot?['trip_date'] as String? ?? '');
    final sea = siteLat == null || siteLng == null || tripDate == null
        ? null
        : ref
            .watch(departureSeaProvider(
                DepartureSeaRequest(siteLat, siteLng, tripDate),),)
            .valueOrNull;

    return AppScaffold(
      title: 'Join this dive',
      body: Center(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppSpacing.md).copyWith(
            bottom: BottomPadding.of(context, minimum: AppSpacing.md),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: Icon(
                    !joined
                        ? Icons.scuba_diving_outlined
                        : _paymentPending
                            ? Icons.schedule_outlined
                            : Icons.check,
                    size: 30,
                    color: !joined
                        ? scheme.onSurface
                        : _paymentPending
                            ? scheme.onSurfaceVariant
                            : scheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                !joined
                    ? 'Join this dive?'
                    : _paymentPending
                        ? 'Seat held'
                        : 'You are in',
                style: textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                !joined
                    ? 'A free departure is confirmed straight away. A paid one '
                        'is settled at the centre, or on its card page when it '
                        'takes payment online.'
                    : _paymentPending
                        ? 'Your seat is held while Stripe confirms the payment. '
                            'Come back here and tap Check payment.'
                        : _paymentMode == 'centre'
                            ? 'Your seat is confirmed. Pay the dive centre on '
                                'the day.'
                            : 'Your seat is confirmed. You will find it under '
                                'My bookings.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (!joined && sea?.verdict != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        sea!.verdict == 'good'
                            ? Icons.waves
                            : sea.verdict == 'choppy'
                                ? Icons.water
                                : Icons.thunderstorm_outlined,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Sea on ${tripDate!.formattedWeekdayDate(Localizations.localeOf(context).languageCode)}: '
                          '${sea.verdict == 'good' ? 'calm' : sea.verdict == 'choppy' ? 'choppy' : 'rough'}'
                          '${sea.maxWaveM != null ? ' · waves up to ${sea.maxWaveM!.humanizedCount(decimalDigits: 1)} m' : ''}'
                          '${sea.maxWindKmh != null ? ' · wind ${sea.maxWindKmh!.round()} km/h' : ''}',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (DepartureDetails.has(slot)) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: DepartureDetails(slot: slot!, title: true),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (joined)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_paymentPending) ...[
                      FilledButton(
                        onPressed: _loading ? null : _checkPayment,
                        child: const Text('Check payment'),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    OutlinedButton(
                      onPressed: () => context.go('/bookings'),
                      child: const Text('View my bookings'),
                    ),
                  ],
                )
              else ...[
                Text(
                  'Who is diving?',
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final entry in const {
                      'diver': 'Fun dive',
                      'discover': 'Discover Scuba',
                      'companion': 'Companion',
                    }.entries)
                      SoundToggleRegion(
                        child: ChoiceChip(
                          label: Text(entry.value),
                          selected: _participantKind == entry.key,
                          onSelected: (_) {
                            AppSound.play(SoundMoment.toggle);
                            setState(() => _participantKind = entry.key);
                          },
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                // Seats: book the buddy pair or the family on one departure.
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.groups_outlined, size: 20),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text('Seats', style: textTheme.titleSmall),
                      ),
                      IconButton(
                        onPressed: seats > 1
                            ? () => setState(() => _seats = seats - 1)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                        tooltip: 'One fewer seat',
                      ),
                      Text('$seats', style: textTheme.titleMedium),
                      IconButton(
                        onPressed: seats < maxSeats
                            ? () => setState(() => _seats = seats + 1)
                            : null,
                        icon: const Icon(Icons.add_circle_outline),
                        tooltip: 'One more seat',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (credits.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: selectedCredit?.id,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Pay with a package or voucher',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No — settle with the centre'),
                      ),
                      for (final c in credits)
                        DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text(
                            '${c.label} · ${c.divesLeft.humanizedCount()} left',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() {
                      _creditId = value;
                      var cap = 8;
                      for (final c in credits) {
                        if (c.id == value) cap = c.divesLeft.clamp(1, 8);
                      }
                      if (_seats > cap) _seats = cap;
                    }),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _redeemCode,
                    icon: const Icon(
                      Icons.confirmation_number_outlined,
                      size: 18,
                    ),
                    label: const Text('Redeem a package or voucher code'),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm + 2),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(
                        color: scheme.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      _error!,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onErrorContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (warnings.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm + 2),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: scheme.outline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.fact_check_outlined,
                              size: 18,
                              color: scheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'Before you dive',
                              style: textTheme.titleSmall?.copyWith(
                                color: scheme.onSecondaryContainer,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        for (final warning in warnings)
                          Text(
                            '• ${warning['message'] ?? _warningFallback(warning['code'])}',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'The centre will check the originals at the boat. '
                          'You can update these in Settings.',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                const SizedBox(height: AppSpacing.md),
                // The centre's WhatsApp link needs a number; it is optional and
                // only used to reach the diver about the trip.
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  inputFormatters: const [PhoneInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Mobile for the centre (optional)',
                    helperText: 'So the centre can reach you if the boat changes.',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: _loading ? null : _book,
                  child: _loading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.onTertiary,
                          ),
                        )
                      : const Text('Confirm booking'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}


/// Human copy for a readiness warning when the server omits its message.
String _warningFallback(Object? code) {
  switch (code) {
    case 'nitrox':
      return 'Nitrox certification is not on file.';
    case 'insurance':
      return 'Dive insurance is missing or expired.';
    case 'medical':
      return 'Medical statement is missing or older than 12 months.';
    case 'certification':
      return 'Your certification is below what this site requires.';
    case 'rusty':
      return 'No logged dive in the last 180 days.';
    default:
      return 'One requirement needs checking.';
  }
}
