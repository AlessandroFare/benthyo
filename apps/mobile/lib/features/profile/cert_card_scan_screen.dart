import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';

class CertCardScanScreen extends ConsumerStatefulWidget {
  const CertCardScanScreen({super.key});

  @override
  ConsumerState<CertCardScanScreen> createState() => _CertCardScanScreenState();
}

class _CertCardScanScreenState extends ConsumerState<CertCardScanScreen> {
  final _textController = TextEditingController();
  Map<String, dynamic>? _parsed;
  bool _loading = false;

  Future<void> _parse() async {
    final token =
        ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
    if (token == null) return;

    setState(() => _loading = true);
    try {
      final res = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/cert-cards/parse'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'raw_text': _textController.text}),
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        setState(() => _parsed = jsonDecode(res.body) as Map<String, dynamic>);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final token =
        ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
    if (token == null) return;

    setState(() => _loading = true);
    try {
      final res = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/cert-cards'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'raw_text': _textController.text}),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.statusCode >= 200 && res.statusCode < 300
                  ? 'Certification saved'
                  : 'Could not save certification',
            ),
          ),
        );
        if (res.statusCode >= 200 && res.statusCode < 300) {
          Navigator.pop(context);
        }
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final parsed = _parsed;

    return AppScaffold(
      title: 'Scan cert card',
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(
            'CARD DETAILS',
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Paste OCR text from your PADI/SSI card photo, or type the '
            'certification details exactly as printed.',
            style: textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _textController,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Card text',
              hintText: 'PADI Open Water Diver\nCert No: 12345678',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (parsed == null)
            FilledButton(
              onPressed: _loading ? null : _parse,
              child: const Text('Parse fields'),
            )
          else
            OutlinedButton(
              onPressed: _loading ? null : _parse,
              child: const Text('Re-parse'),
            ),
          if (parsed != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'PARSED FIELDS',
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: scheme.outline),
              ),
              child: Column(
                children: [
                  _ParsedRow(
                    label: 'Agency',
                    value: parsed['agency'] as String? ?? '—',
                  ),
                  Divider(height: 1, color: scheme.outlineVariant),
                  _ParsedRow(
                    label: 'Level',
                    value: parsed['cert_level'] as String? ?? '—',
                  ),
                  Divider(height: 1, color: scheme.outlineVariant),
                  _ParsedRow(
                    label: 'Number',
                    value: parsed['cert_number'] as String? ?? '—',
                  ),
                  Divider(height: 1, color: scheme.outlineVariant),
                  _ParsedRow(
                    label: 'Instructor',
                    value: parsed['instructor_name'] as String? ?? '—',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _loading ? null : _save,
              child: const Text('Save to profile'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ParsedRow extends StatelessWidget {
  const _ParsedRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 4,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label.toUpperCase(),
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 0.6,
              ),
            ),
          ),
          Expanded(child: Text(value, style: textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
