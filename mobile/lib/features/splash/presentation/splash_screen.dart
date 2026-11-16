import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/providers/auth_provider.dart';
import 'widgets/split_receipts.dart';

/// Açılış — docs/design/screens/SplashB.dc.html
///
/// Shown right after the native splash (same green background). The side
/// receipts slide out, then the app continues to Onboarding or Home.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  static const animationDuration = Duration(milliseconds: 600);

  /// How long the splash stays visible, counted from its first frame.
  static const totalDuration = Duration(milliseconds: 1800);

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: SplashScreen.animationDuration,
  );

  late final _progress = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutBack,
  );

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Start only once the first frame is on screen. The native splash stays
    // until then, and in debug builds the first frame can take a second, so
    // starting in initState would spend most of the time behind it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.forward();
      _timer = Timer(SplashScreen.totalDuration, _continue);
    });
  }

  /// go() replaces the stack, so Back cannot return to the splash.
  void _continue() {
    if (!mounted) return;
    final signedIn = ref.read(authProvider) != null;
    context.go(signedIn ? AppRoutes.home : AppRoutes.onboarding);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _progress.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // White status bar icons on the green background.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.onboardingPaddingH,
              0,
              AppSpacing.onboardingPaddingH,
              48,
            ),
            child: Column(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Scales down on narrow screens instead of overflowing.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AnimatedBuilder(
                          animation: _progress,
                          builder: (context, _) =>
                              SplitReceipts(progress: _progress.value),
                        ),
                      ),
                      const SizedBox(height: 40),
                      Text('Payım', style: AppTextStyles.splashWordmark),
                      const SizedBox(height: 8),
                      Text(
                        'Her fişte herkesin payı belli.',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.surface.withValues(alpha: 0.88),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const _Dots(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The three small dots at the bottom: white, orange, faded white.
class _Dots extends StatelessWidget {
  const _Dots();

  static const double _size = 8;

  @override
  Widget build(BuildContext context) {
    final colors = [
      AppColors.surface,
      AppColors.warning,
      AppColors.surface.withValues(alpha: 0.4),
    ];
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final (i, color) in colors.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Container(
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(_size / 2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
