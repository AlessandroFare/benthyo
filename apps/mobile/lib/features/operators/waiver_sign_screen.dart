import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/sound/app_sound.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';

class WaiverSignScreen extends ConsumerStatefulWidget {
  const WaiverSignScreen({super.key, required this.operatorSlug});

  final String operatorSlug;

  @override
  ConsumerState<WaiverSignScreen> createState() => _WaiverSignScreenState();
}

class _WaiverSignScreenState extends ConsumerState<WaiverSignScreen> {
  final _nameController = TextEditingController();
  bool _agreed = false;
  bool _loading = true;
  bool _signing = false;
  String? _error;
  Map<String, dynamic>? _waiver;
  Map<String, dynamic>? _operator;

  @override
  void initState() {
    super.initState();
    _loadWaiver();
  }

  Future<void> _loadWaiver() async {
    const apiBase = ApiConfig.baseUrl;
    try {
      final res = await http.get(
        Uri.parse('$apiBase/waivers/operator/${widget.operatorSlug}'),
      );
      if (res.statusCode >= 400) {
        setState(() => _error = 'Waiver not available');
      } else {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final data = (body['data'] as Map<String, dynamic>?) ?? body;
        setState(() {
          _operator = (data['operator'] as Map<String, dynamic>?) ;
          _waiver = (data['waiver'] as Map<String, dynamic>?) ;
        });
      }
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _sign() async {
    final waiverId = _waiver?['id'] as String?;
    final token = ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
    if (waiverId == null || token == null) {
      setState(() => _error = 'Sign in to complete the waiver');
      return;
    }

    setState(() {
      _signing = true;
      _error = null;
    });

    const apiBase = ApiConfig.baseUrl;

    try {
      final res = await http.post(
        Uri.parse('$apiBase/waivers/sign'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'waiver_id': waiverId,
          'signer_name': _nameController.text.trim(),
        }),
      );
      if (res.statusCode >= 400) {
        setState(() => _error = 'Could not sign waiver');
      } else if (mounted) {
        AppSound.play(SoundMoment.success);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Waiver signed successfully')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _signing = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _waiver == null
              ? Center(child: Text(_error ?? 'No active waiver'))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.fromLTRB(
                          16,
                          MediaQuery.paddingOf(context).top + 10,
                          16,
                          16,
                        ),
                        children: [
                          Row(
                            children: [
                              AppIconButton(
                                icon: Icons.arrow_back,
                                tooltip: 'Back',
                                onTap: () => Navigator.pop(context),
                              ),
                              const SizedBox(width: 12),
                              Kicker(
                                'Digital waiver',
                                color: kickerOn(context),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Text(
                            _waiver!['title'] as String? ?? 'Liability waiver',
                            style: TextStyle(
                              fontFamily: 'Barlow Condensed',
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              height: 1.02,
                              color: inkOn(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _operator?['name'] as String? ??
                                widget.operatorSlug,
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontSize: 13,
                              color: ink2On(context),
                            ),
                          ),
                          const SizedBox(height: 16),
                          AppCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.description_outlined,
                                      size: 21,
                                      color: kickerOn(context),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Standard recreational diving release',
                                        style: TextStyle(
                                          fontFamily: 'Barlow',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: inkOn(context),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _waiver!['body'] as String? ?? '',
                                  style: TextStyle(
                                    fontFamily: 'Barlow',
                                    fontSize: 13.5,
                                    height: 1.55,
                                    color: ink2On(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Full legal name',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                          ),
                          const SizedBox(height: 12),
                          AppCard(
                            padding: const EdgeInsets.all(14),
                            onTap: () {
                              AppSound.play(SoundMoment.toggle);
                              setState(() => _agreed = !_agreed);
                            },
                            child: Row(
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: _agreed
                                        ? AppColors.deep
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    border: _agreed
                                        ? null
                                        : Border.all(
                                            color: ruleOn(context),
                                            width: 1.5,
                                          ),
                                  ),
                                  child: _agreed
                                      ? const Icon(
                                          Icons.check,
                                          size: 16,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'I have read and agree to this waiver',
                                    style: TextStyle(
                                      fontFamily: 'Barlow',
                                      fontSize: 15,
                                      color: inkOn(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _error!,
                              style: TextStyle(
                                fontFamily: 'Barlow',
                                fontSize: 13,
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                        child: AppCta(
                          label: 'Sign waiver',
                          icon: Icons.check,
                          enabled: _agreed && !_signing,
                          onTap: () {
                            if (_nameController.text.trim().length < 2) {
                              setState(
                                () => _error = 'Enter your full name',
                              );
                              return;
                            }
                            _sign();
                          },
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
