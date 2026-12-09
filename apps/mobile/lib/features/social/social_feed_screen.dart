import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/sound/app_sound.dart';
import '../../core/sound/tap_sound_region.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/animated_fab.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ui_kit.dart';
import '../uploads/uploads_repository.dart';
import 'feed_providers.dart';
import 'notifications_screen.dart';
import 'widgets/mention_text.dart';
import 'widgets/moderation_sheet.dart';

class SocialFeedScreen extends ConsumerWidget {
  const SocialFeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(socialFeedProvider);
    final interactions = ref.watch(feedInteractionsProvider).valueOrNull ??
        FeedInteractions.empty;

    return Scaffold(
      floatingActionButton: AnimatedFab(
        icon: const Icon(Icons.edit_outlined),
        tooltip: 'Share a highlight',
        onPressed: () => _showComposeSheet(context, ref),
      ),
      body: AsyncValueWidget(
        value: feedAsync,
        onRetry: () => ref.invalidate(socialFeedProvider),
        isEmpty: (items) => items.isEmpty,
        empty: const EmptyState(
          icon: Icons.forum_outlined,
          title: 'No posts yet',
          subtitle: 'Share your first dive highlight with the community.',
        ),
        data: (items) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(socialFeedProvider);
            ref.invalidate(feedInteractionsProvider);
          },
          child: ListView(
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 12,
              bottom: BottomPadding.of(context, minimum: AppSpacing.xxl),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: PageHeader(
                  kicker: 'Community',
                  title: 'Dive feed',
                  onBack: () =>
                      context.canPop() ? context.pop() : context.go('/profile'),
                  actions: [
                    const NotificationBell(),
                    AppIconButton(
                      icon: Icons.forum_outlined,
                      tooltip: 'Messages',
                      onTap: () => context.push('/messages'),
                    ),
                  ],
                ),
              ),
              for (final item in items) ...[
                FeedCard(post: item, interactions: interactions),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One post with its author, photo and the like / comment / share row. Used
/// by the feed and by the single-post permalink.
class FeedCard extends ConsumerWidget {
  const FeedCard({super.key, required this.post, required this.interactions});

  final Map<String, dynamic> post;
  final FeedInteractions interactions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postId = post['id'] as String? ?? '';
    final user = post['user'] as Map<String, dynamic>? ?? const {};
    final operator = post['operator'] as Map<String, dynamic>?;
    final site = post['site'] as Map<String, dynamic>?;
    final photoUrl = post['photo_url'] as String?;
    final me = ref.watch(currentUserProvider);
    final isMine = me != null && user['id'] == me.id;

    final fullName = (user['full_name'] as String?)?.trim();
    final username = (user['username'] as String?)?.trim();
    final userName = fullName?.isNotEmpty == true
        ? fullName!
        : username?.isNotEmpty == true
            ? username!
            : 'Diver';
    // A post published by a centre wears the centre's name and credits the team
    // member who wrote it.
    final operatorName = (operator?['name'] as String?)?.trim();
    final name = operatorName?.isNotEmpty == true ? operatorName! : userName;
    final createdAt = DateTime.tryParse(post['created_at'] as String? ?? '');
    final meta = [
      if (operatorName?.isNotEmpty == true && username?.isNotEmpty == true)
        'via @$username',
      if (site != null) site['name'] as String? ?? '',
      if (createdAt != null)
        _ago(createdAt, Localizations.localeOf(context).languageCode),
    ].where((s) => s.isNotEmpty).join(' · ');

    final liked = interactions.isLiked(postId);
    final likeCount = interactions.likeCount(postId);
    final commentCount = interactions.commentCount(postId);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Avatar(name: name, avatarUrl: user['avatar_url'] as String?),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: PressScale(
                    scale: 0.98,
                    child: GestureDetector(
                      onTap: operator?['id'] == null
                          ? null
                          : () => context.push('/operators/${operator!['id']}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          if (meta.isNotEmpty)
                            Text(
                              meta,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: ink3On(context),
                                  ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 18),
                  tooltip: 'Post options',
                  onSelected: (value) async {
                    if (value == 'delete') {
                      await ref.read(feedRepositoryProvider).deletePost(postId);
                      if (context.mounted) {
                        AppMessenger.success(context, 'Post deleted.');
                      }
                    } else {
                      final authorId = user['id'] as String?;
                      if (authorId == null) return;
                      await showModerationSheet(
                        context,
                        ref: ref,
                        userId: authorId,
                        postId: postId,
                      );
                    }
                  },
                  itemBuilder: (context) => [
                    if (isMine)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete post'),
                      ),
                    const PopupMenuItem(
                      value: 'report',
                      child: Text('Report or block'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            MentionText(
              post['body'] as String? ?? '',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(height: 1.45),
            ),
            if (photoUrl != null && photoUrl.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: PressScale(
                  scale: 0.98,
                  child: GestureDetector(
                    onTap: () => _openPhoto(context, photoUrl),
                    child: AppNetworkImage(
                      photoUrl,
                      cacheWidth: 900,
                      height: 220,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                      errorBuilder: (_, __, ___) => Container(
                        height: 220,
                        color: insetOn(context),
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: ink3On(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                _ActionButton(
                  icon: liked ? Icons.favorite : Icons.favorite_border,
                  label: '$likeCount',
                  active: liked,
                  onTap: () =>
                      ref.read(feedRepositoryProvider).setLiked(postId, !liked),
                ),
                _ActionButton(
                  icon: Icons.mode_comment_outlined,
                  label: '$commentCount',
                  onTap: () => showCommentsSheet(context, postId),
                ),
                _ActionButton(
                  icon: Icons.ios_share,
                  label: 'Share',
                  onTap: () => _share(name, post),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _share(String author, Map<String, dynamic> post) {
    final body = post['body'] as String? ?? '';
    SharePlus.instance.share(
      ShareParams(
        text: '$body\n\n— $author on Benthyo\n'
            '${ApiConfig.shareLink('/feed/post/${post['id']}')}',
        title: 'Dive highlight',
      ),
    );
  }
}

/// One post on its own page, for a shared link (`/feed/post/:id`). Public:
/// `social_feed_posts` is world-readable.
class FeedPostScreen extends ConsumerWidget {
  const FeedPostScreen({super.key, required this.postId});

  final String postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postAsync = ref.watch(feedPostProvider(postId));
    final interactions =
        ref.watch(feedPostInteractionsProvider(postId)).valueOrNull ??
            FeedInteractions.empty;

    return Scaffold(
      body: AsyncValueWidget(
        value: postAsync,
        onRetry: () => ref.invalidate(feedPostProvider(postId)),
        data: (post) => post == null
            ? EmptyState(
                icon: Icons.article_outlined,
                title: 'Post not found',
                subtitle: 'This post may have been removed.',
              )
            : ListView(
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(context).top + 12,
                  bottom: BottomPadding.of(context, minimum: AppSpacing.xxl),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: PageHeader(
                      kicker: 'Community',
                      title: 'Dive highlight',
                      onBack: () => context.canPop()
                          ? context.pop()
                          : context.go('/feed'),
                    ).enter(context),
                  ),
                  FeedCard(post: post, interactions: interactions),
                ],
              ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.avatarUrl});

  final String name;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: insetOn(context),
        shape: BoxShape.circle,
        border: Border.all(color: ruleOn(context)),
        image: avatarUrl != null
            ? DecorationImage(
                image: CachedNetworkImageProvider(avatarUrl!),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: avatarUrl == null
          ? Text(
              name.substring(0, 1).toUpperCase(),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.deep,
                  ),
            )
          : null,
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.signal : ink2On(context);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: color,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _openPhoto(BuildContext context, String url) {
  FocusManager.instance.primaryFocus?.unfocus();
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      backgroundColor: AppColors.chartGround,
      child: InteractiveViewer(
        child: AppNetworkImage(
          url,
          cacheWidth: 1200,
          fit: BoxFit.contain,
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (_, __, ___) => SizedBox(
            height: 200,
            child: Center(
              child: Icon(Icons.broken_image_outlined, color: ink3On(context)),
            ),
          ),
        ),
      ),
    ),
  );
}

String _ago(DateTime time, String languageCode) {
  final diff = DateTime.now().difference(time.toLocal());
  if (diff.inMinutes < 1) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return time.toLocal().formattedDate(languageCode);
}

// ---------------------------------------------------------------------------
// Comments
// ---------------------------------------------------------------------------

void showCommentsSheet(BuildContext context, String postId) {
  FocusManager.instance.primaryFocus?.unfocus();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => CommentsSheet(postId: postId),
  );
}

class CommentsSheet extends ConsumerStatefulWidget {
  const CommentsSheet({super.key, required this.postId});

  final String postId;

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _controller = TextEditingController();
  String? _replyToId;
  String? _replyToName;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final body = _controller.text.trim();
    if (body.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(feedRepositoryProvider).addComment(
            postId: widget.postId,
            body: body,
            parentId: _replyToId,
          );
      _controller.clear();
      AppSound.play(SoundMoment.send);
      setState(() {
        _replyToId = null;
        _replyToName = null;
      });
    } catch (error) {
      if (mounted) {
        AppMessenger.error(context, "Couldn't post the comment. Try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final interactions = ref.watch(feedInteractionsProvider).valueOrNull ??
        FeedInteractions.empty;
    final threads = buildFeedThreads(interactions.comments(widget.postId));
    final me = ref.watch(currentUserProvider);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text(
                threads.isEmpty
                    ? 'Comments'
                    : 'Comments (${interactions.commentCount(widget.postId)})',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: threads.isEmpty
                  ? Center(
                      child: Text(
                        'No comments yet. Be the first.',
                        style: TextStyle(color: ink3On(context)),
                      ),
                    )
                  : Builder(
                      builder: (context) {
                        final tiles = <Widget>[
                          for (final thread in threads) ...[
                            _CommentTile(
                              comment: thread.comment,
                              isMine:
                                  me != null && thread.comment.userId == me.id,
                              onReply: () => _setReply(
                                thread.comment.id,
                                thread.comment.displayName,
                              ),
                              onDelete: () async {
                                await ref
                                    .read(feedRepositoryProvider)
                                    .deleteComment(thread.comment.id);
                                if (context.mounted) {
                                  AppMessenger.success(
                                    context,
                                    'Comment deleted.',
                                  );
                                }
                              },
                            ),
                            for (final reply in thread.replies)
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: AppSpacing.lg,
                                ),
                                child: _CommentTile(
                                  comment: reply,
                                  isMine: me != null && reply.userId == me.id,
                                  onReply: () => _setReply(
                                    thread.comment.id,
                                    reply.displayName,
                                  ),
                                  onDelete: () async {
                                    await ref
                                        .read(feedRepositoryProvider)
                                        .deleteComment(reply.id);
                                    if (context.mounted) {
                                      AppMessenger.success(
                                        context,
                                        'Comment deleted.',
                                      );
                                    }
                                  },
                                ),
                              ),
                          ],
                        ];
                        // Build on demand: a long thread no longer lays out
                        // every comment before the first frame.
                        return ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          itemCount: tiles.length,
                          itemBuilder: (_, i) => tiles[i],
                        );
                      },
                    ),
            ),
            Divider(height: 1, color: ruleOn(context)),
            if (_replyToId != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Replying to $_replyToName',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.deep,
                            ),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() {
                        _replyToId = null;
                        _replyToName = null;
                      }),
                      child: const SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(Icons.close, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _submit(),
                        decoration: const InputDecoration(
                          hintText: 'Add a comment',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    // Same send affordance as Messages: deep circle, white icon.
                    Material(
                      color: AppColors.deep,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _busy ? null : _submit,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: _busy
                              ? const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.send,
                                  size: 19,
                                  color: Colors.white,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _setReply(String id, String name) {
    setState(() {
      _replyToId = id;
      _replyToName = name;
    });
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.isMine,
    required this.onReply,
    required this.onDelete,
  });

  final FeedComment comment;
  final bool isMine;
  final VoidCallback onReply;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: insetOn(context),
              shape: BoxShape.circle,
            ),
            child: Text(
              comment.displayName.substring(0, 1).toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.deep,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      comment.displayName,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      _ago(
                        comment.createdAt,
                        Localizations.localeOf(context).languageCode,
                      ),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: ink3On(context),
                          ),
                    ),
                  ],
                ),
                MentionText(
                  comment.body,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(height: 1.35),
                ),
                Row(
                  children: [
                    TextButton(
                      onPressed: onReply,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Reply'),
                    ),
                    if (isMine)
                      Padding(
                        padding: const EdgeInsets.only(left: AppSpacing.md),
                        child: TextButton(
                          onPressed: onDelete,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            foregroundColor: AppColors.signal,
                          ),
                          child: const Text('Delete'),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Compose
// ---------------------------------------------------------------------------

Future<void> _showComposeSheet(BuildContext context, WidgetRef ref) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final controller = TextEditingController();
  XFile? photo;
  var picking = false;
  // The centres this diver works at; each is offered as a page to post as.
  final pages = await ref.read(myOperatorPagesProvider.future);
  String? asOperatorId;
  if (!context.mounted) return;

  final posted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Share a dive highlight',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            if (pages.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'POST AS',
                style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                      color: ink3On(context),
                      letterSpacing: 1,
                    ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  SoundToggleRegion(
                    child: ChoiceChip(
                      label: const Text('You'),
                      selected: asOperatorId == null,
                      onSelected: (_) {
                        AppSound.play(SoundMoment.toggle);
                        setLocal(() => asOperatorId = null);
                      },
                    ),
                  ),
                  for (final page in pages)
                    SoundToggleRegion(
                      child: ChoiceChip(
                        label: Text(page.name),
                        selected: asOperatorId == page.id,
                        onSelected: (_) {
                          AppSound.play(SoundMoment.toggle);
                          setLocal(() => asOperatorId = page.id);
                        },
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: controller,
              maxLines: 4,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'What did you see today?',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (photo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    const Icon(
                      Icons.photo_outlined,
                      size: 18,
                      color: AppColors.deep,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        photo!.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.labelSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove photo',
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () => setLocal(() => photo = null),
                    ),
                  ],
                ),
              ),
            OutlinedButton.icon(
              onPressed: picking
                  ? null
                  : () async {
                      setLocal(() => picking = true);
                      final picked = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 82,
                        maxWidth: 2000,
                      );
                      setLocal(() {
                        picking = false;
                        if (picked != null) photo = picked;
                      });
                    },
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: Text(photo == null ? 'Add a photo' : 'Change photo'),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Post'),
            ),
          ],
        ),
      ),
    ),
  );

  if (posted != true || !context.mounted) return;
  final body = controller.text.trim();
  if (body.isEmpty && photo == null) return;

  try {
    String? photoUrl;
    if (photo != null) {
      photoUrl = await ref.read(uploadsRepositoryProvider).uploadBytes(
            bytes: await photo!.readAsBytes(),
            contentType: contentTypeForPath(photo!.name),
            folder: 'feed',
          );
    }
    await ref.read(feedRepositoryProvider).createPost(
          body: body,
          photoUrl: photoUrl,
          operatorId: asOperatorId,
        );
    if (context.mounted) {
      final asPage = pages
          .where((p) => p.id == asOperatorId)
          .map((p) => p.name)
          .firstOrNull;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            asPage == null ? 'Highlight posted' : 'Posted as $asPage',
          ),
        ),
      );
    }
  } catch (error) {
    if (context.mounted) {
      AppMessenger.error(context, "Couldn't post. Try again.");
    }
  }
}
