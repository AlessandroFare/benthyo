import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/api_config.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/photo_viewer.dart';
import '../../core/widgets/spring_sheet.dart';
import '../../core/widgets/ui_kit.dart';
import '../uploads/uploads_repository.dart';
import 'trip_album.dart';

/// The shared album of one departure. Reads through the `trip_album` RPC so a
/// guest who scanned the centre's QR opens it without signing in; a signed-in
/// diver on the trip (or the centre's staff) can add photos.
class TripAlbumScreen extends ConsumerStatefulWidget {
  const TripAlbumScreen({super.key, required this.slotId});

  final String slotId;

  @override
  ConsumerState<TripAlbumScreen> createState() => _TripAlbumScreenState();
}

class _TripAlbumScreenState extends ConsumerState<TripAlbumScreen> {
  bool _busy = false;
  bool _showPhotoHint = false;

  @override
  void initState() {
    super.initState();
    _loadPhotoHint();
  }

  Future<void> _loadPhotoHint() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _showPhotoHint =
          !(prefs.getBool('hint_longpress_photo_seen') ?? false),
    );
  }

  Future<void> _dismissPhotoHint() async {
    if (!_showPhotoHint) return;
    setState(() => _showPhotoHint = false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hint_longpress_photo_seen', true);
  }

  Future<void> _add() async {
    final picked = await ImagePicker().pickMultiImage(
      imageQuality: 82,
      maxWidth: 2000,
    );
    if (picked.isEmpty) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(uploadsRepositoryProvider);
      for (final file in picked.take(6)) {
        final url = await repo.uploadBytes(
          bytes: await file.readAsBytes(),
          contentType: contentTypeForPath(file.name),
          folder: 'trip-album',
        );
        await addTripAlbumPhoto(widget.slotId, url);
      }
      ref.invalidate(tripAlbumProvider(widget.slotId));
    } catch (error) {
      if (mounted) {
        AppMessenger.error(
          context,
          'Could not add photos. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(TripAlbumPhoto photo) async {
    setState(() => _busy = true);
    try {
      await deleteTripAlbumPhoto(photo.id);
      ref.invalidate(tripAlbumProvider(widget.slotId));
      if (mounted) {
        AppMessenger.success(context, 'Photo removed.');
      }
    } catch (error) {
      if (mounted) {
        AppMessenger.error(context, "Couldn't remove the photo. Try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final albumAsync = ref.watch(tripAlbumProvider(widget.slotId));
    final signedIn = ref.watch(currentUserProvider) != null;

    return Scaffold(
      floatingActionButton: signedIn
          ? FloatingActionButton.extended(
              onPressed: _busy ? null : _add,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Add photos'),
            )
          : null,
      body: AsyncValueWidget(
        value: albumAsync,
        onRetry: () => ref.invalidate(tripAlbumProvider(widget.slotId)),
        data: (album) {
          if (album == null) {
            return const EmptyState(
              icon: Icons.photo_library_outlined,
              title: 'Album not found',
              subtitle: 'This departure has no shared album.',
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AlbumHeader(
                album: album,
                onQr: () => showTripAlbumQrSheet(
                  context,
                  slotId: widget.slotId,
                  title: album.siteName,
                ),
              ),
              if (_showPhotoHint && signedIn && album.photos.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    0,
                  ),
                  child: Text(
                    'Long-press a photo to remove it.',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
              Expanded(
                child: album.photos.isEmpty
                    ? const EmptyState(
                        icon: Icons.photo_library_outlined,
                        title: 'No photos yet',
                        subtitle: 'Be the first to add a photo from this '
                            'departure.',
                      )
                    : GridView.builder(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          MediaQuery.paddingOf(context).bottom + 12,
                        ),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: album.photos.length,
                        itemBuilder: (context, i) {
                          final photo = album.photos[i];
                          return GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PhotoViewer(
                                  urls: [
                                    for (final p in album.photos) p.url,
                                  ],
                                  initialIndex: i,
                                ),
                              ),
                            ),
                            onLongPress:
                                signedIn ? () => _confirmDelete(photo) : null,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(15),
                              child: AppNetworkImage(
                                photo.url,
                                cacheWidth: 600,
                                fit: BoxFit.cover,
                                webHtmlElementStrategy:
                                    WebHtmlElementStrategy.fallback,
                                errorBuilder: (_, __, ___) => Container(
                                  color: insetOn(context),
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: ink3On(context),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(TripAlbumPhoto photo) async {
    await _dismissPhotoHint();
    if (!mounted) return;
    final ok = await showAppConfirmDialog(
      context,
      title: 'Remove photo?',
      message: 'It will be removed from the album for everyone.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (ok == true) await _delete(photo);
  }
}

class _AlbumHeader extends StatelessWidget {
  const _AlbumHeader({required this.album, required this.onQr});

  final TripAlbum album;
  final VoidCallback onQr;

  @override
  Widget build(BuildContext context) {
    final date = album.tripDate != null
        ? album.tripDate!
            .formattedDate(Localizations.localeOf(context).languageCode)
        : '';
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 10,
        16,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconButton(
                icon: Icons.arrow_back,
                tooltip: 'Back',
                onTap: () =>
                    context.canPop() ? context.pop() : context.go('/trips'),
              ),
              const Spacer(),
              AppIconButton(
                icon: Icons.qr_code_2,
                tooltip: 'Share album',
                onTap: onQr,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            album.siteName,
            style: TextStyle(
              fontFamily: 'Barlow Condensed',
              fontSize: 30,
              fontWeight: FontWeight.w700,
              height: 1.05,
              color: inkOn(context),
            ),
          ),
          if (date.isNotEmpty || album.operatorName != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                [
                  if (date.isNotEmpty) date,
                  if (album.operatorName != null) album.operatorName!,
                ].join(' · '),
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 12.5,
                  color: ink2On(context),
                ),
              ),
            ),
          const SizedBox(height: 4),
          Kicker(
            '${album.photos.length} '
            '${album.photos.length == 1 ? 'photo' : 'photos'}',
            color: ink3On(context),
          ),
        ],
      ),
    );
  }
}

/// The centre's QR for a departure album: scan to open it, or share the link.
Future<void> showTripAlbumQrSheet(
  BuildContext context, {
  required String slotId,
  required String title,
}) {
  final url = ApiConfig.shareLink('/album/$slotId');
  return showSpringBottomSheet<void>(
    context: context,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'TRIP ALBUM',
                style: text.labelMedium?.copyWith(
                  color: ink3On(context),
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(title, style: text.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                color: Colors.white,
                child: QrImageView(
                  data: url,
                  size: 220,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Colors.black,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Colors.black,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                url,
                style: text.labelSmall?.copyWith(color: ink3On(context)),
              ),
              const SizedBox(height: AppSpacing.md),
              AppGhostButton(
                label: 'Share album',
                icon: Icons.share_outlined,
                onTap: () => SharePlus.instance.share(
                  ShareParams(
                    text: 'Photos from our dive — add yours: $url',
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
