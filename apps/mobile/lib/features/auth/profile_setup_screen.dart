import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';
import 'auth_messages.dart';
import 'auth_providers.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();
  CertLevel _level = CertLevel.none;
  CertAgency _agency = CertAgency.padi;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final profile = await ref.read(userProfileProvider.future);
        if (profile != null && mounted && _usernameController.text.isEmpty) {
          _usernameController.text = profile.username;
        }
      } catch (_) {
        // Offline or profile missing: leave the field empty.
      }
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).updateProfile(
            userId: user.id,
            username: _usernameController.text.trim(),
            bio: _bioController.text.trim().isEmpty
                ? null
                : _bioController.text.trim(),
            certificationLevel: _level.dbValue,
            certificationAgency:
                _level == CertLevel.none ? 'none' : _agency.dbValue,
          );
      ref.invalidate(userProfileProvider);
      if (!mounted) return;
      context.go('/map');
    } catch (e) {
      setState(() => _error = friendlyAuthMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.paddingOf(context).top + 16,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(
                kicker: 'Your profile',
                title: 'Tell us about your diving',
              ).enter(context),
              const SizedBox(height: 22),
              TextFormField(
                controller: _usernameController,
                autofillHints: const [AutofillHints.username],
                autocorrect: false,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(labelText: 'Username'),
                validator: (v) {
                  if (v == null || v.length < 3) return 'Min 3 characters';
                  if (v.startsWith('user_')) return 'Choose a custom username';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _bioController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Bio (optional)'),
              ),
              const SizedBox(height: AppSpacing.md),
              const SectionTitle('Certification level'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final level in CertLevel.values)
                    AppChip(
                      label: level.label,
                      selected: _level == level,
                      onTap: () => setState(() => _level = level),
                    ),
                ],
              ),
              if (_level != CertLevel.none) ...[
                const SizedBox(height: 18),
                const SectionTitle('Agency'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final agency in CertAgency.values)
                      if (agency != CertAgency.none)
                        AppChip(
                          label: agency.dbValue,
                          selected: _agency == agency,
                          onTap: () => setState(() => _agency = agency),
                        ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  color: AppColors.errBg,
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 13,
                      color: AppColors.err,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppCta(
                enabled: !_loading,
                onTap: _submit,
                label: _loading ? null : 'Continue',
                child: _loading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onSignal,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
