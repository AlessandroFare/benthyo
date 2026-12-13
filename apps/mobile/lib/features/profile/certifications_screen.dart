import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ui_kit.dart';
import 'cert_cards_providers.dart';

class CertificationsScreen extends ConsumerWidget {
  const CertificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cardsAsync = ref.watch(certCardsProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: AsyncValueWidget(
        value: cardsAsync,
        onRetry: () => ref.invalidate(certCardsProvider),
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
            return expiry.difference(today).inDays <= 60;
          }).length;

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
                kicker: 'Diver records',
                title: 'Certifications',
                subtitle: 'Numbers and expiry dates, always with you.',
                onBack: () =>
                    context.canPop() ? context.pop() : context.go('/map'),
                actions: [
                  AppIconButton(
                    icon: Icons.photo_camera_outlined,
                    tooltip: 'Scan a card',
                    onTap: () => context.push('/cert-card'),
                  ),
                  AppIconButton(
                    icon: Icons.add,
                    tooltip: 'Add a card',
                    onTap: () => context.push('/cert-card'),
                  ),
                ],
              ),
              if (attention > 0) ...[
                const SizedBox(height: 16),
                _ExpiryNotice(
                  count: attention,
                  onScan: () => context.push('/cert-card'),
                ),
              ],
              const SizedBox(height: 16),
              for (var i = 0; i < cards.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: (i == 0
                          ? _CertHero(
                              card: cards[i],
                              languageCode: languageCode,
                            )
                          : _CertRow(
                              card: cards[i],
                              languageCode: languageCode,
                            ))
                      .enter(context, order: order++),
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: AppGhostButton(
                      icon: Icons.photo_camera_outlined,
                      label: 'Scan a card',
                      onTap: () => context.push('/cert-card'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppGhostButton(
                      icon: Icons.edit_outlined,
                      label: 'Add manually',
                      onTap: () => context.push('/cert-card'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// `(tone, label)` for a card's expiry state.
(BadgeTone, String) _expiryStatus(DateTime? expiry, String languageCode) {
  if (expiry == null) return (BadgeTone.neutral, 'No expiry');
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final days = expiry.difference(today).inDays;
  if (days < 0)
    return (BadgeTone.error, 'Expired ${expiry.formattedDate(languageCode)}');
  if (days <= 60) return (BadgeTone.warn, 'Expires in $days days');
  return (BadgeTone.ok, 'Valid to ${expiry.formattedDate(languageCode)}');
}

class _ExpiryNotice extends StatelessWidget {
  const _ExpiryNotice({required this.count, required this.onScan});

  final int count;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.warnBg,
        borderRadius: BorderRadius.circular(AppRadius.cta),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule_outlined, size: 21, color: AppColors.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              count == 1
                  ? 'One certification is expiring — renew with your centre.'
                  : '$count certifications are expiring — renew with your centre.',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.warn,
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onScan,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                'Scan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.warn,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The first card is the wallet-sized certificate of the mockup: deep water,
/// agency, level and the validity chip.
class _CertHero extends StatelessWidget {
  const _CertHero({required this.card, required this.languageCode});

  final CertCardRecord card;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final (tone, label) = _expiryStatus(card.expiryDate, languageCode);
    // Photo wallet card: the grouper under a deep-water scrim, shadow kept.
    // Photo: NOAA Fisheries (PD), Wikimedia Commons.
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.20),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/heroes/certs-grouper.jpg',
                fit: BoxFit.cover,
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.abyss.withValues(alpha: 0.55),
                      AppColors.abyss.withValues(alpha: 0.85),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Kicker(
            card.agency?.isEmpty ?? true ? 'Certification' : card.agency!,
            color: AppColors.cyan,
          ),
          const SizedBox(height: 6),
          Text(
            card.certLevel?.isEmpty ?? true ? 'Certification' : card.certLevel!,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              height: 1.05,
              color: Colors.white,
            ),
          ),
          if (card.certNumber != null) ...[
            const SizedBox(height: 4),
            Text(
              'No. ${card.certNumber}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.mint,
              ),
            ),
          ],
          const SizedBox(height: 14),
          AppBadge(label: label, tone: tone),
        ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CertRow extends StatelessWidget {
  const _CertRow({required this.card, required this.languageCode});

  final CertCardRecord card;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final (tone, label) = _expiryStatus(card.expiryDate, languageCode);
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Kicker(
                  card.agency?.isEmpty ?? true ? 'Certification' : card.agency!,
                  color: ink2On(context),
                ),
                const SizedBox(height: 5),
                Text(
                  card.certLevel?.isEmpty ?? true
                      ? 'Certification'
                      : card.certLevel!,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    height: 1.05,
                    color: inkOn(context),
                  ),
                ),
                if (card.certNumber != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    'No. ${card.certNumber}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: ink2On(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          AppBadge(label: label, tone: tone),
        ],
      ),
    );
  }
}
