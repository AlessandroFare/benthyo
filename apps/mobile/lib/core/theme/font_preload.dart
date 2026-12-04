import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Every weight the theme uses. `pendingFonts` loads only the weights named
/// here, so each one must match `app_theme.dart` or it swaps in later.
Future<void> preloadBenthyoFonts() async {
  await GoogleFonts.pendingFonts([
    GoogleFonts.barlowCondensed(fontWeight: FontWeight.w600),
    GoogleFonts.barlow(fontWeight: FontWeight.w400),
    GoogleFonts.barlow(fontWeight: FontWeight.w500),
    GoogleFonts.barlow(fontWeight: FontWeight.w600),
    GoogleFonts.barlow(fontWeight: FontWeight.w700),
  ]);
}