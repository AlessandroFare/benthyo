import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/dive_site.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/country_names.dart';
import '../dive_sites_providers.dart';

/// Search-and-pick a dive site. Reads `dive_sites` through
/// [diveSiteSearchProvider] so a site outside the first page of the catalogue
/// is still findable — the form dropdowns used to load a capped list, which is
/// why they only offered the alphabetical head of the table.
class SitePickerSheet extends ConsumerStatefulWidget {
  const SitePickerSheet({super.key, this.scrollController});

  final ScrollController? scrollController;

  static Future<DiveSite?> pick(BuildContext context) {
    return showModalBottomSheet<DiveSite>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 1.0,
        expand: false,
        builder: (ctx, sc) => SitePickerSheet(scrollController: sc),
      ),
    );
  }

  @override
  ConsumerState<SitePickerSheet> createState() => _SitePickerSheetState();
}

class _SitePickerSheetState extends ConsumerState<SitePickerSheet> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // An empty query used to fetch the whole catalogue and then discard it;
    // the sheet only searches once there is something to search for.
    final results =
        _query.isEmpty ? null : ref.watch(diveSiteSearchProvider(_query));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          top: AppSpacing.sm,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'DIVE SITE',
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 1.2,
              ),
            ),
            Text('Choose a dive site', style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search dive sites',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: _query.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          'Type a name or region to search the catalogue.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : results!.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(AppSpacing.lg),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (e, _) => Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Text(
                          'Could not load dive sites.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: scheme.error,
                          ),
                        ),
                      ),
                      data: (sites) {
                        if (sites.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Text(
                                'No sites match.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          );
                        }
                        final count = sites.length > 40 ? 40 : sites.length;
                        return ListView.builder(
                          controller: widget.scrollController,
                          itemCount: count,
                          itemBuilder: (context, index) {
                            final site = sites[index];
                            return ListTile(
                              title: Text(site.name),
                              subtitle: Text(
                                [site.region, countryName(site.countryCode)]
                                    .whereType<String>()
                                    .where((p) => p.isNotEmpty)
                                    .join(' · '),
                              ),
                              onTap: () => Navigator.pop(context, site),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
