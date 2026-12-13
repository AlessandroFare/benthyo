import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/settings/saved_sites.dart';
import '../../core/settings/units.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/site_thumb.dart';
import '../../core/widgets/ui_kit.dart';
import 'dive_sites_providers.dart';
import 'site_hero.dart';

class SavedSitesScreen extends ConsumerWidget {
  const SavedSitesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sitesAsync = ref.watch(savedDiveSitesProvider);
    final units = ref.watch(unitsProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: AsyncValueWidget(
        value: sitesAsync,
        onRetry: () => ref.invalidate(savedDiveSitesProvider),
        data: (list) {
          return RefreshIndicator(
            color: Theme.of(context).colorScheme.secondary,
            onRefresh: () async {
              await HapticFeedback.selectionClick();
              ref.invalidate(savedDiveSitesProvider);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                topInset + 12,
                16,
                BottomPadding.of(context, minimum: AppSpacing.xl),
              ),
              children: [
                PageHeader(
                  kicker: 'Bookmarks',
                  title: 'Saved sites',
                  onBack: () =>
                      context.canPop() ? context.pop() : context.go('/map'),
                ),
                const SizedBox(height: 20),
                if (list.isEmpty)
                  EmptyState(
                    mascot: MascotMood.idle,
                    title: 'No saved sites',
                    subtitle:
                        'Open a dive site and tap the bookmark\nto keep it here for later.',
                    actionLabel: 'Explore the map',
                    onAction: () => context.go('/map'),
                  )
                else ...[
                  for (var i = 0; i < list.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        key: ValueKey(list[i].id),
                        padding: const EdgeInsets.all(10),
                        onTap: () => context.push('/dive-sites/${list[i].id}'),
                        child: Row(
                          children: [
                            SiteThumb(
                              siteType: list[i].siteType,
                              imageUrl: siteThumbImageUrl(list[i]),
                              width: 58,
                              height: 58,
                              radius: 14,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    list[i].name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Barlow',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: inkOn(context),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${list[i].region ?? countryName(list[i].countryCode)}'
                                    ' · ${units.depthRange(list[i].depthMin, list[i].depthMax)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Barlow',
                                      fontSize: 12.5,
                                      color: ink2On(context),
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: AppBadge(
                                      label:
                                          '${list[i].siteType.name[0].toUpperCase()}'
                                          '${list[i].siteType.name.substring(1)}',
                                      icon: Icons.waves,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove from saved sites',
                              icon: const Icon(Icons.bookmark),
                              color: Theme.of(context).colorScheme.secondary,
                              onPressed: () => ref
                                  .read(savedSitesProvider.notifier)
                                  .toggle(list[i].id),
                            ),
                          ],
                        ),
                      ).enter(context, order: i),
                    ),
                  const SizedBox(height: 8),
                  AppGhostButton(
                    label: 'Explore the map',
                    icon: Icons.explore_outlined,
                    onTap: () => context.go('/map'),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
