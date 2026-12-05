import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/operator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import 'operators_providers.dart';

/// The centres this diver follows, with a search over the whole directory so a
/// centre can be found and followed. Listing every imported centre
/// alphabetically was a wall of 8,000 names with no way to reach a useful one.
class OperatorListScreen extends ConsumerStatefulWidget {
  const OperatorListScreen({super.key});

  @override
  ConsumerState<OperatorListScreen> createState() => _OperatorListScreenState();
}

class _OperatorListScreenState extends ConsumerState<OperatorListScreen> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searching = _query.isNotEmpty;
    final listAsync = searching
        ? ref.watch(operatorDirectorySearchProvider(_query))
        : ref.watch(followedOperatorsProvider);

    return AppScaffold(
      title: 'Operators',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search dive centres',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searching
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
              ),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
          ),
          Expanded(
            child: AsyncValueWidget(
              value: listAsync,
              onRetry: () => searching
                  ? ref.invalidate(operatorSearchProvider(_query))
                  : ref.invalidate(followedOperatorsProvider),
              loading: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                itemCount: 6,
                itemBuilder: (_, __) => Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: ShimmerSkeleton(
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        color:
                            Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                  ),
                ),
              ),
              isEmpty: (list) => list.isEmpty,
              empty: EmptyState(
                icon: searching ? Icons.search_off : Icons.storefront_outlined,
                title: searching
                    ? 'No centres match "$_query"'
                    : 'No centres followed yet',
                subtitle: searching
                    ? 'Try a shorter name, or search on the chart.'
                    : 'Search above for a centre, then follow it from its page.',
              ),
              data: (operators) => ListView.builder(
                padding: EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: BottomPadding.of(context, minimum: AppSpacing.sm),
                ),
                itemCount: operators.length,
                itemBuilder: (context, index) =>
                    _OperatorRow(operator: operators[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OperatorRow extends StatelessWidget {
  const _OperatorRow({required this.operator});

  final Operator operator;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // Imported names can start with a quote or an ampersand; the stamp takes
    // the first letter or digit, not that punctuation.
    final initial = operator.name.replaceFirst(RegExp(r'^[^A-Za-z0-9]+'), '');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('/operators/${operator.id}'),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outline)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: scheme.outline),
                ),
                child: Text(
                  initial.isEmpty ? '?' : initial[0].toUpperCase(),
                  style: textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      operator.name,
                      style: textTheme.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${operator.operatorType.label.toUpperCase()} · '
                      '${countryName(operator.countryCode)}',
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
