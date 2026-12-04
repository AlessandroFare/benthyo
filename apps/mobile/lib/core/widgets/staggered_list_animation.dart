import 'package:material_ui/material_ui.dart';

/// Smooth, performant staggered list animation. Children animate from
/// `y: 16, opacity: 0` to `y: 0, opacity: 1` with a 50 ms per-item
/// delay capped at 12 items (so a 200-item list doesn't take 10 s to
/// settle).
class StaggeredListAnimation extends StatelessWidget {
  const StaggeredListAnimation({
    super.key,
    required this.children,
    this.maxStaggeredItems = 12,
    this.baseDelayMs = 0,
    this.staggerMs = 50,
    this.durationMs = 360,
    this.spacing,
    this.controller,
  });

  final List<Widget> children;
  final int maxStaggeredItems;
  final int baseDelayMs;
  final int staggerMs;
  final int durationMs;
  final double? spacing;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: controller,
      itemCount: children.length,
      itemBuilder: (context, i) {
        final delayMs = baseDelayMs + (i.clamp(0, maxStaggeredItems) * staggerMs);
        final item = _StaggeredItem(
          delayMs: delayMs,
          durationMs: durationMs,
          child: children[i],
        );
        if (spacing == null || i == children.length - 1) return item;
        return Padding(
          padding: EdgeInsets.only(bottom: spacing!),
          child: item,
        );
      },
    );
  }
}

class _StaggeredItem extends StatefulWidget {
  const _StaggeredItem({
    required this.delayMs,
    required this.durationMs,
    required this.child,
  });

  final int delayMs;
  final int durationMs;
  final Widget child;

  @override
  State<_StaggeredItem> createState() => _StaggeredItemState();
}

class _StaggeredItemState extends State<_StaggeredItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.durationMs),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(_opacity);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion: nothing is scheduled, so no timer outlives the row. If
    // the setting is turned off later, this runs again and the row animates.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    if (_scheduled) return;
    _scheduled = true;
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Reduced motion: content appears at rest instead of sliding in.
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}
