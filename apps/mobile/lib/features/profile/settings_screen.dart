import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_info/app_version.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/config/api_config.dart';
import '../../core/offline/sync_manager.dart';
import '../../core/settings/units.dart';
import '../../core/sound/app_sound.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/sound/tap_sound_region.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/icon_chip.dart';
import '../../core/widgets/sound_toggles.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/wheel_picker_sheet.dart';
import '../auth/widgets/legal_notice.dart';
import '../auth/auth_providers.dart';
import '../dive_logs/export/download_text_native.dart'
    if (dart.library.html) '../dive_logs/export/download_text_web.dart';
import '../dive_logs/paper_logbook_providers.dart';
import '../species/species_identify_providers.dart';
import '../sync/dead_letter_banner.dart';
import 'profile_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool? _gbifOptIn;
  bool? _digestOptIn;
  bool? _conservationOptIn;
  bool? _publicLogbook;
  bool? _notifyLikes;
  bool? _notifyComments;
  bool? _notifyMentions;
  bool? _notifyFollows;
  bool? _notifyPosts;
  bool? _notifyReviews;
  bool _prefsLoading = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPrefs());
  }

  Future<void> _loadPrefs() async {
    final user = ref.read(supabaseClientProvider).auth.currentUser;
    if (user == null) return;
    try {
      final row = await ref
          .read(supabaseClientProvider)
          .from('users')
          .select(
            'gbif_export_opt_in, weekly_digest_opt_in, conservation_alerts_opt_in, '
            'public_logbook, notify_likes, notify_comments, notify_mentions, '
            'notify_follows, notify_posts, notify_reviews',
          )
          .eq('id', user.id)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _gbifOptIn = row?['gbif_export_opt_in'] as bool? ?? false;
        _digestOptIn = row?['weekly_digest_opt_in'] as bool? ?? true;
        _conservationOptIn =
            row?['conservation_alerts_opt_in'] as bool? ?? true;
        _publicLogbook = row?['public_logbook'] as bool? ?? false;
        _notifyLikes = row?['notify_likes'] as bool? ?? true;
        _notifyComments = row?['notify_comments'] as bool? ?? true;
        _notifyMentions = row?['notify_mentions'] as bool? ?? true;
        _notifyFollows = row?['notify_follows'] as bool? ?? true;
        _notifyPosts = row?['notify_posts'] as bool? ?? true;
        _notifyReviews = row?['notify_reviews'] as bool? ?? true;
        _prefsLoading = false;
      });
    } catch (_) {
      // Offline or row missing: show the switches with their defaults rather
      // than hiding the section forever.
      if (mounted) setState(() => _prefsLoading = false);
    }
  }

  /// Drains the offline queue by hand and reports what actually happened.
  /// The button used to be disabled at zero items and silent on failures, so
  /// it looked like it did nothing.
  Future<void> _syncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final manager = ref.read(syncManagerProvider);
      if (!await manager.isOnline()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text("You're offline. The queue syncs when you reconnect."),
          ),
        );
        return;
      }
      final before = await manager.pendingCount();
      final synced = await manager.syncPending();
      final left = await manager.pendingCount();
      ref.invalidate(pendingSyncCountProvider);
      ref.invalidate(pendingSyncItemsProvider);
      ref.read(syncEpochProvider.notifier).state++;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            before == 0
                ? 'Nothing to sync'
                : left == 0
                    ? 'Synced $synced ${synced == 1 ? 'item' : 'items'}'
                    : 'Synced $synced · $left still queued, will retry',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _patchPref(String field, bool value) async {
    final client = ref.read(supabaseClientProvider);
    final me = client.auth.currentUser?.id;
    if (me == null) return;
    try {
      // Written straight from the client: the `users` update policy lets the
      // row's owner, and the API's free host sleeps for a minute after idle,
      // which made every switch look broken until it woke.
      await client.from('users').update({field: value}).eq('id', me);
      ref.invalidate(userProfileProvider);
      return;
    } catch (_) {
      // fall through to the rollback below
    }
    if (!mounted) return;
    setState(() {
      if (field == 'weekly_digest_opt_in') _digestOptIn = !value;
      if (field == 'conservation_alerts_opt_in') _conservationOptIn = !value;
      if (field == 'gbif_export_opt_in') _gbifOptIn = !value;
      if (field == 'public_logbook') _publicLogbook = !value;
      if (field == 'notify_likes') _notifyLikes = !value;
      if (field == 'notify_comments') _notifyComments = !value;
      if (field == 'notify_mentions') _notifyMentions = !value;
      if (field == 'notify_follows') _notifyFollows = !value;
      if (field == 'notify_posts') _notifyPosts = !value;
      if (field == 'notify_reviews') _notifyReviews = !value;
    });
    AppSound.play(SoundMoment.error);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not save preference')),
    );
  }

  /// One per-type notification switch: optimistic, rolled back by [_patchPref].
  Widget _notifyRow(
    String title,
    String field,
    bool? value,
    void Function(bool) assign,
  ) {
    return _ChartRow(
      title: title,
      onTap: value == null
          ? null
          : () {
              assign(!value);
              _patchPref(field, !value);
            },
      trailing: SoundSwitch(
        value: value ?? true,
        onChanged: value == null
            ? null
            : (v) {
                assign(v);
                _patchPref(field, v);
              },
      ),
    );
  }

  Future<void> _setPhotoConsent(bool value) async {
    final notifier = ref.read(photoIdentifyConsentProvider.notifier);
    if (value) {
      await notifier.grant();
    } else {
      await notifier.revoke();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          value
              ? 'Photo identification consent granted'
              : 'Photo identification consent withdrawn',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(settingsProvider);
    final soundOn = ref.watch(soundEnabledProvider);
    final pendingAsync = ref.watch(pendingSyncCountProvider);
    final pendingItemsAsync = ref.watch(pendingSyncItemsProvider);

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + 12,
          bottom: BottomPadding.of(context),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PageHeader(
              kicker: 'App',
              title: 'Settings',
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/profile'),
            ),
          ),
          const SizedBox(height: 8),
          const DeadLetterBanner(),
          const SectionHeader(title: 'Appearance'),
          RadioGroup<AppThemeMode>(
            groupValue: themeMode,
            onChanged: (mode) {
              if (mode != null) {
                // Tapping the Radio itself does not reach the row's onTap.
                AppSound.play(SoundMoment.toggle);
                ref.read(settingsProvider.notifier).setThemeMode(mode);
              }
            },
            child: Column(
              children: AppThemeMode.values
                  .map(
                    (mode) => _ChartRow(
                      key: ValueKey('theme_${mode.name}'),
                      title:
                          mode.name[0].toUpperCase() + mode.name.substring(1),
                      onTap: () => ref
                          .read(settingsProvider.notifier)
                          .setThemeMode(mode),
                      trailing: Radio<AppThemeMode>(value: mode),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
          _ChartRow(
            icon: Icons.straighten,
            title: 'Measurement system',
            subtitle: ref.watch(unitSystemProvider) == UnitSystem.metric
                ? 'Metric · metres, bar, °C'
                : 'Imperial · feet, psi, °F',
            onTap: () async {
              final picked = await showOptionSheet<UnitSystem>(
                context: context,
                title: 'Measurement system',
                options: UnitSystem.values,
                selected: ref.read(unitSystemProvider),
                labelBuilder: (system) => system == UnitSystem.metric
                    ? 'Metric · m, bar, °C'
                    : 'Imperial · ft, psi, °F',
              );
              if (picked != null) {
                await ref.read(unitSystemProvider.notifier).select(picked);
              }
            },
          ),
          const SectionHeader(title: 'Feedback'),
          _ChartRow(
            icon: Icons.volume_up_outlined,
            title: 'Sounds',
            subtitle: 'A soft click on taps, toggles and alerts',
            onTap: () => ref.read(soundEnabledProvider.notifier).set(!soundOn),
            trailing: SoundSwitch(
              value: soundOn,
              onChanged: (v) => ref.read(soundEnabledProvider.notifier).set(v),
            ),
          ),
          const SectionHeader(title: 'Offline sync'),
          AsyncValueWidget(
            value: pendingAsync,
            data: (count) => _ChartRow(
              icon: Icons.sync_outlined,
              title: 'Pending changes',
              subtitle: count == 0 ? 'Up to date' : '$count items in queue',
              trailing: AppChip(
                label: _syncing ? 'Syncing…' : 'Sync now',
                leading: _syncing
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
                onTap: _syncing ? null : _syncNow,
              ),
            ),
          ),
          AsyncValueWidget(
            value: pendingItemsAsync,
            data: (items) {
              if (items.isEmpty) return const SizedBox.shrink();
              return Column(
                children: items
                    .map(
                      (item) => _ChartRow(
                        dense: true,
                        icon: item.type == SyncEntityType.diveLog
                            ? Icons.menu_book_outlined
                            : Icons.visibility_outlined,
                        title: item.type == SyncEntityType.diveLog
                            ? 'Dive log'
                            : 'Sighting',
                        subtitle: 'Queued ${item.createdAt.toLocal()} · '
                            '${item.operation.name}',
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SectionHeader(title: 'Notifications & data'),
          if (!_prefsLoading) ...[
            _ChartRow(
              title: 'Weekly email digest',
              onTap: () {
                final v = !(_digestOptIn ?? true);
                setState(() => _digestOptIn = v);
                _patchPref('weekly_digest_opt_in', v);
              },
              trailing: SoundSwitch(
                value: _digestOptIn ?? true,
                onChanged: (v) {
                  setState(() => _digestOptIn = v);
                  _patchPref('weekly_digest_opt_in', v);
                },
              ),
            ),
            _ChartRow(
              title: 'Conservation alerts',
              subtitle: 'CR/EN species near your dive regions',
              onTap: () {
                final v = !(_conservationOptIn ?? true);
                setState(() => _conservationOptIn = v);
                _patchPref('conservation_alerts_opt_in', v);
              },
              trailing: SoundSwitch(
                value: _conservationOptIn ?? true,
                onChanged: (v) {
                  setState(() => _conservationOptIn = v);
                  _patchPref('conservation_alerts_opt_in', v);
                },
              ),
            ),
            _ChartRow(
              title: 'GBIF export opt-in',
              subtitle: 'Share verified sightings with GBIF',
              onTap: () {
                final v = !(_gbifOptIn ?? false);
                setState(() => _gbifOptIn = v);
                _patchPref('gbif_export_opt_in', v);
              },
              trailing: SoundSwitch(
                value: _gbifOptIn ?? false,
                onChanged: (v) {
                  setState(() => _gbifOptIn = v);
                  _patchPref('gbif_export_opt_in', v);
                },
              ),
            ),
            _ChartRow(
              icon: Icons.cloud_upload_outlined,
              title: 'Push GBIF export now',
              onTap: () async {
                final token = ref
                    .read(supabaseClientProvider)
                    .auth
                    .currentSession
                    ?.accessToken;
                if (token == null) return;
                final res = await http.post(
                  Uri.parse('${ApiConfig.baseUrl}/users/me/gbif-export'),
                  headers: {'Authorization': 'Bearer $token'},
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        res.statusCode >= 200 && res.statusCode < 300
                            ? 'Export batch queued'
                            : 'Enable GBIF opt-in first',
                      ),
                    ),
                  );
                }
              },
            ),
          ],
          const _PaperLogbookSection(),
          if (!_prefsLoading) ...[
            const SectionHeader(title: 'In-app notifications'),
            _ChartRow(
              icon: Icons.inbox_outlined,
              title: 'Open notifications',
              onTap: () => context.push('/notifications'),
            ),
            _notifyRow(
              'Likes on my posts',
              'notify_likes',
              _notifyLikes,
              (v) => setState(() => _notifyLikes = v),
            ),
            _notifyRow(
              'Comments and replies',
              'notify_comments',
              _notifyComments,
              (v) => setState(() => _notifyComments = v),
            ),
            _notifyRow(
              'Mentions of me',
              'notify_mentions',
              _notifyMentions,
              (v) => setState(() => _notifyMentions = v),
            ),
            _notifyRow(
              'New followers',
              'notify_follows',
              _notifyFollows,
              (v) => setState(() => _notifyFollows = v),
            ),
            _notifyRow(
              'Highlights from people I follow',
              'notify_posts',
              _notifyPosts,
              (v) => setState(() => _notifyPosts = v),
            ),
            _notifyRow(
              'Decisions on my suggestions and claims',
              'notify_reviews',
              _notifyReviews,
              (v) => setState(() => _notifyReviews = v),
            ),
          ],
          const SectionHeader(title: 'Privacy'),
          Builder(
            builder: (context) {
              final consent = ref.watch(photoIdentifyConsentProvider);
              return _ChartRow(
                icon: Icons.photo_camera_outlined,
                title: 'Photo identification consent',
                subtitle: consent == true
                    ? 'On · photos go to Groq and iNaturalist'
                    : 'Off · photos stay on the device',
                onTap:
                    consent == null ? null : () => _setPhotoConsent(!consent),
                trailing: SoundSwitch(
                  value: consent ?? false,
                  onChanged: consent == null
                      ? null
                      : (value) => _setPhotoConsent(value),
                ),
              );
            },
          ),
          _ChartRow(
            icon: Icons.public_outlined,
            title: 'Public logbook',
            subtitle: _publicLogbook == true
                ? 'On \u00b7 a shared dive opens for anyone with the link'
                : 'Off \u00b7 shared dive links need a signed-in diver',
            onTap: _publicLogbook == null
                ? null
                : () => _patchPref('public_logbook', !_publicLogbook!),
            trailing: SoundSwitch(
              value: _publicLogbook ?? false,
              onChanged: _publicLogbook == null
                  ? null
                  : (value) => _patchPref('public_logbook', value),
            ),
          ),
          const SectionHeader(title: 'Tools'),
          _ChartRow(
            icon: Icons.military_tech_outlined,
            title: 'Badges',
            subtitle: 'Everything you can unlock, and what you have',
            onTap: () => context.push('/badges'),
          ),
          _ChartRow(
            icon: Icons.speed_outlined,
            title: 'Quick log dive',
            onTap: () => context.push('/dive-logs/quick'),
          ),
          _ChartRow(
            icon: Icons.workspace_premium_outlined,
            title: 'Certifications & expiry',
            onTap: () => context.push('/certifications'),
          ),
          _ChartRow(
            icon: Icons.badge_outlined,
            title: 'Scan certification card',
            onTap: () => context.push('/cert-card'),
          ),
          _ChartRow(
            icon: Icons.quiz_outlined,
            title: 'Species ID quiz',
            onTap: () => context.push('/species/quiz'),
          ),
          _ChartRow(
            icon: Icons.bluetooth_outlined,
            title: 'BLE dive computer sync',
            onTap: () => context.push('/dive-logs/ble'),
          ),
          _ChartRow(
            icon: Icons.dynamic_feed_outlined,
            title: 'Dive social feed',
            onTap: () => context.push('/feed'),
          ),
          _ChartRow(
            icon: Icons.storefront_outlined,
            title: 'Operator marketplace',
            onTap: () => context.push('/marketplace'),
          ),
          _ChartRow(
            icon: Icons.medical_information_outlined,
            title: 'Medical statement',
            onTap: () => context.push('/medical'),
          ),
          const SectionHeader(title: 'Diving'),
          _ChartRow(
            icon: Icons.sign_language_outlined,
            title: 'Dive signals review',
            subtitle: 'Hand signals, knots and species gestures',
            onTap: () => context.push('/signals'),
          ),
          _ChartRow(
            icon: Icons.waving_hand_outlined,
            title: 'Dive level & first step',
            subtitle: 'Answer again; the chart re-centres on what you can dive',
            onTap: () => context.push('/onboarding'),
          ),
          const SectionHeader(title: 'About'),
          _ChartRow(
            icon: Icons.info_outline,
            title: 'About Benthyo',
            subtitle: ref.watch(appVersionProvider).when(
                  data: (info) =>
                      'Version ${info.version} (${info.buildNumber})',
                  loading: () => 'Version',
                  error: (_, __) => 'Version',
                ),
            onTap: () async {
              final info = await ref.read(appVersionProvider.future);
              if (!context.mounted) return;
              showAboutDialog(
                context: context,
                applicationName: 'Benthyo',
                applicationVersion: '${info.version} (${info.buildNumber})',
                applicationLegalese:
                    'A dive logbook and marine-life map for scuba divers.\n'
                    'MIT license.',
                children: const [
                  SizedBox(height: 12),
                  Text(
                    'Benthyo lets you log dives, discover sites, and record '
                    'marine species sightings — data that feeds a GBIF-exportable '
                    'observation layer with contributor attribution.',
                  ),
                ],
              );
            },
          ),
          _ChartRow(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy Policy',
            onTap: () => _openLegal(context, '/privacy'),
          ),
          _ChartRow(
            icon: Icons.gavel_outlined,
            title: 'Terms & community rules',
            subtitle: 'Zero tolerance for abusive content',
            onTap: () => _openLegal(context, '/terms'),
          ),
          const SectionHeader(title: 'Account'),
          _ChartRow(
            icon: Icons.file_download_outlined,
            title: 'Download my data (GDPR)',
            subtitle: 'Receive a JSON file with everything we store about you',
            onTap: () => _downloadData(context, ref),
          ),
          _ChartRow(
            icon: Icons.delete_forever_outlined,
            title: 'Delete my account',
            subtitle:
                'Permanently removes your account, sightings, and dive logs.',
            destructive: true,
            onTap: () => _deleteAccount(context, ref),
          ),
          const VersionIndicator(),
        ],
      ),
    );
  }

  Future<void> _openLegal(BuildContext context, String path) =>
      openLegalPage(context, path);

  Future<void> _downloadData(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final session = ref.read(supabaseClientProvider).auth.currentSession;
    if (session == null) return;
    try {
      final res = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/users/me/export'),
        headers: {'Authorization': 'Bearer ${session.accessToken}'},
      );
      if (!context.mounted) return;
      if (res.statusCode == 200) {
        // The web has no temp directory and no share sheet: hand the file to
        // the browser instead, or the button does nothing.
        if (kIsWeb) {
          downloadTextFile('benthyo_export.json', res.body, 'application/json');
          return;
        }
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/benthyo_export.json');
        await file.writeAsString(res.body, flush: true);
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'application/json')],
            subject: 'benthyo_export.json',
          ),
        );
      } else {
        AppMessenger.errorWithMessenger(
          messenger,
          "Export didn't work. Try again.",
        );
      }
    } catch (e) {
      AppMessenger.errorWithMessenger(
        messenger,
        "Export didn't work. Check your connection and try again.",
      );
    }
  }

  Future<void> _deleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmController = TextEditingController();
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Theme.of(ctx).colorScheme.surfaceContainerHighest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          title: const Text('Delete your account?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This is permanent. All your dives, sightings, photos, and '
                'personal data will be removed from Benthyo.',
              ),
              const SizedBox(height: 12),
              const Text(
                'Type DELETE to confirm:',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: confirmController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'DELETE',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('cancel'),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
                foregroundColor: Theme.of(ctx).colorScheme.onError,
              ),
              onPressed: () =>
                  Navigator.of(ctx).pop(confirmController.text.trim()),
              child: const Text('Delete forever'),
            ),
          ],
        );
      },
    );

    if (result == null || result != 'DELETE') return;
    if (!context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final session = ref.read(supabaseClientProvider).auth.currentSession;
    if (session == null) return;
    final res = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/users/me'),
      headers: {
        'Authorization': 'Bearer ${session.accessToken}',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'confirm': 'DELETE MY ACCOUNT',
        if (session.user.appMetadata['provider'] == 'apple' &&
            session.providerRefreshToken != null)
          'apple_refresh_token': session.providerRefreshToken,
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      // Sign out and send the user back to the login screen. Use the
      // repository so the offline queue is wiped like every other
      // sign-out path.
      await ref.read(authRepositoryProvider).signOut();
      if (!context.mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Your account has been deleted.')),
      );
      context.go('/login');
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text('Deletion failed: HTTP ${res.statusCode}')),
      );
    }
  }
}

/// One ruled settings row: ink icon, title, optional subtitle, trailing
/// control or chevron. The rule is the row's only container.
class _ChartRow extends StatelessWidget {
  const _ChartRow({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.dense = false,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // A row whose trailing control is a switch, checkbox or radio chooses a
    // value: its body plays the toggle moment, and the control plays its own.
    final choosesValue = trailing is SoundSwitch ||
        trailing is SoundCheckbox ||
        trailing is Radio;

    final row = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: choosesValue && onTap != null
            ? () {
                AppSound.play(SoundMoment.toggle);
                onTap!();
              }
            : onTap,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: dense ? AppSpacing.sm : 12,
          ),
          decoration: BoxDecoration(
            color: cardOn(context),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            boxShadow: Theme.of(context).brightness == Brightness.dark
                ? null
                : softShadow(context, y: 5, blur: 14),
            border: Theme.of(context).brightness == Brightness.dark
                ? Border.all(color: ruleOn(context))
                : null,
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                IconChip(
                  child: Icon(
                    icon,
                    size: 18,
                    color: destructive ? scheme.error : scheme.secondary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: textTheme.bodyLarge?.copyWith(
                        color: destructive ? scheme.error : scheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.sm),
                trailing!,
              ] else if (onTap != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return choosesValue ? SoundToggleRegion(child: row) : row;
  }
}

/// The dives a diver already has on paper. Numbering and lifetime totals start
/// from here, so nobody retypes a count they have written down at home.
class _PaperLogbookSection extends ConsumerWidget {
  const _PaperLogbookSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paper = ref.watch(paperLogbookProvider).valueOrNull;
    final value = paper ?? PaperLogbook.empty;
    final hours = (value.priorBottomTimeMinutes / 60).round();

    Future<void> edit({
      required String title,
      required int initial,
      required Future<void> Function(int) onSave,
    }) async {
      final picked = await showWheelPickerSheet<int>(
        context: context,
        title: title,
        values: List.generate(2001, (i) => i),
        initialValue: initial > 2000 ? 2000 : initial,
        labelBuilder: (v) => '$v',
      );
      if (picked != null) await onSave(picked);
    }

    final repo = ref.read(paperLogbookRepositoryProvider);

    return Column(
      children: [
        const SectionHeader(title: 'Paper logbook'),
        _ChartRow(
          title: 'Dives before Benthyo',
          subtitle: value.priorDives == 0
              ? 'None - numbering starts at 1'
              : '${value.priorDives} dives',
          onTap: paper == null
              ? null
              : () => edit(
                    title: 'Dives before Benthyo',
                    initial: value.priorDives,
                    onSave: (v) => repo.save(
                      priorDives: v,
                      priorBottomTimeMinutes: value.priorBottomTimeMinutes,
                    ),
                  ),
        ),
        _ChartRow(
          title: 'Bottom time before Benthyo',
          subtitle: value.priorBottomTimeMinutes == 0 ? 'None' : '$hours h',
          onTap: paper == null
              ? null
              : () => edit(
                    title: 'Hours before Benthyo',
                    initial: hours,
                    onSave: (v) => repo.save(
                      priorDives: value.priorDives,
                      priorBottomTimeMinutes: v * 60,
                    ),
                  ),
        ),
      ],
    );
  }
}
