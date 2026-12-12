import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
import '../auth/auth_providers.dart';
import '../uploads/uploads_repository.dart';

/// Edit the signed-in diver's public face: photo, name, handle, bio.
/// Writes go straight to the `users` row (the same owner update the
/// settings switches use); certification and counters stay server-owned.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();

  bool _loaded = false;
  bool _loadFailed = false;
  bool _saving = false;
  String? _initialAvatarUrl;
  Uint8List? _avatarBytes;
  String? _avatarContentType;
  bool _removeAvatar = false;

  @override
  void initState() {
    super.initState();
    _seed();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _seed() async {
    try {
      final profile = await ref.read(userProfileProvider.future);
      if (!mounted) return;
      if (profile == null) {
        setState(() => _loadFailed = true);
        return;
      }
      setState(() {
        _loaded = true;
        _loadFailed = false;
        _initialAvatarUrl = profile.avatarUrl;
        _nameController.text = profile.fullName ?? '';
        _usernameController.text = profile.username;
        _bioController.text = profile.bio ?? '';
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      // Avatars render at most 96px; upload a small copy, not the original.
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 80,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _avatarBytes = bytes;
      _avatarContentType = picked.mimeType ?? 'image/jpeg';
      _removeAvatar = false;
    });
  }

  bool get _hasPhoto =>
      _avatarBytes != null || (_initialAvatarUrl != null && !_removeAvatar);

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final client = ref.read(supabaseClientProvider);
      final me = client.auth.currentUser?.id;
      if (me == null) {
        throw StateError('no session');
      }
      final username = _usernameController.text.trim();
      // Friendly pre-check; the unique index is the backstop below.
      final clash = await client
          .from('users')
          .select('id')
          .eq('username', username)
          .neq('id', me)
          .maybeSingle();
      if (clash != null) {
        if (mounted) {
          AppMessenger.error(context, 'That username is taken.');
        }
        return;
      }

      var avatarUrl = _removeAvatar ? null : _initialAvatarUrl;
      if (_avatarBytes != null) {
        avatarUrl = await ref.read(uploadsRepositoryProvider).uploadBytes(
              bytes: _avatarBytes!,
              contentType: _avatarContentType ?? 'image/jpeg',
              folder: 'avatars',
            );
      }
      final name = _nameController.text.trim();
      final bio = _bioController.text.trim();
      await client.from('users').update({
        'full_name': name.isEmpty ? null : name,
        'username': username,
        'bio': bio.isEmpty ? null : bio,
        'avatar_url': avatarUrl,
      }).eq('id', me);

      ref.invalidate(userProfileProvider);
      if (mounted) {
        AppMessenger.success(context, 'Profile saved');
        context.pop();
      }
    } on PostgrestException catch (e) {
      if (mounted) {
        AppMessenger.error(
          context,
          e.code == '23505'
              ? 'That username is taken.'
              : "Couldn't save. Check your connection and try again.",
        );
      }
    } catch (_) {
      if (mounted) {
        AppMessenger.error(
          context,
          "Couldn't save. Check your connection and try again.",
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Initials from the seeded controllers (name, else handle), shown when
  /// there is no photo or the photo fails to load.
  String get _initials {
    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      return name
          .split(RegExp(r'\s+'))
          .take(2)
          .map((p) => p[0])
          .join()
          .toUpperCase();
    }
    final handle = _usernameController.text.trim();
    return handle.isEmpty ? '' : handle[0].toUpperCase();
  }

  Widget _initialsPlate() {
    final initials = _initials;
    return Container(
      width: 96,
      height: 96,
      color: insetOn(context),
      child: Center(
        child: initials.isEmpty
            ? const Icon(
                Icons.person_outline,
                size: 40,
                color: AppColors.deep,
              )
            : Text(
                initials,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
      ),
    );
  }

  Widget _avatarPreview() {
    final Widget child;
    if (_avatarBytes != null) {
      child = Image.memory(
        _avatarBytes!,
        width: 96,
        height: 96,
        fit: BoxFit.cover,
      );
    } else if (_initialAvatarUrl != null && !_removeAvatar) {
      // Same initials fallback as the profile header, also on network error
      // (AppNetworkImage's default error is a broken-image glyph).
      child = CachedNetworkImage(
        imageUrl: _initialAvatarUrl!,
        width: 96,
        height: 96,
        fit: BoxFit.cover,
        placeholder: (_, __) => _initialsPlate(),
        errorWidget: (_, __, ___) => _initialsPlate(),
      );
    } else {
      child = _initialsPlate();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: child,
    );
  }

  /// Typed loading form at the loaded sizes, instead of a bare spinner.
  Widget _loadingSkeleton() {
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 12,
            16,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          child: ListView(
            children: const [
              SkeletonBox(height: 48),
              SizedBox(height: 14),
              SkeletonBox(width: 110, height: 14),
              SizedBox(height: 7),
              SkeletonBox(width: 210, height: 40),
              SizedBox(height: 20),
              Center(child: SkeletonBox(width: 96, height: 96)),
              SizedBox(height: AppSpacing.sm),
              Center(child: SkeletonBox(width: 150, height: 48)),
              SizedBox(height: AppSpacing.lg),
              SkeletonBox(height: 56),
              SizedBox(height: AppSpacing.md),
              SkeletonBox(height: 56),
              SizedBox(height: AppSpacing.md),
              SkeletonBox(height: 100),
              SizedBox(height: AppSpacing.xl),
              SkeletonBox(height: 54),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loadFailed
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 48),
                    const SizedBox(height: AppSpacing.md),
                    const Text(
                      "Couldn't load your profile",
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      'Check your connection and try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SizedBox(
                      width: 220,
                      child: AppGhostButton(
                        label: 'Try again',
                        icon: Icons.refresh,
                        onTap: () {
                          setState(() => _loadFailed = false);
                          _seed();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            )
          : !_loaded
              ? _loadingSkeleton()
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      MediaQuery.paddingOf(context).top + 12,
                      16,
                      MediaQuery.paddingOf(context).bottom + 24,
                    ),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      PageHeader(
                        kicker: 'Your profile',
                        title: 'Edit profile',
                        onBack: () =>
                            context.canPop() ? context.pop() : context.go('/profile'),
                      ).enter(context),
                      const SizedBox(height: 20),
                      Center(child: _avatarPreview()),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton.icon(
                            onPressed: _pickAvatar,
                            icon: const Icon(Icons.photo_camera_outlined, size: 18),
                            label: Text(_hasPhoto ? 'Change photo' : 'Add photo'),
                          ),
                          if (_hasPhoto)
                            TextButton(
                              onPressed: () => setState(() {
                                _avatarBytes = null;
                                _removeAvatar = true;
                              }),
                              child: const Text('Remove photo'),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _nameController,
                        maxLength: 50,
                        inputFormatters: [
                          FilteringTextInputFormatter.deny(RegExp('[0-9]')),
                          FilteringTextInputFormatter.deny(RegExp(r'^\s')),
                          FilteringTextInputFormatter.deny(
                            RegExp(r'\s\s'),
                            replacementString: ' ',
                          ),
                        ],
                        textCapitalization: TextCapitalization.words,
                        keyboardType: TextInputType.name,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: Icon(Icons.person_outline),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _usernameController,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          prefixIcon: Icon(Icons.alternate_email_outlined),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().length < 3) {
                            return 'Min 3 characters';
                          }
                          if (!RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(v.trim())) {
                            return 'Letters, numbers, . _ - only';
                          }
                          if (v.trim().startsWith('user_')) {
                            return 'That handle is reserved';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _bioController,
                        maxLength: 160,
                        maxLines: 4,
                        minLines: 2,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'Bio',
                          hintText: 'Tell divers a little about you',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      AppCta(
                        enabled: !_saving,
                        onTap: _save,
                        label: _saving ? null : 'Save changes',
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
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
      );
  }
}
