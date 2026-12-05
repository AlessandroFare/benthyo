import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/models/enums.dart';
import '../../core/settings/units.dart';
import '../../core/sound/app_sound.dart';
import '../../core/sound/tap_sound_region.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/edge_fade.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../social/widgets/moderation_sheet.dart';
import 'public_profile_providers.dart';

/// A diver's public page: header with the follow graph, then Dives / Posts /
/// Photos / About. Everything is read straight from Supabase, so the page works
/// with the API undeployed.
class PublicProfileScreen extends ConsumerStatefulWidget {
  const PublicProfileScreen({super.key, required this.username});

  final String username;

  @override
  ConsumerState<PublicProfileScreen> createState() =>
      _PublicProfileScreenState();
}

class _PublicProfileScreenState extends ConsumerState<PublicProfileScreen> {
  static const _tabs = ['Dives', 'Posts', 'Photos', 'About'];
  int _index = 0;

  String get _username => widget.username;

  @override
  Widget build(BuildContext context) {
    final logbookAsync = ref.watch(publicLogbookProvider(_username));
    final postsAsync = ref.watch(publicPostsProvider(_username));
    final photosAsync = ref.watch(publicPhotosProvider(_username));
    final followAsync = ref.watch(followStateProvider(_username));
    final units = ref.watch(unitsProvider);
    final me = ref.watch(currentUserProvider);
    final dateFormat = DateFormat.yMMMd();

    return AppScaffold(
      title: '@$_username',
      actions: [
        if (logbookAsync.valueOrNull?.profile.id != null)
          IconButton(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Report or block',
            onPressed: () => showModerationSheet(
              context,
              ref: ref,
              userId: logbookAsync.valueOrNull!.profile.id!,
            ),
          ),
      ],
      body: AsyncValueWidget(
        value: logbookAsync,
        data: (data) {
          if (data == null) {
            return const Center(child: Text('Profile not found'));
          }
          final profile = data.profile;
          final level = data.verification?.level ?? 1;
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;
          final follow = followAsync.valueOrNull ?? FollowState.empty;
          final isMe = me != null && profile.id == me.id;

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: scheme.outline),
                      image: profile.avatarUrl != null
                          ? DecorationImage(
                              image: NetworkImage(profile.avatarUrl!),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: profile.avatarUrl == null
                        ? Text(
                            _username[0].toUpperCase(),
                            style: textTheme.headlineSmall,
                          )
                        : null,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.fullName ?? _username,
                          style: textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '@$_username',
                          style: textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${profile.certificationLevel.label} · '
                          '${profile.totalDives} dives',
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  _Stat(label: 'Dives', value: '${profile.totalDives}'),
                  const SizedBox(width: AppSpacing.lg),
                  _Stat(label: 'Followers', value: '${follow.followers}'),
                  const SizedBox(width: AppSpacing.lg),
                  _Stat(label: 'Following', value: '${follow.following}'),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  if (!isMe && profile.id != null)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _toggleFollow(profile.id!, follow),
                        icon: Icon(
                          follow.isFollowing
                              ? Icons.check
                              : Icons.person_add_alt_1_outlined,
                          size: 18,
                        ),
                        label: Text(
                          follow.isFollowing ? 'Following' : 'Follow',
                        ),
                      ),
                    ),
                  if (!isMe && profile.id != null)
                    const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _share(profile.fullName),
                      icon: const Icon(Icons.ios_share, size: 18),
                      label: const Text('Share profile'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: scheme.outline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      size: 14,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'VERIFICATION LEVEL $level',
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              if (!data.isPublic)
                Container(
                  margin: const EdgeInsets.only(top: AppSpacing.md),
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 18,
                        color: scheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'This logbook is private. Their posts and photos are '
                          'still public.',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _TabStrip(
                tabs: _tabs,
                selected: _index,
                onSelected: (i) => setState(() => _index = i),
              ),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: switch (_index) {
                0 => _DivesTab(
                    dives: data.dives,
                    isPublic: data.isPublic,
                    units: units,
                    dateFormat: dateFormat,
                  ),
                1 => _PostsTab(posts: postsAsync, dateFormat: dateFormat),
                2 => _PhotosTab(photos: photosAsync),
                _ => _AboutTab(
                    lifeList: data.lifeList,
                    username: _username,
                  ),
              },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _toggleFollow(String targetId, FollowState follow) async {
    try {
      await ref
          .read(followRepositoryProvider)
          .setFollowing(targetId, !follow.isFollowing);
    } catch (error) {
      if (mounted) {
        AppSound.play(SoundMoment.error);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update follow: $error')),
        );
      }
    }
  }

  void _share(String? fullName) {
    final name = fullName?.trim().isNotEmpty == true ? fullName! : '@$_username';
    SharePlus.instance.share(
      ShareParams(
        text: 'Follow $name\'s dives on Benthyo: '
            '${ApiConfig.shareLink('/u/$_username')}',
        subject: 'Diver profile',
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: textTheme.titleMedium),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: ink3On(context)),
        ),
      ],
    );
  }
}

class _TabStrip extends StatefulWidget {
  const _TabStrip({
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  State<_TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<_TabStrip> {
  late final List<GlobalKey> _keys = List.generate(
    widget.tabs.length,
    (_) => GlobalKey(),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollTo(widget.selected);
    });
  }

  @override
  void didUpdateWidget(_TabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _scrollTo(widget.selected);
  }

  void _scrollTo(int index) {
    final context = _keys[index].currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 38,
      child: EdgeFade(
        child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        scrollDirection: Axis.horizontal,
        itemCount: widget.tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) {
          final active = i == widget.selected;
          return SoundToggleRegion(
            key: _keys[i],
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                AppSound.play(SoundMoment.toggle);
                widget.onSelected(i);
              },
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                decoration: BoxDecoration(
                  color: active ? scheme.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: active ? scheme.primary : scheme.outline,
                  ),
                ),
                child: Text(
                  widget.tabs[i],
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: active ? scheme.onPrimary : scheme.onSurface,
                      ),
                ),
              ),
            ),
          );
        },
      ),
      ),
    );
  }
}

class _DivesTab extends StatelessWidget {
  const _DivesTab({
    required this.dives,
    required this.isPublic,
    required this.units,
    required this.dateFormat,
  });

  final List<PublicDiveSummary> dives;
  final bool isPublic;
  final Units units;
  final DateFormat dateFormat;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (!isPublic || dives.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(
          child: Text('No public dives', style: TextStyle(color: ink3On(context))),
        ),
      );
    }

    return Column(
      children: [
        for (final d in dives)
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: scheme.outline)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    dateFormat.format(d.diveDate),
                    style: textTheme.bodyMedium,
                  ),
                ),
                Text(units.depth(d.maxDepthM), style: textTheme.titleMedium),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${d.durationMin} min',
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PostsTab extends StatelessWidget {
  const _PostsTab({required this.posts, required this.dateFormat});

  final AsyncValue<List<Map<String, dynamic>>> posts;
  final DateFormat dateFormat;

  @override
  Widget build(BuildContext context) {
    return AsyncValueWidget(
      value: posts,
      isEmpty: (items) => items.isEmpty,
      empty: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(
          child: Text('No posts yet', style: TextStyle(color: ink3On(context))),
        ),
      ),
      data: (items) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final post in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dateFormat.format(
                      DateTime.tryParse(post['created_at'] as String? ?? '') ??
                          DateTime(2000),
                    ),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: ink3On(context),
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    post['body'] as String? ?? '',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(height: 1.4),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PhotosTab extends StatelessWidget {
  const _PhotosTab({required this.photos});

  final AsyncValue<List<String>> photos;

  @override
  Widget build(BuildContext context) {
    return AsyncValueWidget(
      value: photos,
      isEmpty: (items) => items.isEmpty,
      empty: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(
          child: Text('No photos yet', style: TextStyle(color: ink3On(context))),
        ),
      ),
      data: (urls) => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 2,
          mainAxisSpacing: 2,
        ),
        itemCount: urls.length,
        itemBuilder: (context, i) => AppNetworkImage(
          urls[i],
          cacheWidth: 600,
          fit: BoxFit.cover,
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (_, __, ___) => Container(
            color: AppColors.water,
            child: Icon(Icons.broken_image_outlined, color: ink3On(context)),
          ),
        ),
      ),
    );
  }
}

class _AboutTab extends StatelessWidget {
  const _AboutTab({required this.lifeList, required this.username});

  final List<LifeListEntry> lifeList;
  final String username;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'LIFE LIST (${lifeList.length})',
          style: textTheme.labelMedium?.copyWith(
            color: ink3On(context),
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Container(height: 1, color: AppColors.rule),
        if (lifeList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Text('No species logged yet',
                style: TextStyle(color: ink3On(context)),),
          ),
        for (final e in lifeList.take(10))
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.rule)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.commonName ?? e.scientificName,
                  style: textTheme.bodyMedium,
                ),
                if (e.commonName != null)
                  Text(
                    e.scientificName,
                    style: textTheme.labelSmall?.copyWith(
                      color: ink3On(context),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
