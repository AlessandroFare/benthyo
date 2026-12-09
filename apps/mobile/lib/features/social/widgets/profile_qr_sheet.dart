import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/config/api_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../auth/auth_providers.dart';

/// The diver card: name, handle and a QR that opens the public profile, so two
/// divers can add each other in person. Shared as a link too.
Future<void> showProfileQrSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => const _ProfileQrSheet(),
  );
}

class _ProfileQrSheet extends ConsumerWidget {
  const _ProfileQrSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: AsyncValueWidget(
        value: profileAsync,
        data: (profile) {
          if (profile == null) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: Text('No profile yet')),
            );
          }
          final url = ApiConfig.shareLink('/u/${profile.username}');
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'DIVER CARD',
                  style: text.labelMedium?.copyWith(
                    color: ink3On(context),
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.chartPanel,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.chartRule),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            alignment: Alignment.center,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: insetOn(context),
                              shape: BoxShape.circle,
                              image: profile.avatarUrl != null
                                  ? DecorationImage(
                                      image: CachedNetworkImageProvider(profile.avatarUrl!),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: profile.avatarUrl == null
                                ? Text(
                                    profile.username.substring(0, 1)
                                        .toUpperCase(),
                                    style: text.titleMedium?.copyWith(
                                      color: AppColors.deep,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile.fullName ?? '@${profile.username}',
                                  style: text.titleLarge?.copyWith(
                                    color: AppColors.chartInk,
                                  ),
                                ),
                                Text(
                                  '@${profile.username}',
                                  style: text.labelSmall?.copyWith(
                                    color: AppColors.chartInk3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      // Always black-on-white: nothing scans a themed QR.
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        color: Colors.white,
                        child: QrImageView(
                          data: url,
                          size: 200,
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Colors.black,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Colors.black,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        url,
                        style: text.labelSmall?.copyWith(
                          color: AppColors.chartInk3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(
                        text:
                            'Dive with me on Benthyo — my logbook is at $url',
                      ),
                    ),
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('Share my card'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
