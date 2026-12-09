import 'package:material_ui/material_ui.dart';

import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/ui_kit.dart';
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
      scrollController: TabScrollRegistry.controllerFor('/species'),
      showBack: false,
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/species'),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Kicker(
                    'Field guide · ${_tab == 0 ? 'species' : 'sightings'}',
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Sea life',
                    style: TextStyle(
                      fontFamily: 'Barlow Condensed',
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      height: 1.02,
                      color: inkOn(context),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: AppSegmented(
                items: const ['Species', 'Sightings'],
                index: _tab,
                expand: true,
                onChanged: (value) => setState(() {
                  _tab = value;
                  _visited.add(value);
                }),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  if (_visited.contains(0))
                    const SpeciesBrowserScreen()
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
      ),
    );
  }
}
