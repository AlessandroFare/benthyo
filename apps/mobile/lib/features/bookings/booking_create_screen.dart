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
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/geo_utils.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/ui_kit.dart';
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

  /// A paid seat is held, not paid: the API returns a payment client secret
  /// and the webhook confirms it, but the app has no card entry yet.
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
        await launchUrl(
          Uri.parse(checkoutUrl),
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      AppSound.play(SoundMoment.error);
      setState(() => _error = '$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  /// Coming back from the centre's payment page. The redirect proves nothing,
  /// so the API asks the payment provider whether the session was paid.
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
        throw Exception('The payment has not been confirmed yet');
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
    // A seat already held for this departure (from a previous visit or
    // another device) opens straight into the joined state, so the diver
    // cannot book a second seat.
    final alreadyBooked = activeBookedSlotIds(
      ref.watch(myBookingsProvider).valueOrNull ?? const [],
    ).contains(widget.slotId);
    final joined = _joined || alreadyBooked;

    // Usable packages and vouchers; a credit caps the seats at its own dives.
    final credits = [
      for (final c
          in ref.watch(myCreditsProvider).valueOrNull ?? const <DiverCredit>[])
        if (c.usable) c,
    ];
    DiverCredit? selectedCredit;
    for (final c in credits) {
      if (c.id == _creditId) selectedCredit = c;
    }
    final maxSeats =
        selectedCredit == null ? 8 : selectedCredit.divesLeft.clamp(1, 8);
    final seats = _seats.clamp(1, maxSeats);
    final warnings = _participantKind == 'diver'
        ? (ref.watch(slotWarningsProvider(widget.slotId)).valueOrNull ??
            const [])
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
            .watch(
              departureSeaProvider(
                DepartureSeaRequest(siteLat, siteLng, tripDate),
              ),
            )
            .valueOrNull;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              0,
            ),
            child: PageHeader(
              kicker: 'Departure',
              title: !joined
                  ? 'Join this dive'
                  : _paymentPending
                      ? 'Seat held'
                      : 'Seat confirmed',
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/trips'),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                16,
                18,
                16,
                BottomPadding.of(context, minimum: AppSpacing.xl),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: !joined
                            ? AppColors.water
                            : _paymentPending
                                ? AppColors.warnBg
                                : AppColors.okBg,
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                      ),
                      child: Icon(
                        !joined
                            ? Icons.scuba_diving_outlined
                            : _paymentPending
                                ? Icons.schedule_outlined
                                : Icons.check,
                        size: 34,
                        color: !joined
                            ? AppColors.deep
                            : _paymentPending
                                ? AppColors.warn
                                : AppColors.ok,
                      ),
                    ),
                  ).enter(context),
                  const SizedBox(height: 18),
                  Text(
                    !joined
                        ? 'A free departure is confirmed straight away. A paid '
                            'one is settled at the centre, or on its card page '
                            'when it takes payment online.'
                        : _paymentPending
                            ? 'Your seat is held while the payment is '
                                'confirmed. Come back here and tap Check payment.'
                            : _paymentMode == 'centre'
                                ? 'Your seat is confirmed. Pay the dive centre '
                                    'on the day.'
                                : 'Your seat is confirmed. You will find it '
                                    'under My bookings.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: ink2On(context),
                    ),
                  ).enter(context, order: 1),
                  const SizedBox(height: 22),
                  if (!joined && sea?.verdict != null) ...[
                    AppCard(
                      color: insetOn(context),
                      child: Row(
                        children: [
                          Icon(
                            sea!.verdict == 'good'
                                ? Icons.waves
                                : sea.verdict == 'choppy'
                                    ? Icons.water
                                    : Icons.thunderstorm_outlined,
                            size: 20,
                            color: AppColors.deep,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Sea on ${tripDate!.formattedWeekdayDate(Localizations.localeOf(context).languageCode)}: '
                              '${sea.verdict == 'good' ? 'calm' : sea.verdict == 'choppy' ? 'choppy' : 'rough'}'
                              '${sea.maxWaveM != null ? ' · waves up to ${sea.maxWaveM!.humanizedCount(decimalDigits: 1)} m' : ''}'
                              '${sea.maxWindKmh != null ? ' · wind ${sea.maxWindKmh!.round()} km/h' : ''}',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                color: inkOn(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (DepartureDetails.has(slot)) ...[
                    AppCard(
                      color: insetOn(context),
                      child: DepartureDetails(slot: slot!, title: true),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (joined) ...[
                    if (_paymentPending) ...[
                      AppCta(
                        label: 'Check payment',
                        deep: true,
                        enabled: !_loading,
                        onTap: _checkPayment,
                      ),
                      const SizedBox(height: 10),
                    ],
                    AppGhostButton(
                      label: 'View my bookings',
                      icon: Icons.event_available_outlined,
                      onTap: () => context.go('/bookings'),
                    ),
                  ] else ...[
                    const SectionTitle('Who is diving?'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in const {
                          'diver': 'Fun dive',
                          'discover': 'Discover Scuba',
                          'companion': 'Companion',
                        }.entries)
                          // AppChip's GestureDetector carries no button
                          // role or selected state (core debt, 03-sealife):
                          // expose both here, where the choice is made.
                          Semantics(
                            button: true,
                            selected: _participantKind == entry.key,
                            label: entry.value,
                            excludeSemantics: true,
                            onTap: () {
                              AppSound.play(SoundMoment.toggle);
                              setState(() => _participantKind = entry.key);
                            },
                            child: AppChip(
                              label: entry.value,
                              selected: _participantKind == entry.key,
                              onTap: () {
                                AppSound.play(SoundMoment.toggle);
                                setState(() => _participantKind = entry.key);
                              },
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Seats: book the buddy pair or the family on one departure.
                    AppCard(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.groups_outlined,
                            size: 20,
                            color: AppColors.deep,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Seats',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: inkOn(context),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: seats > 1
                                ? () => setState(() => _seats = seats - 1)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                            tooltip: 'One fewer seat',
                          ),
                          Text(
                            '$seats',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: inkOn(context),
                            ),
                          ),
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
                    const SizedBox(height: 12),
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
                      const SizedBox(height: 10),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _redeemCode,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.deep,
                        ),
                        icon: const Icon(
                          Icons.confirmation_number_outlined,
                          size: 18,
                        ),
                        label: const Text('Redeem a package or voucher code'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (_error != null) ...[
                      AppCard(
                        color: AppColors.errBg,
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: AppColors.err,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (warnings.isNotEmpty) ...[
                      AppCard(
                        color: AppColors.warnBg,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.fact_check_outlined,
                                  size: 18,
                                  color: AppColors.warn,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Before you dive',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: inkOn(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            for (final warning in warnings)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  '• ${warning['message'] ?? _warningFallback(warning['code'])}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.4,
                                    color: AppColors.warn,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 4),
                            Text(
                              'The centre will check the originals at the boat. '
                              'You can update these in Settings.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: AppColors.warn.withValues(alpha: 0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    // The centre's WhatsApp link needs a number; it is optional
                    // and only used to reach the diver about the trip.
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      inputFormatters: const [PhoneInputFormatter()],
                      decoration: const InputDecoration(
                        labelText: 'Mobile for the centre (optional)',
                        helperText:
                            'So the centre can reach you if the boat changes.',
                      ),
                    ),
                    const SizedBox(height: 22),
                    // Price before confirming (Wise transparency pattern):
                    // the slot's real price_cents × seats, nothing else —
                    // the payload carries no fee/tax fields to break down.
                    _BookingPriceCard(
                      slot: slot,
                      seats: seats,
                      useCredit: _creditId != null,
                    ),
                    AppCta(
                      enabled: !_loading,
                      onTap: _book,
                      label: _loading ? null : 'Confirm booking',
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.onSignal,
                              ),
                            )
                          : null,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The reservation-card price block: per-seat price in evidence, and the
/// seats total when it differs. Hidden when the slot row has not loaded or
/// a package/voucher covers the seats (a money total would then mislead).
class _BookingPriceCard extends StatelessWidget {
  const _BookingPriceCard({
    required this.slot,
    required this.seats,
    required this.useCredit,
  });

  final Map<String, dynamic>? slot;
  final int seats;
  final bool useCredit;

  @override
  Widget build(BuildContext context) {
    final row = slot;
    if (row == null || useCredit) return const SizedBox.shrink();
    final cents = (row['price_cents'] as num?)?.toInt() ?? 0;
    final currency = row['currency'] as String? ?? 'eur';
    final showTotal = seats > 1 && cents > 0;

    Widget line(String label, String value) => Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: ink2On(context)),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: inkOn(context),
              ),
            ),
          ],
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        color: insetOn(context),
        child: Column(
          children: [
            line('Price per seat', slotPriceLabel(cents, currency)),
            if (showTotal) ...[
              const SizedBox(height: 8),
              line(
                'Total for $seats seats',
                slotPriceLabel(cents * seats, currency),
              ),
            ],
          ],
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
