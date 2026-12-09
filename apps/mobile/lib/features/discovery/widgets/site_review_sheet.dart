import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/sound/app_sound.dart';
import '../../../core/settings/units.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_messenger.dart';
import '../../../core/widgets/spring_sheet.dart';

Future<void> submitSiteReview({
  required WidgetRef ref,
  required String siteId,
  required int rating,
  String? body,
  double? visibilityM,
}) async {
  final token = ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
  if (token == null) throw Exception('Sign in to submit a review');

  final res = await http.post(
    Uri.parse('${ApiConfig.baseUrl}/reviews'),
    headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    },
    body: jsonEncode({
      'dive_site_id': siteId,
      'rating': rating,
      if (body != null && body.isNotEmpty) 'body': body,
      if (visibilityM != null) 'visibility_m': visibilityM,
    }),
  );
  if (res.statusCode < 200 || res.statusCode >= 300) {
    final detail = res.body.isNotEmpty ? ': ${res.body}' : '';
    throw Exception('Failed to submit review ($res.statusCode$detail)');
  }
}

Future<void> showSiteReviewSheet(
  BuildContext context,
  WidgetRef ref,
  String siteId,
) async {
  // Reviews are written, so a signed-out visitor signs in first and comes
  // back to this site rather than filling a form that cannot be sent.
  if (ref.read(currentUserProvider) == null) {
    await context.push(
      '/login?next=${Uri.encodeComponent('/dive-sites/$siteId')}',
    );
    return;
  }

  var rating = 4;
  final bodyController = TextEditingController();
  final visController = TextEditingController();
  final units = ref.read(unitsProvider);
  final scheme = Theme.of(context).colorScheme;

  await showSpringBottomSheet<void>(
    context: context,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.sm,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
      ),
      child: StatefulBuilder(
        builder: (ctx, setState) {
          final textTheme = Theme.of(ctx).textTheme;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Review this site', style: textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'How was it? 1 rough · 5 excellent',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final selected = i < rating;
                  return GestureDetector(
                    onTap: () => setState(() => rating = i + 1),
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: selected ? scheme.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: selected ? scheme.primary : scheme.outline,
                        ),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: textTheme.labelMedium?.copyWith(
                          color: selected
                              ? scheme.onPrimary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: visController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Visibility (${units.depthUnit}, optional)',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bodyController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Conditions, entry, hazards…',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () async {
                  final rawVis = double.tryParse(visController.text);
                  try {
                    await submitSiteReview(
                      ref: ref,
                      siteId: siteId,
                      rating: rating,
                      body: bodyController.text,
                      visibilityM: rawVis == null
                          ? null
                          : units.depthFromDisplay(rawVis),
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      AppSound.play(SoundMoment.success);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Review submitted')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      AppMessenger.error(
                        context,
                        "Couldn't submit the review. Try again.",
                      );
                    }
                  }
                },
                child: const Text('Submit review'),
              ),
            ],
          );
        },
      ),
    ),
  );
}
