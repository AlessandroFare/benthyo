import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../../core/theme/app_theme.dart';

enum ModerationResult { reported, blocked }

/// Report / block sheet for user-generated content. App Store guideline 1.2
/// needs both reachable from every post, message and profile.
Future<ModerationResult?> showModerationSheet(
  BuildContext context, {
  required WidgetRef ref,
  required String userId,
  String? postId,
}) {
  return showModalBottomSheet<ModerationResult>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Report content'),
            subtitle: const Text('Spam, abuse, nudity or false information'),
            onTap: () async {
              final result = await _report(context, ref, userId, postId);
              if (result != null && ctx.mounted) Navigator.pop(ctx, result);
            },
          ),
          ListTile(
            leading: const Icon(Icons.block_outlined),
            title: const Text('Block this diver'),
            subtitle: const Text('Stops messages both ways and hides their posts'),
            onTap: () async {
              final result = await _block(context, ref, userId);
              if (result != null && ctx.mounted) Navigator.pop(ctx, result);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    ),
  );
}

Future<ModerationResult?> _report(
  BuildContext context,
  WidgetRef ref,
  String userId,
  String? postId,
) async {
  const reasons = <String, String>{
    'spam': 'Spam or advertising',
    'harassment': 'Harassment or hate',
    'nudity': 'Nudity or sexual content',
    'misinformation': 'False information',
    'other': 'Something else',
  };
  final reason = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('Why are you reporting this?'),
      children: [
        for (final entry in reasons.entries)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, entry.key),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(entry.value),
            ),
          ),
      ],
    ),
  );
  if (reason == null) return null;

  final token = ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
  if (token == null) return null;
  final res = await http.post(
    Uri.parse('${ApiConfig.baseUrl}/reports'),
    headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    },
    body: jsonEncode({
      'target_type': postId == null ? 'user' : 'feed_post',
      'target_id': postId ?? userId,
      'reason': reason,
    }),
  );
  if (!context.mounted) return null;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        res.statusCode < 300
            ? 'Report received. We review reports within 24 hours.'
            : 'Could not send the report. Try again.',
      ),
    ),
  );
  return res.statusCode < 300 ? ModerationResult.reported : null;
}

Future<ModerationResult?> _block(
  BuildContext context,
  WidgetRef ref,
  String userId,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Block this diver?'),
      content: const Text(
        'They will not be able to message you, and their posts and messages '
        'will be hidden from your account.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Block'),
        ),
      ],
    ),
  );
  if (confirmed != true) return null;

  final token = ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
  if (token == null) return null;
  final res = await http.post(
    Uri.parse('${ApiConfig.baseUrl}/blocks'),
    headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    },
    body: jsonEncode({'blocked_id': userId}),
  );
  if (!context.mounted) return null;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        res.statusCode < 300
            ? 'Blocked. Their posts and messages are hidden.'
            : 'Could not block this diver. Try again.',
      ),
    ),
  );
  return res.statusCode < 300 ? ModerationResult.blocked : null;
}
