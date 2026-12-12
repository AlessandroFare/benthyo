import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Every weight the theme uses (REDESIGN/03 §2: Plus Jakarta Sans 500/600/700).
/// `pendingFonts` loads only the weights named here, so each one must match
/// `app_theme.dart` or it swaps in later.
Future<void> preloadBenthyoFonts() async {
  await GoogleFonts.pendingFonts([
    GoogleFonts.getFont('Plus Jakarta Sans', fontWeight: FontWeight.w500),
    GoogleFonts.getFont('Plus Jakarta Sans', fontWeight: FontWeight.w600),
    GoogleFonts.getFont('Plus Jakarta Sans', fontWeight: FontWeight.w700),
  ]);
}
