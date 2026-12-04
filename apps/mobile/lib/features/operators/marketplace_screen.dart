import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/num_x.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';

final marketplaceListingsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final res =
      await http.get(Uri.parse('${ApiConfig.baseUrl}/marketplace/listings'));
  if (res.statusCode != 200) {
    throw Exception('Failed to load marketplace listings (${res.statusCode})');
  }
  final body = jsonDecode(res.body);
  return body is List
      ? body.cast<Map<String, dynamic>>()
      : ((body as Map<String, dynamic>)['data'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
});

class MarketplaceScreen extends ConsumerWidget {
  const MarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listingsAsync = ref.watch(marketplaceListingsProvider);

    return AppScaffold(
      title: 'Marketplace',
      body: AsyncValueWidget(
        value: listingsAsync,
        isEmpty: (items) => items.isEmpty,
        empty: const EmptyState(
          icon: Icons.storefront_outlined,
          title: 'No listings yet',
          subtitle: 'Gear and trips from dive operators will appear here.',
        ),
        data: (items) {
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            itemCount: items.length,
            separatorBuilder: (_, __) => Divider(
              height: 1,
              color: scheme.outlineVariant,
            ),
            itemBuilder: (context, index) {
              final item = items[index];
              final op =
                  item['operator'] as Map<String, dynamic>? ??
                      const <String, dynamic>{};
              final opName = op['name'] as String? ?? 'Operator';
              final price = (item['price_cents'] as num? ?? 0) / 100;
              final currency = item['currency'] as String? ?? 'EUR';
              final meta = [
                opName,
                if ((item['listing_type'] as String?)?.isNotEmpty == true)
                  item['listing_type'] as String,
                if ((item['region'] as String?)?.isNotEmpty == true)
                  item['region'] as String
                else if ((op['country_code'] as String?)?.isNotEmpty == true)
                  countryName(op['country_code'] as String),
              ].join(' · ');

              return InkWell(
                onTap: () => _showDetail(context, item),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius:
                              BorderRadius.circular(AppRadius.sm),
                          border: Border.all(color: scheme.outline),
                        ),
                        child: Text(
                          opName.isEmpty
                              ? 'O'
                              : opName.substring(0, 1).toUpperCase(),
                          style: textTheme.titleMedium?.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['title'] as String? ?? '',
                              style: textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              meta,
                              style: textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            price.humanizedCurrency(currency.toUpperCase()),
                            style: textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showDetail(BuildContext context, Map<String, dynamic> item) {
    final op =
        item['operator'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final price = (item['price_cents'] as num? ?? 0) / 100;
    final currency = item['currency'] as String? ?? 'EUR';

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ).copyWith(
            bottom: BottomPadding.of(ctx, minimum: AppSpacing.lg),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'LISTING',
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                item['title'] as String? ?? '',
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                op['name'] as String? ?? '',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                item['description'] as String? ?? '',
                style: textTheme.bodyMedium?.copyWith(height: 1.45),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Text(
                    price.humanizedCurrency(currency.toUpperCase()),
                    style: textTheme.titleMedium,
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () {
                      final id = op['id'] as String?;
                      if (id != null) context.push('/operators/$id');
                      Navigator.pop(ctx);
                    },
                    child: const Text('View operator'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
