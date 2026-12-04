import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Bitmaps the first screen can draw. Keep this list tiny: it is decoded
/// before the user needs it, not a general asset loader.
const kPrecachedAssets = <String>[
  'assets/brand/icon-1024.png',
];

/// Starts decoding [kPrecachedAssets] as soon as a MediaQuery exists, then
/// gets out of the way. The widget tree is unchanged.
class AssetPrewarm extends StatefulWidget {
  const AssetPrewarm({super.key, required this.child});

  final Widget child;

  @override
  State<AssetPrewarm> createState() => _AssetPrewarmState();
}

class _AssetPrewarmState extends State<AssetPrewarm> {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    for (final path in kPrecachedAssets) {
      // Fire-and-forget: the first paint must not wait for the logo.
      unawaited(precacheImage(AssetImage(path), context));
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}