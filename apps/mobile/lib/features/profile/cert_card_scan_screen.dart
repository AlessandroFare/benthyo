import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../core/config/api_config.dart';
import '../../core/sound/app_sound.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';

/// Reads a certification card without an on-device OCR model: the diver uses
/// the phone's camera app (Live Text on iPhone, Google Lens on Android) and
/// pastes the text here, or types the details by hand. The API parses the
/// text into fields, which stay editable before saving.
class CertCardScanScreen extends ConsumerStatefulWidget {
  const CertCardScanScreen({super.key});

  @override
  ConsumerState<CertCardScanScreen> createState() => _CertCardScanScreenState();
}

class _CertCardScanScreenState extends ConsumerState<CertCardScanScreen> {
  static const _agencies = ['PADI', 'SSI', 'RAID', 'CMAS', 'SDI', 'Other'];
  static const _levels = [
    'Open Water',
    'Advanced Open Water',
    'Rescue Diver',
    'Divemaster',
    'Instructor',
  ];

  final _textController = TextEditingController();
  final _numberController = TextEditingController();
  final _instructorController = TextEditingController();
  String? _agency;
  String? _level;
  DateTime? _expiry;
  bool _loading = false;

  @override
  void dispose() {
    _textController.dispose();
    _numberController.dispose();
    _instructorController.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String? _token() =>
      ref.read(supabaseClientProvider).auth.currentSession?.accessToken;

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) {
      _snack('Nothing to paste: copy the card text first.');
      return;
    }
    _textController.text = text;
  }

  /// The parser maps short labels to full ones, so a parsed card selects the
  /// same dropdown entry a diver would pick by hand.
  String? _normalizeLevel(String? raw) => switch (raw) {
        'OW' => 'Open Water',
        'AOW' => 'Advanced Open Water',
        'Rescue' => 'Rescue Diver',
        _ => _levels.contains(raw) ? raw : null,
      };

  Future<void> _parse() async {
    final raw = _textController.text.trim();
    if (raw.length < 10) {
      _snack('Paste the card text first (at least a few words).');
      return;
    }
    final token = _token();
    if (token == null) {
      _snack('Sign in to read the card.');
      return;
    }
    setState(() => _loading = true);
    try {
      final res = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/cert-cards/parse'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'raw_text': raw}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        _snack(
          'Could not read the text (${res.statusCode}). '
          'Fill the fields by hand.',
        );
        return;
      }
      final parsed = jsonDecode(res.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        final agency = parsed['agency'] as String?;
        _agency = _agencies.contains(agency) ? agency : null;
        _level = _normalizeLevel(parsed['cert_level'] as String?);
        _numberController.text = parsed['cert_number'] as String? ?? '';
        _instructorController.text = parsed['instructor_name'] as String? ?? '';
        _expiry = DateTime.tryParse(parsed['expiry_date'] as String? ?? '');
      });
      _snack('Fields filled. Check them before saving.');
    } catch (_) {
      _snack("Couldn't reach the server. Check your connection.");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The API requires the raw text, so when a diver only fills the fields we
  /// compose a readable line from them instead of blocking the save.
  String _rawText() {
    final typed = _textController.text.trim();
    if (typed.length >= 10) return typed;
    return [
      if (_agency != null) _agency!,
      if (_level != null) _level!,
      if (_numberController.text.trim().isNotEmpty)
        'Cert No: ${_numberController.text.trim()}',
      if (_instructorController.text.trim().isNotEmpty)
        'Instructor: ${_instructorController.text.trim()}',
      if (_expiry != null)
        'Expiry: ${DateFormat('yyyy-MM-dd').format(_expiry!)}',
    ].join(' ');
  }

  Future<void> _save() async {
    final raw = _rawText();
    if (raw.length < 10) {
      _snack('Add the card text or at least the certification details.');
      return;
    }
    final token = _token();
    if (token == null) {
      _snack('Sign in to save the certification.');
      return;
    }
    setState(() => _loading = true);
    try {
      final res = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/cert-cards'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'raw_text': raw,
          if (_agency != null) 'agency': _agency,
          if (_level != null) 'cert_level': _level,
          if (_numberController.text.trim().isNotEmpty)
            'cert_number': _numberController.text.trim(),
          if (_instructorController.text.trim().isNotEmpty)
            'instructor_name': _instructorController.text.trim(),
          if (_expiry != null)
            'expiry_date': DateFormat('yyyy-MM-dd').format(_expiry!),
        }),
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        if (!mounted) return;
        _snack('Certification saved');
        AppSound.play(SoundMoment.success);
        Navigator.pop(context);
      } else {
        _snack('Could not save the certification (${res.statusCode}).');
      }
    } catch (_) {
      _snack("Couldn't reach the server. Check your connection.");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickExpiry() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _expiry = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 12,
          16,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          PageHeader(
            kicker: 'Certification',
            title: 'Scan cert card',
            onBack: () => context.canPop()
                ? context.pop()
                : context.go('/certifications'),
          ).enter(context),
          const SizedBox(height: 16),
          Text(
            'This app does not scan the card with the camera. Open your '
            'camera app on the card (Live Text on iPhone, Google Lens on '
            'Android), copy the text and paste it here: the fields are read '
            'for you. You can also skip the text and type the details.',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              height: 1.45,
              color: ink2On(context),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _textController,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Card text (optional)',
              hintText: 'PADI Open Water Diver\nCert No: 12345678',
              alignLabelWithHint: true,
              suffixIcon: IconButton(
                tooltip: 'Paste from clipboard',
                icon: const Icon(Icons.content_paste),
                onPressed: _paste,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppGhostButton(
                  label: 'Paste',
                  icon: Icons.content_paste,
                  onTap: _paste,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppGhostButton(
                  label: 'Read fields',
                  icon: Icons.auto_fix_high,
                  onTap: _loading ? null : _parse,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const SectionTitle('Certification details'),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _agency,
            decoration: const InputDecoration(labelText: 'Agency'),
            items: [
              for (final agency in _agencies)
                DropdownMenuItem(value: agency, child: Text(agency)),
            ],
            onChanged: (v) => setState(() => _agency = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _level,
            decoration: const InputDecoration(labelText: 'Level'),
            items: [
              for (final level in _levels)
                DropdownMenuItem(value: level, child: Text(level)),
            ],
            onChanged: (v) => setState(() => _level = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _numberController,
            decoration: const InputDecoration(labelText: 'Cert number'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _instructorController,
            decoration: const InputDecoration(labelText: 'Instructor'),
          ),
          const SizedBox(height: 12),
          AppField(
            label: 'Expiry date',
            value: _expiry == null
                ? 'Optional'
                : MaterialLocalizations.of(context).formatMediumDate(_expiry!),
            icon: Icons.event_outlined,
            onTap: _pickExpiry,
            chevron: false,
          ),
          const SizedBox(height: 20),
          AppCta(
            label: 'Save to profile',
            deep: true,
            enabled: !_loading,
            onTap: _save,
            child: _loading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
