import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import 'main_navigation.dart';
import 'ui_kit.dart';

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
    final rail =
        bottomNavigationBar != null && MainNavigationBar.useRail(context);

    final scaffold = Scaffold(
      backgroundColor: backgroundColor,
      // The tab bar floats. Without extendBody the body stops at the bar's
      // top and the strip behind it paints the bare Scaffold ground, which
      // reads as a band separating the bar from the page. With it the page
      // runs under the glass; tab lists keep their own bottom padding.
      extendBody: bottomNavigationBar != null && !rail,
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
                      child: AppIconButton(
                        icon: Icons.arrow_back,
                        tooltip: 'Back',
                        onTap: () => context.pop(),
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

/// Chart section label: the mockup's `.k` kicker over its content.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.4,
                height: 1.3,
                color: kickerOn(context),
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}
