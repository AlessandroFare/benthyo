import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/ui_kit.dart';
import 'widgets/social_sign_in_buttons.dart';

/// The Welcome of `benthyo-premium.html`: the chart behind, the promise in
/// condensed type, and the three ways in. Signing in with email keeps its own
/// screen (`/login`); browsing the chart needs no account.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _WelcomeBackdrop()),
          Positioned.fill(
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, topInset > 0 ? 20 : 28, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(flex: 3),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const BenthyoLockup(
                          iconSize: 58,
                          heroTag: 'benthyo-logo',
                        ).enter(context),
                        const SizedBox(height: 22),
                        const Text(
                          'Every dive,\nremembered.',
                          style: TextStyle(
                            fontSize: 52,
                            fontWeight: FontWeight.w700,
                            height: 0.94,
                            color: Colors.white,
                          ),
                        ).enter(context, order: 1),
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: const Text(
                                'The dive map, the booking and the logbook, '
                                'in one place.',
                                style: TextStyle(
                                  fontSize: 16,
                                  height: 1.4,
                                  color: AppColors.darkInk,
                                ),
                              ).enter(context, order: 2),
                            ),
                            const SizedBox(width: 12),
                            const BenthyoMascot(
                              mood: MascotMood.hello,
                              width: 84,
                            ).bob(context),
                          ],
                        ),
                      ],
                    ),
                    const Spacer(flex: 2),
                    // One full coral action (Von Restorff): create account
                    // first, sign-in as the quiet glass secondary, then the
                    // neutral social row, then the guest link.
                    AppCta(
                      label: 'Create account',
                      onTap: () => context.push('/register'),
                    ).enter(context, order: 3),
                    const SizedBox(height: 11),
                    AppGhostButton(
                      label: 'Sign in',
                      glass: true,
                      onTap: () => context.push('/login'),
                    ).enter(context, order: 4),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 1,
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'or continue with',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.darkInk2,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            height: 1,
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const SocialSignInButtons(compact: true).enter(
                      context,
                      order: 5,
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: () => context.go('/map'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.darkInk,
                          minimumSize: const Size(
                            AppSpacing.minTapTarget,
                            AppSpacing.minTapTarget,
                          ),
                        ),
                        child: const Text(
                          'Browse the chart without an account',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.darkInk,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: BottomPadding.of(context, minimum: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The descent of the mockup: teal surface to night, contour rings and two
/// soft swell bands.
class _WelcomeBackdrop extends StatelessWidget {
  const _WelcomeBackdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF12979F),
            Color(0xFF0E7C86),
            Color(0xFF0B3F52),
            Color(0xFF062833),
          ],
          stops: [0, 0.3, 0.68, 1],
        ),
      ),
      child: CustomPaint(painter: _WelcomePainter()),
    );
  }
}

class _WelcomePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Contour rings, off to the upper right like the mockup.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.16);
    final centre = Offset(size.width * 0.78, size.height * 0.26);
    for (var i = 1; i <= 6; i++) {
      canvas.drawCircle(centre, i * 26.0, ring);
    }
    final dots = Paint()..color = Colors.white.withValues(alpha: 0.18);
    canvas.drawCircle(Offset(size.width * 0.16, size.height * 0.34), 3, dots);
    canvas.drawCircle(Offset(size.width * 0.1, size.height * 0.28), 1.6, dots);
    canvas.drawCircle(Offset(size.width * 0.86, size.height * 0.4), 2, dots);

    // Two swell bands near the bottom.
    for (final (y, alpha) in [(0.72, 0.07), (0.79, 0.07)]) {
      final path = Path()
        ..moveTo(0, size.height * y)
        ..cubicTo(
          size.width * 0.22,
          size.height * (y - 0.05),
          size.width * 0.42,
          size.height * (y + 0.06),
          size.width * 0.62,
          size.height * y,
        )
        ..cubicTo(
          size.width * 0.82,
          size.height * (y - 0.04),
          size.width * 0.9,
          size.height * (y - 0.03),
          size.width,
          size.height * y,
        )
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
