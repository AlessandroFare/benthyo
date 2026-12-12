import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/sound/app_sound.dart';
import '../../core/sound/tap_sound_region.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/photo_viewer.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/video_player_screen.dart';

/// Every photo the signed-in diver has: dive logs, feed posts and sightings, in
/// one grid (the ScubaSpot "all photos in one place" gallery). Read straight
/// from Supabase so it works with the API undeployed.
final myPhotosProvider = FutureProvider<List<String>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final me = ref.watch(currentUserProvider);
  if (me == null) return const [];

  final diveRows = await client
      .from('dive_logs')
      .select('media_urls')
      .eq('user_id', me.id)
      .not('media_urls', 'is', null)
      .order('dive_date', ascending: false)
      .limit(120);
  final postRows = await client
      .from('social_feed_posts')
      .select('photo_url')
      .eq('user_id', me.id)
      .not('photo_url', 'is', null)
      .order('created_at', ascending: false)
      .limit(120);
  final sightingRows = await client
      .from('sightings')
      .select('photo_urls')
      .eq('user_id', me.id)
      .not('photo_urls', 'is', null)
      .order('created_at', ascending: false)
      .limit(120);

  final urls = <String>[];
  void addAll(Object? list) {
    for (final url in (list as List<dynamic>? ?? const [])) {
      if (url is String && url.isNotEmpty && !urls.contains(url)) urls.add(url);
    }
  }

  for (final row in (diveRows as List).cast<Map<String, dynamic>>()) {
    addAll(row['media_urls']);
  }
  for (final row in (postRows as List).cast<Map<String, dynamic>>()) {
    addAll([row['photo_url']]);
  }
  for (final row in (sightingRows as List).cast<Map<String, dynamic>>()) {
    addAll(row['photo_urls']);
  }
  return urls;
});

enum _MediaFilter { all, photos, videos }

class MyPhotosScreen extends ConsumerStatefulWidget {
  const MyPhotosScreen({super.key});

  @override
  ConsumerState<MyPhotosScreen> createState() => _MyPhotosScreenState();
}

class _MyPhotosScreenState extends ConsumerState<MyPhotosScreen> {
  _MediaFilter _filter = _MediaFilter.all;

  @override
  Widget build(BuildContext context) {
    final photosAsync = ref.watch(myPhotosProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: AsyncValueWidget(
        value: photosAsync,
        loading: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 0),
              child: PageHeader(
                kicker: 'Media',
                title: 'Photos',
                onBack: () =>
                    context.canPop() ? context.pop() : context.go('/profile'),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AppSkeleton(
                enabled: true,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: GridView.builder(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  BottomPadding.of(context, minimum: 16),
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: 9,
                itemBuilder: (context, i) => AppSkeleton(
                  enabled: true,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        onRetry: () => ref.invalidate(myPhotosProvider),
        isEmpty: (items) => items.isEmpty,
        empty: const EmptyState(
          icon: Icons.photo_library_outlined,
          title: 'No photos yet',
          subtitle: 'Photos and videos you add to dives, sightings and posts '
              'collect here.',
        ),
        data: (urls) {
          final images = [
            for (final url in urls)
              if (!isVideoUrl(url)) url,
          ];
          final shown = switch (_filter) {
            _MediaFilter.all => urls,
            _MediaFilter.photos => images,
            _MediaFilter.videos => [
                for (final url in urls)
                  if (isVideoUrl(url)) url,
              ],
          };
          int imageIndex(int i) =>
              shown.take(i).where((u) => !isVideoUrl(u)).length;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 0),
                child: PageHeader(
                  kicker: 'Media',
                  title: 'Photos',
                  subtitle: '${images.length} photos · '
                      '${urls.length - images.length} videos',
                  onBack: () =>
                      context.canPop() ? context.pop() : context.go('/profile'),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SoundToggleRegion(
                  child: AppSegmented(
                    items: const ['All', 'Photos', 'Videos'],
                    index: _filter.index,
                    expand: true,
                    onChanged: (i) {
                      AppSound.play(SoundMoment.toggle);
                      setState(() => _filter = _MediaFilter.values[i]);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: shown.isEmpty
                    ? const EmptyState(
                        icon: Icons.photo_library_outlined,
                        title: 'Nothing here yet',
                        subtitle: 'This filter has no media yet.',
                      )
                    : GridView.builder(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          BottomPadding.of(context, minimum: 16),
                        ),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: shown.length,
                        itemBuilder: (context, i) {
                          final video = isVideoUrl(shown[i]);
                          void open() => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => video
                                      ? VideoPlayerScreen(url: shown[i])
                                      : PhotoViewer(
                                          urls: images,
                                          initialIndex: imageIndex(i),
                                        ),
                                ),
                              );
                          // The tile carries no text: give its action a
                          // button label (photo vs video) for screen readers.
                          return Semantics(
                            button: true,
                            label: video ? 'Video' : 'Photo',
                            excludeSemantics: true,
                            onTap: open,
                            child: GestureDetector(
                              onTap: open,
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                                child: video
                                    ? Container(
                                        color: AppColors.abyss,
                                        child: const Center(
                                          child: Icon(
                                            Icons.play_circle_fill,
                                            color: AppColors.onDeep,
                                            size: 34,
                                          ),
                                        ),
                                      )
                                    : AppNetworkImage(
                                        shown[i],
                                        cacheWidth: 600,
                                        fit: BoxFit.cover,
                                        webHtmlElementStrategy:
                                            WebHtmlElementStrategy.fallback,
                                        errorBuilder: (_, __, ___) =>
                                            Container(
                                          color: insetOn(context),
                                          child: Icon(
                                            Icons.broken_image_outlined,
                                            color: ink3On(context),
                                          ),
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
}
