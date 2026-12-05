import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../operators_providers.dart';

/// Search-and-pick a dive centre. Reads the whole `operators` table through
/// [operatorSearchProvider], so an imported centre past the first page is
/// still findable. The old dive-log field loaded a capped list that only held
/// the hand-entered centres.
class OperatorPickerSheet extends ConsumerStatefulWidget {
  const OperatorPickerSheet({super.key, this.scrollController});

  final ScrollController? scrollController;

  static Future<OperatorMapPoint?> pick(BuildContext context) {
    return showModalBottomSheet<OperatorMapPoint>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 1.0,
        expand: false,
        builder: (ctx, sc) => OperatorPickerSheet(scrollController: sc),
      ),
    );
  }

  @override
  ConsumerState<OperatorPickerSheet> createState() =>
      _OperatorPickerSheetState();
}

class _OperatorPickerSheetState extends ConsumerState<OperatorPickerSheet> {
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
    final results = ref.watch(operatorSearchProvider(_query));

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
              'DIVE CENTRE',
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 1.2,
              ),
            ),
            Text('Choose a dive centre', style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search dive centres',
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
                          'Type a centre name to search the directory.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : results.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(AppSpacing.lg),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (e, _) => Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Text(
                          'Could not load dive centres.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: scheme.error,
                          ),
                        ),
                      ),
                      data: (centres) {
                        if (centres.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Text(
                                'No centres match.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          );
                        }
                        return ListView.builder(
                          controller: widget.scrollController,
                          itemCount: centres.length,
                          itemBuilder: (context, index) {
                            final centre = centres[index];
                            return ListTile(
                              leading: const Icon(Icons.storefront_outlined),
                              title: Text(centre.name),
                              onTap: () => Navigator.pop(context, centre),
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