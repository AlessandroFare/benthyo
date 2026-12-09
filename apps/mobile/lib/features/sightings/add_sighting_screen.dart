import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/models/enums.dart';
import '../../core/ml/clip_providers.dart';
import '../../core/settings/units.dart';
import '../../core/sound/app_sound.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/spring_sheet.dart';
import '../../core/widgets/edge_fade.dart';
import '../../core/widgets/ui_kit.dart';
import '../dive_sites/dive_sites_providers.dart';
import '../dive_sites/widgets/site_picker_sheet.dart';
import '../dive_sites/widgets/species_picker_sheet.dart';
import '../species/species_providers.dart';
import '../uploads/uploads_repository.dart';
import 'sightings_providers.dart';

class AddSightingScreen extends ConsumerStatefulWidget {
  const AddSightingScreen({
    super.key,
    this.initialSiteId,
    this.initialSpeciesId,
    this.initialPhotoUrl,
    this.initialDiveLogId,
  });

  final String? initialSiteId;
  final String? initialSpeciesId;
  final String? initialPhotoUrl;

  /// When the sighting is logged from a dive, ties it to that dive log.
  final String? initialDiveLogId;

  @override
  ConsumerState<AddSightingScreen> createState() => _AddSightingScreenState();
}

class _AddSightingScreenState extends ConsumerState<AddSightingScreen> {
  String? _siteId;
  String? _speciesId;
  ConfidenceLevel _confidence = ConfidenceLevel.likely;
  final _depthController = TextEditingController();
  final _countController = TextEditingController(text: '1');
  final _notesController = TextEditingController();
  final _picker = ImagePicker();

  final List<File> _pendingPhotos = [];
  final List<String> _uploadedUrls = [];
  final Map<String, File> _urlToLocalFile = {};
  bool _uploading = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _siteId = widget.initialSiteId;
    _speciesId = widget.initialSpeciesId;
    if (widget.initialPhotoUrl != null && widget.initialPhotoUrl!.isNotEmpty) {
      _uploadedUrls.add(widget.initialPhotoUrl!);
    }
  }

  @override
  void dispose() {
    _depthController.dispose();
    _countController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _addPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        // Spec: client-side resize before upload (techstack_zero_budget.md
        // section 4 "Image processing").
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (picked == null) return;
      setState(() => _pendingPhotos.add(File(picked.path)));
    } on Exception catch (e) {
      setState(() => _error = 'Photo picker error: $e');
    }
  }

  Future<List<String>> _uploadPendingPhotos() async {
    if (_pendingPhotos.isEmpty) return _uploadedUrls;
    setState(() => _uploading = true);
    try {
      for (final file in _pendingPhotos) {
        final url = await ref.read(uploadSightingPhotoProvider(file).future);
        _uploadedUrls.add(url);
        _urlToLocalFile[url] = file;
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
    return _uploadedUrls;
  }

  double? _depthMFromInput() {
    final value = double.tryParse(_depthController.text);
    return value == null
        ? null
        : ref.read(unitsProvider).depthFromDisplay(value);
  }

  Future<void> _submit() async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    if (_siteId == null || _speciesId == null) {
      setState(() => _error = 'Select a dive site and species');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Upload pending photos first, but never lose the sighting because an
      // upload failed (offline, R2 outage): save with whatever uploaded.
      List<String> urls;
      String? uploadWarning;
      try {
        urls = await _uploadPendingPhotos();
      } catch (_) {
        urls = List<String>.from(_uploadedUrls);
        uploadWarning = 'Some photos could not be uploaded.';
      }

      final sighting = await ref.read(sightingsRepositoryProvider).create(
            userId: user.id,
            diveSiteId: _siteId!,
            speciesId: _speciesId!,
            diveLogId: widget.initialDiveLogId,
            observedAt: DateTime.now(),
            confidence: _confidence,
            count: int.tryParse(_countController.text) ?? 1,
            depthM: _depthMFromInput(),
            notes: _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
            photoUrls: urls,
            isOnline: await ref.read(isOnlineProvider.future),
          );

      // Fan uploaded photo URLs out to the normalized `sighting_photos` table.
      // This runs best-effort: if the insert fails (e.g. offline), the
      // photo_urls column on the sighting row acts as the fallback source of
      // truth and the back-fill trigger will catch them on next insert.
      if (urls.isNotEmpty) {
        final repo = ref.read(sightingsRepositoryProvider);
        for (var i = 0; i < urls.length; i++) {
          try {
            await repo.addPhoto(
              sightingId: sighting.id,
              userId: user.id,
              storagePath: urls[i],
              publicUrl: urls[i],
              sortOrder: i,
            );
          } catch (_) {
            // Non-blocking — sighting is already saved.
          }
        }
      }

      final token =
          ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
      if (token != null && urls.isNotEmpty) {
        final embedRepo = ref.read(photoEmbeddingRepositoryProvider);
        for (final url in urls) {
          final file = _urlToLocalFile[url];
          if (file != null) {
            try {
              await embedRepo.registerPhoto(
                bytes: await file.readAsBytes(),
                accessToken: token,
                sightingId: sighting.id,
                photoUrl: url,
                speciesId: _speciesId,
              );
            } catch (_) {
              // Non-blocking — sighting saved even if embedding upload fails.
            }
          }
        }
      }
      ref.invalidate(sightingsFeedProvider);
      ref.invalidate(sightingsTotalProvider);
      ref.invalidate(userSightingsProvider);
      if (!mounted) return;
      AppSound.play(SoundMoment.success);
      if (uploadWarning != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(uploadWarning)),
        );
      }
      context.pop();
    } catch (e) {
      AppSound.play(SoundMoment.error);
      setState(
        () => _error =
            "Couldn't save the sighting. Check your connection and try again.",
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsProvider);
    final siteAsync =
        _siteId == null ? null : ref.watch(diveSiteProvider(_siteId!));
    final speciesAsync =
        _speciesId == null ? null : ref.watch(speciesProvider(_speciesId!));

    return Scaffold(
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.paddingOf(context).top + 16,
          20,
          BottomPadding.of(context, minimum: AppSpacing.xl),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              kicker: 'Sightings',
              title: 'Report sighting',
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go('/sightings'),
            ).enter(context),
            const SizedBox(height: 20),
            _PickerTile(
              icon: Icons.place_outlined,
              label: 'Dive site',
              value: _siteId == null
                  ? 'Select a dive site'
                  : (siteAsync?.valueOrNull?.name ?? 'Loading…'),
              hasValue: _siteId != null,
              onTap: () async {
                final site = await SitePickerSheet.pick(context);
                if (site != null && mounted) setState(() => _siteId = site.id);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            _PickerTile(
              icon: Icons.pest_control_outlined,
              label: 'Species',
              value: _speciesId == null
                  ? 'Select a species'
                  : (speciesAsync?.valueOrNull?.displayName() ?? 'Loading…'),
              hasValue: _speciesId != null,
              onTap: () async {
                final species = await SpeciesPickerSheet.pick(context);
                if (species != null && mounted) {
                  setState(() => _speciesId = species.id);
                }
              },
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<ConfidenceLevel>(
              initialValue: _confidence,
              decoration: const InputDecoration(labelText: 'Confidence'),
              items: ConfidenceLevel.values
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(c.label),
                    ),
                  )
                  .toList(),
              onChanged: (v) =>
                  setState(() => _confidence = v ?? ConfidenceLevel.likely),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _countController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Count'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _depthController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Depth (${units.depthUnit})',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
            const SizedBox(height: AppSpacing.md),
            _PhotoStrip(
              photos: _pendingPhotos,
              onAdd: () => _showPhotoSourceSheet(),
              onRemove: (i) => setState(() => _pendingPhotos.removeAt(i)),
            ),
            if (_uploading) ...[
              const SizedBox(height: AppSpacing.sm),
              const LinearProgressIndicator(),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Uploading photos…',
                style: Theme.of(context).textTheme.bodySmall,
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
              enabled: !(_loading || _uploading),
              onTap: _submit,
              label: _loading ? null : 'Submit sighting',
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
    );
  }

  void _showPhotoSourceSheet() {
    FocusManager.instance.primaryFocus?.unfocus();
    showSpringBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take photo'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Pick from gallery'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.hasValue,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool hasValue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: const Icon(Icons.expand_more),
        ),
        child: Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: hasValue ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
  });

  final List<File> photos;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 96,
      child: EdgeFade(
        child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          if (index == photos.length) {
            return InkWell(
              onTap: onAdd,
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: scheme.outline),
                ),
                child: Icon(
                  Icons.add_a_photo_outlined,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            );
          }
          final file = photos[index];
          return Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Image.file(
                  file,
                  width: 96,
                  height: 96,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: IconButton(
                  tooltip: 'Remove photo',
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minHeight: 24,
                    minWidth: 24,
                  ),
                  onPressed: () => onRemove(index),
                  icon: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: scheme.onSurface,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Icon(
                      Icons.close,
                      size: 14,
                      color: scheme.surface,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }
}
