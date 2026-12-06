import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import 'main_navigation.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.title,
    this.showBack = true,
    this.actions,
    this.floatingActionButton,
    this.backgroundColor,
    this.bottomNavigationBar,
    this.scrollController,
  });

  final Widget body;
  final String? title;
  final bool showBack;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final Color? backgroundColor;
  final Widget? bottomNavigationBar;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // On the inner display the tabs become a rail beside the system column,
    // never a bar stretched across the bottom of a 951pt screen.
    final rail = bottomNavigationBar != null && MainNavigationBar.useRail(context);

    final scaffold = Scaffold(
      backgroundColor: backgroundColor,
      appBar: title == null
          ? null
          : AppBar(
              title: Text(title!),
              automaticallyImplyLeading: false,
              elevation: 0,
              scrolledUnderElevation: 0,
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: scheme.outline,
                ),
              ),
              leading: showBack
                  ? Center(
                      child: IconButton(
                        style: IconButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: EdgeInsets.zero,
                          foregroundColor: scheme.onSurface,
                          side: BorderSide(color: scheme.outline),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                        ),
                        iconSize: 18,
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => context.pop(),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Image.asset(
                          'assets/brand/icon-1024.png',
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
              actions: actions,
            ),
      body: rail
          ? Row(
              children: [
                Expanded(child: body),
                SizedBox(
                  width: MainNavigationBar.railWidth(context),
                  child: bottomNavigationBar,
                ),
              ],
            )
          : body,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: rail ? null : bottomNavigationBar,
    );
    if (scrollController == null) return scaffold;
    return PrimaryScrollController(
      controller: scrollController!,
      child: scaffold,
    );
  }
}

/// Chart section label: small uppercase Barlow over a full-width rule.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          letterSpacing: 1.2,
        );
    final ruleWidth = Theme.of(context).dividerTheme.thickness ?? 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: labelStyle,
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.sm),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 6),
          Container(height: ruleWidth, color: scheme.outline),
        ],
      ),
    );
  }
}
