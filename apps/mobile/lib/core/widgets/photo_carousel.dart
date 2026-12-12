import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'app_network_image.dart';
import 'press_scale.dart';

/// Swipeable photo plate (Airbnb property-card carousel: circular 32px
/// arrows centred vertically, dot indicators 12px above the bottom edge).
///
/// Degrades by real-photo count only — it never invents slides: empty list
/// renders nothing, a single URL renders one plain photo with no dots or
/// arrows, and only 2+ URLs get the PageView with dots/arrows. Callers pass
/// URLs they already loaded; this widget owns no query.
class PhotoCarousel extends StatefulWidget {
  const PhotoCarousel({
    super.key,
    required this.urls,
    this.semanticLabel,
    this.cacheWidth,
    this.fit = BoxFit.cover,
    this.initialIndex = 0,
    this.onPageChanged,
    this.itemBuilder,
    this.errorBuilder,
  });

  final List<String> urls;

  /// Base a11y label per page ("Photo 1 of 3" when >1). Null = caller
  /// already wraps the carousel in its own Semantics.
  final String? semanticLabel;
  final int? cacheWidth;
  final BoxFit fit;
  final int initialIndex;
  final ValueChanged<int>? onPageChanged;

  /// Overrides the default [AppNetworkImage] page (e.g. zoom in the viewer).
  final Widget Function(BuildContext context, int index, String url)?
      itemBuilder;
  final ImageErrorWidgetBuilder? errorBuilder;

  static List<String> _clean(List<String> urls) => urls
      .map((u) => u.trim())
      .where((u) => u.isNotEmpty)
      .toList(growable: false);

  @override
  State<PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends State<PhotoCarousel> {
  late List<String> _urls;
  late PageController _controller;
  late int _index;

  int _clampIndex(int i) =>
      _urls.isEmpty ? 0 : i.clamp(0, _urls.length - 1);

  @override
  void initState() {
    super.initState();
    _urls = PhotoCarousel._clean(widget.urls);
    _index = _clampIndex(widget.initialIndex);
    _controller = PageController(initialPage: _index);
  }

  @override
  void didUpdateWidget(PhotoCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = PhotoCarousel._clean(widget.urls);
    if (next.join('\n') == _urls.join('\n')) return;
    _urls = next;
    _index = _clampIndex(_index);
    if (_controller.hasClients) _controller.jumpToPage(_index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int page) {
    final target = _clampIndex(page);
    if (target == _index || !_controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(target);
    } else {
      _controller.animateToPage(
        target,
        duration: AppDurations.base,
        curve: AppCurves.standard,
      );
    }
  }

  Widget _page(int i) {
    final page = widget.itemBuilder?.call(context, i, _urls[i]) ??
        AppNetworkImage(
          _urls[i],
          fit: widget.fit,
          cacheWidth: widget.cacheWidth,
          errorBuilder: widget.errorBuilder,
        );
    final label = widget.semanticLabel;
    if (label == null) return page;
    return Semantics(
      image: true,
      label: _urls.length > 1 ? '$label ${i + 1} of ${_urls.length}' : label,
      child: page,
    );
  }

  Widget _arrow({
    required IconData icon,
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    // 32px white circle (Airbnb carousel arrow) inside a >=48px hit area.
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: enabled ? onTap : null,
      child: PressScale(
        scale: 0.92,
        enabled: enabled,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Center(
              child: Opacity(
                opacity: enabled ? 1 : 0.45,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: 0.18),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(icon, size: 18, color: AppColors.ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dots() {
    return Semantics(
      container: true,
      label: '${_index + 1} of ${_urls.length}',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _urls.length; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == _index
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.45),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 2,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_urls.isEmpty) return const SizedBox.shrink();
    if (_urls.length == 1) return _page(0);

    return Stack(
      children: [
        Positioned.fill(
          child: PageView.builder(
            controller: _controller,
            itemCount: _urls.length,
            onPageChanged: (i) {
              setState(() => _index = i);
              widget.onPageChanged?.call(i);
            },
            itemBuilder: (context, i) => _page(i),
          ),
        ),
        Positioned(
          left: 4,
          top: 0,
          bottom: 0,
          child: Center(
            child: _arrow(
              icon: Icons.chevron_left,
              label: 'Previous photo',
              enabled: _index > 0,
              onTap: () => _go(_index - 1),
            ),
          ),
        ),
        Positioned(
          right: 4,
          top: 0,
          bottom: 0,
          child: Center(
            child: _arrow(
              icon: Icons.chevron_right,
              label: 'Next photo',
              enabled: _index < _urls.length - 1,
              onTap: () => _go(_index + 1),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 12,
          child: _dots(),
        ),
      ],
    );
  }
}
