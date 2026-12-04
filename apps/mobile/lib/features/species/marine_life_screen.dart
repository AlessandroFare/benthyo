import 'package:material_ui/material_ui.dart';

import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/main_navigation.dart';
import '../sightings/sightings_feed_screen.dart';
import 'species_browser_screen.dart';

/// The field guide and the sightings feed were two of six bottom-bar tabs,
/// which left each item barely wider than the bar is tall. They answer the same
/// question ("what lives here?"), so they share one tab and one segmented
/// switch; both keep their own search and scroll position.
class MarineLifeScreen extends StatefulWidget {
  const MarineLifeScreen({super.key});

  @override
  State<MarineLifeScreen> createState() => _MarineLifeScreenState();
}

class _MarineLifeScreenState extends State<MarineLifeScreen> {
  int _tab = 0;

  /// Build a tab the first time it is opened, then keep it alive so its search
  /// and scroll survive a switch. Opening Sea life must not fire both queries.
  final _visited = <int>{0};

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Sea life',
      scrollController: TabScrollRegistry.controllerFor('/species'),
      showBack: false,
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/species'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Species')),
                  ButtonSegment(value: 1, label: Text('Sightings')),
                ],
                selected: {_tab},
                showSelectedIcon: false,
                onSelectionChanged: (selection) => setState(() {
                  _tab = selection.first;
                  _visited.add(_tab);
                }),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                if (_visited.contains(0))
                  const SpeciesBrowserScreen(embedded: true)
                else
                  const SizedBox.shrink(),
                if (_visited.contains(1))
                  const SightingsFeedScreen(embedded: true)
                else
                  const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
