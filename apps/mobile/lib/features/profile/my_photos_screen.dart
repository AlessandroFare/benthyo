import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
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

    return AppScaffold(
      title: 'Photos',
      body: AsyncValueWidget(
        value: photosAsync,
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
          // Position of a grid item among the images only: videos sit in the
          // grid but not in the photo viewer.
          int imageIndex(int i) =>
              shown.take(i).where((u) => !isVideoUrl(u)).length;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: SegmentedButton<_MediaFilter>(
                  segments: const [
                    ButtonSegment(
                      value: _MediaFilter.all,
                      label: Text('All'),
                    ),
                    ButtonSegment(
                      value: _MediaFilter.photos,
                      icon: Icon(Icons.photo_outlined, size: 18),
                      label: Text('Photos'),
                    ),
                    ButtonSegment(
                      value: _MediaFilter.videos,
                      icon: Icon(Icons.videocam_outlined, size: 18),
                      label: Text('Videos'),
                    ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (set) =>
                      setState(() => _filter = set.first),
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? const EmptyState(
                        icon: Icons.photo_library_outlined,
                        title: 'Nothing here yet',
                        subtitle: 'This filter has no media yet.',
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(2),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 2,
                          mainAxisSpacing: 2,
                        ),
                        itemCount: shown.length,
                        itemBuilder: (context, i) => GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => isVideoUrl(shown[i])
                                  ? VideoPlayerScreen(url: shown[i])
                                  : _PhotoViewer(
                                      urls: images,
                                      initialIndex: imageIndex(i),
                                    ),
                            ),
                          ),
                          child: isVideoUrl(shown[i])
                              ? Container(
                                  color: AppColors.deep,
                                  child: const Icon(
                                    Icons.play_circle_fill,
                                    color: Colors.white,
                                    size: 36,
                                  ),
                                )
                              : Image.network(
                                  shown[i],
                                  fit: BoxFit.cover,
                                  webHtmlElementStrategy:
                                      WebHtmlElementStrategy.fallback,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: AppColors.water,
                                    child: const Icon(
                                      Icons.broken_image_outlined,
                                      color: AppColors.ink3,
                                    ),
                                  ),
                                ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.urls, required this.initialIndex});

  final List<String> urls;
  final int initialIndex;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _controller =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} / ${widget.urls.length}'),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.urls.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) => InteractiveViewer(
          child: Center(
            child: Image.network(
              widget.urls[i],
              fit: BoxFit.contain,
              webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            ),
          ),
        ),
      ),
    );
  }
}
