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
        body: jsonEncode({'slot_id': widget.slotId}),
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
