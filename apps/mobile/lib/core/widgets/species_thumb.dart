import 'package:material_ui/material_ui.dart';

/// Stand-in art for a marine species with no photograph yet. A deep-water
/// gradient with a bubble mark reads as a deliberate "no photo yet" tile; the
/// old contour lines looked like a chart fragment and were mistaken for a
/// broken image.
class SpeciesThumb extends StatelessWidget {
  const SpeciesThumb({
    super.key,
    required this.width,
    required this.height,
    this.variant = 0,
    this.color,
    this.radius = 0,
    this.group,
    this.initials,
  });

  final double width;
  final double height;

  /// Shifts the gradient and bubbles so a list of thumbs is not identical.
  final int variant;
  final Color? color;
  final double radius;

  /// The critter group ("Sharks", "Corals"...). When given, the mark matches
  /// the kind of animal instead of a random slot.
  final String? group;

  /// Binomial initials ("Gx") as a quiet watermark, so two neighbouring
  /// photo-less species do not read as the same tile twice.
  final String? initials;

  static const _gradients = [
    [Color(0xFF0B2A3A), Color(0xFF12556B)],
    [Color(0xFF122E2A), Color(0xFF1C6B5E)],
    [Color(0xFF14243A), Color(0xFF3A5A8A)],
    [Color(0xFF102E3D), Color(0xFF1B6B7A)],
    [Color(0xFF0C3B4D), Color(0xFF146B7D)],
    [Color(0xFF0A2436), Color(0xFF175A7A)],
  ];

  /// One mark per palette, so a wall of placeholder tiles reads as a mix of
  /// sea life instead of the same bubble everywhere.
  static const _glyphs = [
    Icons.bubble_chart,
    Icons.waves,
    Icons.spa,
    Icons.cyclone,
    Icons.grass,
    Icons.pets,
  ];

  /// Keyword in the critter group name -> the mark that reads as that kind of
  /// animal. First match wins, so the order runs from specific to general.
  static const _groupGlyphs = [
    ('shark', Icons.set_meal),
    ('ray', Icons.waves),
    ('turtle', Icons.pets),
    ('whale', Icons.pets),
    ('dolphin', Icons.pets),
    ('seal', Icons.pets),
    ('octopus', Icons.cyclone),
    ('squid', Icons.cyclone),
    ('nudibranch', Icons.cyclone),
    ('crab', Icons.cyclone),
    ('shrimp', Icons.cyclone),
    ('coral', Icons.spa),
    ('anemone', Icons.spa),
    ('jelly', Icons.bubble_chart),
    ('fish', Icons.phishing),
    ('eel', Icons.phishing),
    ('grouper', Icons.phishing),
    ('wrasse', Icons.phishing),
    ('seahorse', Icons.phishing),
    ('algae', Icons.grass),
    ('seagrass', Icons.grass),
    ('plant', Icons.grass),
  ];

  IconData _glyphFor(int slot) {
    final name = group?.toLowerCase();
    if (name != null) {
      for (final entry in _groupGlyphs) {
        if (name.contains(entry.$1)) return entry.$2;
      }
    }
    return _glyphs[slot];
  }

  @override
  Widget build(BuildContext context) {
    final slot = variant.abs() % _gradients.length;
    final colors = _gradients[slot];
    final iconSize = (width < height ? width : height) * 0.42;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: color == null ? colors : [color!, colors.last],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: width * 0.18 + (variant % 5).abs() * 3,
              top: height * 0.22,
              child: _Bubble(size: iconSize * 0.12),
            ),
            Positioned(
              right: width * 0.22,
              top: height * 0.62,
              child: _Bubble(size: iconSize * 0.08),
            ),
            Icon(
              _glyphFor(slot),
              size: iconSize,
              color: Colors.white.withValues(alpha: 0.30),
            ),
            if (initials != null && width >= 90)
              Positioned(
                left: 10,
                bottom: 8,
                child: Text(
                  initials!,
                  style: TextStyle(
                    fontFamily: 'Barlow Condensed',
                    fontSize: (height * 0.16).clamp(10.0, 20.0),
                    fontWeight: FontWeight.w600,
                    fontStyle: FontStyle.italic,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
    );
  }
}
