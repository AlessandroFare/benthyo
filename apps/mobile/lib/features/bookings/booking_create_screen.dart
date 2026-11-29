import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import 'bookings_providers.dart';

class BookingCreateScreen extends ConsumerStatefulWidget {
  const BookingCreateScreen({super.key, required this.slotId});

  final String slotId;

  @override
  ConsumerState<BookingCreateScreen> createState() =>
      _BookingCreateScreenState();
}

class _BookingCreateScreenState extends ConsumerState<BookingCreateScreen> {
  bool _loading = false;
  String? _error;
  bool _joined = false;
  int _seats = 1;
  String? _creditId;

  /// A paid seat is held, not paid: the API returns a Stripe client secret and
  /// the webhook confirms it, but the app has no card entry yet.
  bool _paymentPending = false;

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
          if (_creditId != null) 'credit_id': _creditId,
        }),
      );

      if (res.statusCode >= 400) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        setState(() => _error = body['message'] as String? ?? 'Booking failed');
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final stripe = data['stripe'] as Map<String, dynamic>?;
      // The departures list and My bookings cache their rows: drop them so the
      // seat count and the new booking show on return.
      ref.invalidate(availableSlotsProvider);
      ref.invalidate(myBookingsProvider);
      setState(() {
        _joined = true;
        _paymentPending = stripe?['client_secret'] != null;
      });
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _redeemCode() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error'.replaceFirst('Bad state: ', ''))),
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

    return AppScaffold(
      title: 'Join this dive',
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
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
                    ? 'Your seat is reserved. A free departure is confirmed '
                        'straight away; a paid one stays held until you settle '
                        'it with the centre.'
                    : _paymentPending
                        ? 'Your seat is held. Payment is settled with the '
                            'dive centre — taking a card in the app is not '
                            'available yet.'
                        : 'Your seat is confirmed. You will find it under '
                            'My bookings.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (joined)
                FilledButton(
                  onPressed: () => context.go('/bookings'),
                  child: const Text('View my bookings'),
                )
              else ...[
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
                            '${c.label} · ${c.divesLeft} left',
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
