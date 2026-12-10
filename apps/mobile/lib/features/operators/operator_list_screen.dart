import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/operator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ui_kit.dart';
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
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() => _query = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final searching = _query.isNotEmpty;
    final listAsync = searching
        ? ref.watch(operatorDirectorySearchProvider(_query))
        : ref.watch(followedOperatorsProvider);

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              4,
            ),
            child: PageHeader(
              kicker: 'Dive centres',
              title: 'Operators',
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/profile'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: inkOn(context),
              ),
              decoration: InputDecoration(
                hintText: 'Search dive centres',
                hintStyle: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 16,
                  color: ink3On(context),
                ),
                prefixIcon: const Icon(Icons.search, color: AppColors.deep),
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
                filled: true,
                fillColor: cardOn(context),
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
                border: _searchBorder(ruleOn(context)),
                enabledBorder: _searchBorder(ruleOn(context)),
                focusedBorder: _searchBorder(AppColors.deep),
              ),
              onChanged: _onQueryChanged,
            ),
          ),
          Expanded(
            child: AsyncValueWidget(
              value: listAsync,
              onRetry: () => searching
                  ? ref.invalidate(operatorDirectorySearchProvider(_query))
                  : ref.invalidate(followedOperatorsProvider),
              loading: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                itemCount: 6,
                itemBuilder: (_, __) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
                  child: ShimmerSkeleton(
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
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
              data: (operators) => RefreshIndicator(
                color: Theme.of(context).colorScheme.secondary,
                onRefresh: () async {
                  await HapticFeedback.selectionClick();
                  if (searching) {
                    ref.invalidate(operatorDirectorySearchProvider(_query));
                  } else {
                    ref.invalidate(followedOperatorsProvider);
                  }
                },
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(
                    top: AppSpacing.sm,
                    bottom: BottomPadding.of(context, minimum: AppSpacing.xl),
                  ),
                  itemCount: operators.length,
                  itemBuilder: (context, index) => _OperatorRow(
                    operator: operators[index],
                  ).enter(context, order: index),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  OutlineInputBorder _searchBorder(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: BorderSide(color: color, width: 1.5),
      );
}

/// A centre's brand mark at list size: its logo when one resolves, else the
/// initial tile the catalogue has always used. The generated tile is the
/// floor, never an empty slot — same contract as the site hero cascade.
class OperatorMark extends StatelessWidget {
  const OperatorMark({super.key, required this.operator, this.size = 42})
      : _name = null,
        _logoUrl = null;

  /// For rows that carry only an operator name + embed (marketplace API):
  /// same mark, logo resolved by the caller.
  const OperatorMark.fromData({
    super.key,
    required String name,
    required String? logoUrl,
    this.size = 42,
  })  : operator = null,
        _name = name,
        _logoUrl = logoUrl;

  final Operator? operator;
  final String? _name;
  final String? _logoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final name = _name ?? operator!.name;
    // Imported names can start with a quote or an ampersand; the stamp takes
    // the first letter or digit, not that punctuation.
    final initial = name.replaceFirst(RegExp(r'^[^A-Za-z0-9]+'), '');
    final monogram = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.water,
        borderRadius: BorderRadius.circular(size * 0.31),
      ),
      child: Text(
        initial.isEmpty ? '?' : initial[0].toUpperCase(),
        style: TextStyle(
          fontFamily: 'Barlow Condensed',
          fontSize: size * 0.48,
          fontWeight: FontWeight.w700,
          color: kickerOn(context),
        ),
      ),
    );
    final logo = _logoUrl ?? operator!.logoUrl;
    if (logo == null) return monogram;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.31),
      child: Container(
        width: size,
        height: size,
        color: cardOn(context),
        child: AppNetworkImage(
          logo,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => monogram,
        ),
      ),
    );
  }
}

class _OperatorRow extends StatelessWidget {
  const _OperatorRow({required this.operator});

  final Operator operator;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
      child: AppCard(
        onTap: () => context.push('/operators/${operator.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            OperatorMark(operator: operator),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    operator.name,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: inkOn(context),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Kicker(
                    '${operator.operatorType.label} · '
                    '${countryName(operator.countryCode)}',
                    color: ink3On(context),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
          ],
        ),
      ),
    );
  }
}
