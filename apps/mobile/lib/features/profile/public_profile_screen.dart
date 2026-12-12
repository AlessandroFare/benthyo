import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/models/enums.dart';
import '../../core/settings/units.dart';
import '../../core/sound/app_sound.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/sound/tap_sound_region.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/edge_fade.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/ui_kit.dart';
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

    return Scaffold(
      body: AsyncValueWidget(
        value: logbookAsync,
        onRetry: () => ref.invalidate(publicLogbookProvider(_username)),
        data: (data) {
          if (data == null) {
            return EmptyState(
              icon: Icons.person_search_outlined,
              title: 'Profile not found',
              subtitle: 'This diver may have changed their name.',
              actionLabel: 'Go back',
              onAction: () => context.canPop() ? context.pop() : null,
            );
          }
          final profile = data.profile;
          final level = data.verification?.level ?? 1;
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;
          // Null until the follow query lands: never fake 0 counts, and the
          // Follow button stays disabled until the state is known.
          final follow = followAsync.valueOrNull;
          final isMe = me != null && profile.id == me.id;

          return ListView(
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 12,
              bottom: AppSpacing.xl,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: PageHeader(
                  kicker: 'Diver',
                  title: '@$_username',
                  onBack: () =>
                      context.canPop() ? context.pop() : context.go('/feed'),
                  actions: [
                    if (profile.id != null)
                      AppIconButton(
                        icon: Icons.more_vert,
                        tooltip: 'Report or block',
                        onTap: () => showModerationSheet(
                          context,
                          ref: ref,
                          userId: profile.id!,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          alignment: Alignment.center,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: insetOn(context),
                            shape: BoxShape.circle,
                            boxShadow: softShadow(context, y: 6, blur: 16),
                          ),
                          // Initials plate also on network error: a broken
                          // DecorationImage would leave an empty circle.
                          child: profile.avatarUrl != null
                              ? CachedNetworkImage(
                                  imageUrl: profile.avatarUrl!,
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => Text(
                                    _username[0].toUpperCase(),
                                    style: textTheme.headlineSmall,
                                  ),
                                  errorWidget: (_, __, ___) => Text(
                                    _username[0].toUpperCase(),
                                    style: textTheme.headlineSmall,
                                  ),
                                )
                              : Text(
                                  _username[0].toUpperCase(),
                                  style: textTheme.headlineSmall,
                                ),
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
                        _Stat(
                          label: 'Followers',
                          value: follow?.followers.toString() ?? '—',
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        _Stat(
                          label: 'Following',
                          value: follow?.following.toString() ?? '—',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        if (!isMe && profile.id != null)
                          Expanded(
                            child: AppCta(
                              enabled: follow != null,
                              label: follow?.isFollowing == true
                                  ? 'Following'
                                  : 'Follow',
                              icon: follow?.isFollowing == true
                                  ? Icons.check
                                  : Icons.person_add_alt_1_outlined,
                              onTap: () => _toggleFollow(
                                profile.id!,
                                follow!.isFollowing,
                              ),
                            ),
                          ),
                        if (!isMe && profile.id != null)
                          const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: AppGhostButton(
                            label: 'Share profile',
                            icon: Icons.ios_share,
                            onTap: () => _share(profile.fullName),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppBadge(
                      label: 'Verification level $level',
                      icon: Icons.verified_outlined,
                    ),
                    if (!data.isPublic)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.md),
                        child: AppCard(
                          color: insetOn(context),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.lock_outline,
                                size: 18,
                                color: AppColors.deep,
                              ),
                              const SizedBox(width: 10),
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
                      ),
                    const SizedBox(height: AppSpacing.lg),
                    _TabStrip(
                      tabs: _tabs,
                      selected: _index,
                      onSelected: (i) => setState(() => _index = i),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      child: switch (_index) {
                        0 => _DivesTab(
                            dives: data.dives,
                            isPublic: data.isPublic,
                            units: units,
                            dateFormat: dateFormat,
                          ),
                        1 => _PostsTab(
                            posts: postsAsync,
                            dateFormat: dateFormat,
                            onRetry: () =>
                                ref.invalidate(publicPostsProvider(_username)),
                          ),
                        2 => _PhotosTab(
                            photos: photosAsync,
                            onRetry: () =>
                                ref.invalidate(publicPhotosProvider(_username)),
                          ),
                        _ => _AboutTab(
                            lifeList: data.lifeList,
                            username: _username,
                          ),
                      },
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _toggleFollow(String targetId, bool isFollowing) async {
    try {
      await ref
          .read(followRepositoryProvider)
          .setFollowing(targetId, !isFollowing);
    } catch (error) {
      if (mounted) {
        AppMessenger.error(context, "Couldn't update following. Try again.");
      }
    }
  }

  void _share(String? fullName) {
    final name =
        fullName?.trim().isNotEmpty == true ? fullName! : '@$_username';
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
    if (!mounted) return;
    final context = _keys[index].currentContext;
    if (context == null) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Visual pill stays 38 px; the strip and hit area grow to 48 px (§3).
    return SizedBox(
      height: 48,
      child: EdgeFade(
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          scrollDirection: Axis.horizontal,
          itemCount: widget.tabs.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
          itemBuilder: (context, i) {
            final active = i == widget.selected;
            void select() {
              AppSound.play(SoundMoment.toggle);
              widget.onSelected(i);
            }

            return SoundToggleRegion(
              key: _keys[i],
              child: Semantics(
                button: true,
                selected: active,
                label: widget.tabs[i],
                onTap: select,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: select,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: ExcludeSemantics(
                        child: Container(
                          height: 38,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          decoration: BoxDecoration(
                            color: active ? AppColors.deep : cardOn(context),
                            borderRadius:
                                BorderRadius.circular(AppRadius.full),
                            boxShadow: active
                                ? [
                                    BoxShadow(
                                      color: AppColors.deep
                                          .withValues(alpha: 0.35),
                                      blurRadius: 12,
                                      offset: const Offset(0, 5),
                                    ),
                                  ]
                                : softShadow(context, y: 5, blur: 14),
                          ),
                          child: Text(
                            widget.tabs[i],
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color:
                                      active ? Colors.white : ink2On(context),
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ),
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
      return const EmptyState(
        icon: Icons.scuba_diving_outlined,
        title: 'No public dives',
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
  const _PostsTab({
    required this.posts,
    required this.dateFormat,
    this.onRetry,
  });

  final AsyncValue<List<Map<String, dynamic>>> posts;
  final DateFormat dateFormat;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AsyncValueWidget(
      value: posts,
      onRetry: onRetry,
      isEmpty: (items) => items.isEmpty,
      empty: const EmptyState(
        icon: Icons.article_outlined,
        title: 'No posts yet',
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
  const _PhotosTab({required this.photos, this.onRetry});

  final AsyncValue<List<String>> photos;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AsyncValueWidget(
      value: photos,
      onRetry: onRetry,
      isEmpty: (items) => items.isEmpty,
      empty: const EmptyState(
        icon: Icons.photo_library_outlined,
        title: 'No photos yet',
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
            color: insetOn(context),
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
        Container(height: 1, color: ruleOn(context)),
        if (lifeList.isEmpty)
          const EmptyState(
            icon: Icons.pets_outlined,
            title: 'No species logged yet',
          ),
        for (final e in lifeList.take(10))
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: ruleOn(context))),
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
