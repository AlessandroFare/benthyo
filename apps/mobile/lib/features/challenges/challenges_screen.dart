import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/ui_kit.dart';
import 'challenges_providers.dart';

class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leaderboardAsync = ref.watch(monthlyLeaderboardProvider);
    final currentUser = ref.watch(currentUserProvider);
    final monthLabel =
        DateFormat('MMMM yyyy').format(DateTime.now()).toUpperCase();
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: AsyncValueWidget(
        value: leaderboardAsync,
        onRetry: () => ref.invalidate(monthlyLeaderboardProvider),
        data: (entries) {
          var order = 0;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              topInset + 12,
              16,
              BottomPadding.of(context, minimum: AppSpacing.xl),
            ),
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppIconButton(
                    icon: Icons.arrow_back,
                    tooltip: 'Back',
                    onTap: () => context.canPop()
                        ? context.pop()
                        : context.go('/profile'),
                  ),
                  const SizedBox(height: 14),
                  Kicker('This month · $monthLabel'),
                  const SizedBox(height: 8),
                  Text(
                    'Most species\nthis month',
                    style: TextStyle(
                      fontFamily: 'Barlow Condensed',
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      height: 1.02,
                      color: inkOn(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Log dives, report sightings, climb the board. '
                    'Resets the 1st of each month.',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 14,
                      height: 1.4,
                      color: ink2On(context),
                    ),
                  ),
                ],
              ),
              if (entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: EmptyState(
                    icon: Icons.emoji_events_outlined,
                    title: 'No dives logged yet this month',
                    subtitle:
                        'Report a sighting or log a dive to appear on the leaderboard.',
                  ),
                )
              else ...[
                const SizedBox(height: 26),
                if (entries.length >= 3)
                  _Podium(
                    entries: entries.take(3).toList(),
                    currentUserId: currentUser?.id,
                  )
                else
                  for (final entry in entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: _LeaderboardRow(
                        entry: entry,
                        isCurrentUser: entry.userId == currentUser?.id,
                      ).enter(context, order: order++),
                    ),
                if (entries.length >= 3) ...[
                  const SizedBox(height: 20),
                  for (final entry in entries.skip(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: _LeaderboardRow(
                        entry: entry,
                        isCurrentUser: entry.userId == currentUser?.id,
                      ).enter(context, order: order++),
                    ),
                  const SizedBox(height: 4),
                  Center(
                    child: Text(
                      'Ranking resets each month · dive + sighting = species logged',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 12,
                        color: ink3On(context),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The gold / silver / bronze podium: 2nd — 1st — 3rd, bars growing to the
/// winner's height.
class _Podium extends StatelessWidget {
  const _Podium({required this.entries, this.currentUserId});

  final List<LeaderboardEntry> entries;
  final String? currentUserId;

  static const _heights = <int, double>{0: 96, 1: 74, 2: 62};

  @override
  Widget build(BuildContext context) {
    final order = [1, 0, 2];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final rank in order)
          Expanded(
            child: _PodiumEntry(
              entry: entries[rank],
              first: rank == 0,
              isMe: entries[rank].userId == currentUserId,
              barHeight: _heights[rank]!,
            ),
          ),
      ],
    );
  }
}

class _PodiumEntry extends StatelessWidget {
  const _PodiumEntry({
    required this.entry,
    required this.first,
    required this.isMe,
    required this.barHeight,
  });

  final LeaderboardEntry entry;
  final bool first;
  final bool isMe;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    final gradient = switch (entry.rank) {
      1 => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF7C75A), AppColors.amber],
        ),
      2 => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC9DEE2), Color(0xFFB7CFD4)],
        ),
      _ => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE2B49C), Color(0xFFD99B7E)],
        ),
    };
    final onBar =
        entry.rank == 1 ? const Color(0xFF3D2B02) : const Color(0xFF3E5B63);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 30,
            child: first
                ? const Icon(Icons.emoji_events,
                    size: 26, color: AppColors.amber)
                : null,
          ),
          _RankAvatar(
            url: entry.avatarUrl,
            username: entry.username,
            size: first ? 52 : 44,
            highlight: isMe,
          ),
          const SizedBox(height: 8),
          Text(
            entry.speciesCount.humanizedCount(),
            style: TextStyle(
              fontFamily: 'Barlow Condensed',
              fontSize: first ? 30 : 26,
              fontWeight: FontWeight.w700,
              height: 1,
              color: inkOn(context),
            ),
          ),
          const SizedBox(height: 3),
          Kicker(isMe ? 'Species · you' : 'Species', fontSize: 9),
          const SizedBox(height: 8),
          Container(
            height: barHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Text(
              '${entry.rank}',
              style: TextStyle(
                fontFamily: 'Barlow Condensed',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: onBar,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({required this.entry, required this.isCurrentUser});

  final LeaderboardEntry entry;
  final bool isCurrentUser;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
      decoration: BoxDecoration(
        color: isCurrentUser
            ? AppColors.deep.withValues(alpha: 0.10)
            : cardOn(context),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: isCurrentUser
            ? Border.all(color: AppColors.deep, width: 1.5)
            : null,
        boxShadow: isCurrentUser ? null : softShadow(context, y: 5, blur: 14),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '#${entry.rank}',
              style: TextStyle(
                fontFamily: 'Barlow Condensed',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isCurrentUser ? kickerOn(context) : ink2On(context),
              ),
            ),
          ),
          _RankAvatar(
            url: entry.avatarUrl,
            username: entry.username,
            size: 32,
            highlight: isCurrentUser,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: isCurrentUser ? kickerOn(context) : inkOn(context),
                  ),
                ),
                if (entry.newToLifelist > 0)
                  Text(
                    '+${entry.newToLifelist.humanizedCount()} new species'
                    '${isCurrentUser ? ' · you' : ''}',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 11.5,
                      color: ink2On(context),
                    ),
                  ),
              ],
            ),
          ),
          Text(
            entry.speciesCount.humanizedCount(),
            style: TextStyle(
              fontFamily: 'Barlow Condensed',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: kickerOn(context),
            ),
          ),
          const SizedBox(width: 6),
          const Kicker('Spec', fontSize: 8.5),
        ],
      ),
    );
  }
}

class _RankAvatar extends StatelessWidget {
  const _RankAvatar({
    this.url,
    required this.username,
    this.size = 40,
    this.highlight = false,
  });

  final String? url;
  final String username;
  final double size;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final initials = username.isNotEmpty ? username[0].toUpperCase() : '?';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: highlight
            ? Border.all(color: AppColors.deep, width: 2)
            : Border.all(color: Colors.white, width: 1.5),
        boxShadow: softShadow(context, y: 4, blur: 12),
      ),
      child: ClipOval(
        child: url != null
            ? AppNetworkImage(
                url!,
                cacheWidth: 160,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    _AvatarInitial(initials: initials, size: size),
              )
            : _AvatarInitial(initials: initials, size: size),
      ),
    );
  }
}

class _AvatarInitial extends StatelessWidget {
  const _AvatarInitial({required this.initials, required this.size});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: AppColors.deep,
      child: Text(
        initials,
        style: TextStyle(
          fontFamily: 'Barlow Condensed',
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
