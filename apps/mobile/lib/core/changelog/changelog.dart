import 'package:pub_semver/pub_semver.dart';

/// One line per shipped change. Keys are the app's own version name, so a
/// diver who jumps two releases sees both. Newest first.
class ChangelogEntry {
  const ChangelogEntry({required this.version, required this.changes});

  final String version;
  final List<String> changes;
}

const List<ChangelogEntry> kChangelog = [
  ChangelogEntry(
    version: '1.0.0',
    changes: [
      'Explore dive sites on the chart, offline after the first open.',
      'Log dives with depth, gas and the marine life you met.',
      'Follow the sea life catalogue and see what other divers spotted.',
    ],
  ),
];

/// Everything shipped after [lastSeen] up to [current], in release order.
List<String> unseenChanges({
  required String lastSeen,
  required String current,
}) {
  final seen = Version.parse(lastSeen);
  final now = Version.parse(current);
  final result = <String>[];
  for (final entry in kChangelog) {
    final version = Version.parse(entry.version);
    if (version > seen && version <= now) result.addAll(entry.changes);
  }
  return result;
}