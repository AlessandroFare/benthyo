import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import 'cert_cards_providers.dart';

class CertificationsScreen extends ConsumerWidget {
  const CertificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cardsAsync = ref.watch(certCardsProvider);
    final languageCode = Localizations.localeOf(context).languageCode;

    return AppScaffold(
      title: 'Certifications',
      actions: [
        IconButton(
          tooltip: 'Scan a certification card',
          icon: const Icon(Icons.add),
          onPressed: () => context.push('/cert-card'),
        ),
      ],
      body: AsyncValueWidget(
        value: cardsAsync,
        isEmpty: (cards) => cards.isEmpty,
        empty: EmptyState(
          icon: Icons.workspace_premium_outlined,
          title: 'No certification cards',
          subtitle:
              'Scan or paste a PADI/SSI card to keep the number\nand expiry date in one place.',
          actionLabel: 'Scan a card',
          onAction: () => context.push('/cert-card'),
        ),
        data: (cards) {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final attention = cards.where((card) {
            final expiry = card.expiryDate;
            if (expiry == null) return false;
            final days = expiry.difference(today).inDays;
            return days <= 60;
          }).length;

          return ListView(
            padding: EdgeInsets.only(
        bottom: BottomPadding.of(context, minimum: AppSpacing.xl),
      ),
            children: [
              if (attention > 0)
                _ExpiryNotice(
                  count: attention,
                  onScan: () => context.push('/cert-card'),
                ),
              for (final card in cards)
                _CertCardRow(card: card, languageCode: languageCode),
            ],
          );
        },
      ),
    );
  }
}

class _ExpiryNotice extends StatelessWidget {
  const _ExpiryNotice({required this.count, required this.onScan});

  final int count;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.all(AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.error),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        children: [
          Icon(Icons.schedule_outlined, size: 18, color: scheme.error),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              count == 1
                  ? 'One certification is expiring or expired.'
                  : '$count certifications are expiring or expired.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                  ),
            ),
          ),
          TextButton(onPressed: onScan, child: const Text('Add card')),
        ],
      ),
    );
  }
}

class _CertCardRow extends StatelessWidget {
  const _CertCardRow({required this.card, required this.languageCode});

  final CertCardRecord card;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final expiry = card.expiryDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = expiry?.difference(today).inDays;

    final (status, statusColor) = switch (days) {
      null => ('No expiry recorded', scheme.onSurfaceVariant),
      < 0 => ('Expired ${expiry!.formattedDate(languageCode)}', scheme.error),
      <= 60 => ('Expires in $days days', scheme.onSurface),
      _ => ('Valid to ${expiry!.formattedDate(languageCode)}', scheme.onSurfaceVariant),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.workspace_premium_outlined,
            size: 22,
            color: scheme.onSurface,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  [card.agency, card.certLevel]
                      .whereType<String>()
                      .where((value) => value.isNotEmpty)
                      .join(' · ')
                      .ifEmpty('Certification'),
                  style: textTheme.titleMedium,
                ),
                if (card.certNumber != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'No. ${card.certNumber}',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  status,
                  style: textTheme.labelSmall?.copyWith(color: statusColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
