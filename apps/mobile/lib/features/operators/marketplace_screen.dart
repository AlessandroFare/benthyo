import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/num_x.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ui_kit.dart';
import 'operator_list_screen.dart';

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
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: AsyncValueWidget(
        value: listingsAsync,
        onRetry: () => ref.invalidate(marketplaceListingsProvider),
        isEmpty: (items) => items.isEmpty,
        empty: const EmptyState(
          icon: Icons.storefront_outlined,
          title: 'No listings yet',
          subtitle: 'Gear and trips from dive operators will appear here.',
        ),
        data: (items) {
          var order = 0;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              topInset + 12,
              16,
              BottomPadding.of(context, minimum: AppSpacing.xl),
            ),
            children: [
              PageHeader(
                kicker: 'Dive operators',
                title: 'Marketplace',
                onBack: () =>
                    context.canPop() ? context.pop() : context.go('/map'),
              ),
              const SizedBox(height: 20),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ListingCard(
                    item: item,
                    onTap: () => _showDetail(context, item),
                  ).enter(context, order: order++),
                ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(
                    color: ink3On(context).withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bolt, size: 20, color: kickerOn(context)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Gear and trips from dive operators will appear here.',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 12.5,
                          color: ink2On(context),
                        ),
                      ),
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

  void _showDetail(BuildContext context, Map<String, dynamic> item) {
    final op =
        item['operator'] as Map<String, dynamic>? ?? const <String, dynamic>{};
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
              Kicker('Listing', color: kickerOn(context)),
              const SizedBox(height: 8),
              Text(
                item['title'] as String? ?? '',
                style: TextStyle(
                  fontFamily: 'Barlow Condensed',
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                  color: inkOn(ctx),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                op['name'] as String? ?? '',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 13,
                  color: ink2On(ctx),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                item['description'] as String? ?? '',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14.5,
                  height: 1.45,
                  color: inkOn(ctx),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    price.humanizedCurrency(currency.toUpperCase()),
                    style: TextStyle(
                      fontFamily: 'Barlow Condensed',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: kickerOn(context),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: AppCta(
                      label: 'View operator',
                      onTap: () {
                        final id = op['id'] as String?;
                        if (id != null) context.push('/operators/$id');
                        Navigator.pop(ctx);
                      },
                    ),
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

class _ListingCard extends StatelessWidget {
  const _ListingCard({required this.item, required this.onTap});

  final Map<String, dynamic> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final op =
        item['operator'] as Map<String, dynamic>? ?? const <String, dynamic>{};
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
    // Brand mark: harvested logo, else the website favicon, else the
    // monogram inside OperatorMark.
    final opMeta = op['metadata'] as Map<String, dynamic>?;
    var logoUrl = opMeta?['logo_url'] as String?;
    if (logoUrl == null) {
      final website = (op['website'] as String?)?.trim() ?? '';
      final host = Uri.tryParse(
        website.startsWith('http') ? website : 'https://$website',
      )?.host;
      if (host != null && host.isNotEmpty) {
        logoUrl = 'https://www.google.com/s2/favicons?domain=$host&sz=128';
      }
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          OperatorMark.fromData(name: opName, logoUrl: logoUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item['title'] as String? ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: inkOn(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12.5,
                    color: ink2On(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            price.humanizedCurrency(currency.toUpperCase()),
            style: TextStyle(
              fontFamily: 'Barlow Condensed',
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: kickerOn(context),
            ),
          ),
          Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
        ],
      ),
    );
  }
}
