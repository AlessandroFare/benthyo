import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_client.dart';
import '../../../core/theme/app_theme.dart';

/// Search the diver directory by username or name and pick one.
///
/// The old flow asked for an exact username in a text dialog, so a diver had
/// to know it by heart and any typo failed. This resolves partial input
/// against the public `users` table instead.
class DiverSearchSheet extends ConsumerStatefulWidget {
  const DiverSearchSheet({
    super.key,
    this.scrollController,
    this.kicker = 'MESSAGE',
    this.title = 'Find a diver',
  });

  final ScrollController? scrollController;
  final String kicker;
  final String title;

  static Future<String?> pick(
    BuildContext context, {
    String kicker = 'MESSAGE',
    String title = 'Find a diver',
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 1.0,
        expand: false,
        builder: (ctx, sc) => DiverSearchSheet(
          scrollController: sc,
          kicker: kicker,
          title: title,
        ),
      ),
    );
  }

  @override
  ConsumerState<DiverSearchSheet> createState() => _DiverSearchSheetState();
}

class _DiverSearchSheetState extends ConsumerState<DiverSearchSheet> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _loading = false;
  List<Map<String, dynamic>> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      _search(value.trim());
    });
  }

  Future<void> _search(String query) async {
    setState(() {
      _query = query;
      if (query.isEmpty) {
        _results = const [];
        _loading = false;
        return;
      }
      _loading = true;
    });
    if (query.isEmpty) return;

    final client = ref.read(supabaseClientProvider);
    final me = client.auth.currentUser?.id;
    try {
      final safe = query.replaceAll(RegExp(r'[,()%]'), ' ').trim();
      final rows = await client
          .from('users')
          .select('id, username, full_name, avatar_url')
          .or('username.ilike.%$safe%,full_name.ilike.%$safe%')
          .limit(20);
      if (!mounted) return;
      setState(() {
        _results = (rows as List)
            .cast<Map<String, dynamic>>()
            .where((u) => u['id'] != me)
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _results = const [];
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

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
              widget.kicker,
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 1.2,
              ),
            ),
            Text(widget.title, style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search by username or name',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: _onChanged,
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: _query.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          'Type a username or a name to find a diver.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : _loading
                      ? const Padding(
                          padding: EdgeInsets.all(AppSpacing.lg),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : _results.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Text(
                                  'No divers match.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: widget.scrollController,
                              itemCount: _results.length,
                              itemBuilder: (context, index) {
                                final user = _results[index];
                                final name =
                                    (user['full_name'] as String?)?.trim();
                                final username =
                                    (user['username'] as String?)?.trim();
                                final title =
                                    (name != null && name.isNotEmpty)
                                        ? name
                                        : (username != null &&
                                                username.isNotEmpty)
                                            ? '@$username'
                                            : 'Diver';
                                return ListTile(
                                  leading: const Icon(Icons.person_outline),
                                  title: Text(title),
                                  subtitle: username != null &&
                                          username.isNotEmpty
                                      ? Text('@$username')
                                      : null,
                                  onTap: () => Navigator.pop(
                                    context,
                                    user['id'] as String,
                                  ),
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
