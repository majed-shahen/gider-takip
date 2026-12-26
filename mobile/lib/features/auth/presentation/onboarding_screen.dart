import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import 'widgets/onboarding_slides.dart';
import '../../../core/l10n/l10n.dart';

/// Karşılama — docs/design/screens/Onboarding.dc.html
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const double _gap = 28;
  static const double _logoSize = 40;

  final _pageController = PageController();
  int _page = 0;

  bool get _isLastPage => _page == OnboardingSlide.count - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLastPage) {
      context.push(AppRoutes.login);
    } else {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const sidePadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.onboardingPaddingH,
    );

    // White status bar icons on the green background.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.screenPaddingTop,
              bottom: AppSpacing.screenPaddingBottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(padding: sidePadding, child: _buildLogo()),
                const SizedBox(height: _gap),
                // Full width so slides swipe edge to edge; each slide
                // pads itself.
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (page) => setState(() => _page = page),
                    children: OnboardingSlide.slidesOf(context.l10n),
                  ),
                ),
                const SizedBox(height: _gap),
                _PageDots(count: OnboardingSlide.count, active: _page),
                const SizedBox(height: _gap),
                Padding(padding: sidePadding, child: _buildButtons()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Row(
      children: [
        // App logo: the green receipt in a white rounded tile (the radius is
        // 54/240 of the size, as in the mockup's SVG).
        Container(
          width: _logoSize,
          height: _logoSize,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(_logoSize * 54 / 240),
          ),
          child: Image.asset(
            'assets/splash/splash_logo.png',
            semanticLabel: context.l10n.onboardingLogo,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'Payım',
          style: AppTextStyles.logo.copyWith(color: AppColors.surface),
        ),
      ],
    );
  }

  Widget _buildButtons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: _next,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.primaryDark,
          ),
          child: Text(context.l10n.onboardingStart),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => context.push(AppRoutes.login),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.surface,
            textStyle: AppTextStyles.body.copyWith(fontWeight: FontWeight.w500),
          ),
          child: Text(context.l10n.onboardingHaveAccount),
        ),
      ],
    );
  }
}

/// Page indicator: the active dot is wide.
class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.active});

  final int count;
  final int active;

  @override
  Widget build(BuildContext context) {
    final inactive = AppColors.surface.withValues(alpha: 0.4);

    return Semantics(
      label: context.l10n.onboardingPage(active + 1, count),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            AnimatedContainer(
              key: ValueKey('dot-$i'),
              duration: const Duration(milliseconds: 200),
              width: i == active ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == active ? AppColors.surface : inactive,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
