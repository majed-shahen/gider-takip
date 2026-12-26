import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/l10n/l10n.dart';

// White at the opacities used in docs/design/screens/Onboarding.dc.html.
final _cardColor = AppColors.surface.withValues(alpha: 0.12);
final _lineColor = AppColors.surface.withValues(alpha: 0.25);
final _mutedColor = AppColors.surface.withValues(alpha: 0.85);
final _textColor = AppColors.surface.withValues(alpha: 0.9);

TextStyle get _rowStyle => AppTextStyles.control.copyWith(
  color: AppColors.surface,
  fontWeight: FontWeight.w400,
);

TextStyle get _totalStyle =>
    AppTextStyles.sectionTitle.copyWith(color: AppColors.surface);

/// One onboarding page: an illustration card, a title and a short text.
class OnboardingSlide extends StatelessWidget {
  const OnboardingSlide({
    super.key,
    required this.card,
    required this.title,
    required this.text,
  });

  final Widget card;
  final String title;
  final String text;

  /// How many slides [slidesOf] gives.
  static const count = 3;

  /// The three slides, in the app's language.
  static List<OnboardingSlide> slidesOf(AppLocalizations l10n) => [
    OnboardingSlide(
      card: const _ReceiptCard(),
      title: l10n.onboardingSlide1Title,
      text: l10n.onboardingSlide1Text,
    ),
    OnboardingSlide(
      card: const _BudgetCard(),
      title: l10n.onboardingSlide2Title,
      text: l10n.onboardingSlide2Text,
    ),
    OnboardingSlide(
      card: const _SharedHouseCard(),
      title: l10n.onboardingSlide3Title,
      text: l10n.onboardingSlide3Text,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.onboardingPaddingH,
      ),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              card,
              const SizedBox(height: 26),
              Text(title, style: AppTextStyles.onboardingTitle),
              const SizedBox(height: 14),
              Text(text, style: AppTextStyles.lead.copyWith(color: _textColor)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Translucent rounded card with rows 12px apart.
class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            child,
          ],
        ],
      ),
    );
  }
}

/// Card header: muted label on the left, white pill on the right.
class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.label, required this.pill});

  final String label;
  final String pill;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.labelRegular.copyWith(color: _mutedColor),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
          ),
          child: Text(
            pill,
            style: AppTextStyles.small.copyWith(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow(this.left, this.right, {this.style, this.leading});

  final String left;
  final String right;
  final TextStyle? style;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final textStyle = style ?? _rowStyle;
    return Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 10)],
        Expanded(child: Text(left, style: textStyle)),
        Text(right, style: textStyle),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => Container(height: 1, color: _lineColor);
}

/// Slide 1: the receipt from the mockup.
class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _GlassCard(
      children: [
        _CardHeader(
          label: l10n.onboardingReceiptCard,
          pill: l10n.onboardingAiRead,
        ),
        _CardRow(l10n.onboardingBread, formatKurus(1500)),
        _CardRow(l10n.onboardingMilk, formatKurus(3850)),
        _CardRow(l10n.onboardingDetergent, formatKurus(12990)),
        const _Line(),
        _CardRow(l10n.onboardingTotal, formatKurus(18340), style: _totalStyle),
      ],
    );
  }
}

/// Slide 2: a mini monthly budget.
class _BudgetCard extends StatelessWidget {
  const _BudgetCard();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _GlassCard(
      children: [
        _CardHeader(
          label: l10n.onboardingBudgetCard(monthName(DateTime.now())),
          pill: l10n.onboardingLeft,
        ),
        Text(
          formatKurus(832000, showDecimals: false),
          style: AppTextStyles.amountLarge.copyWith(color: AppColors.surface),
        ),
        LinearProgressIndicator(
          value: 0.62,
          minHeight: 8,
          backgroundColor: _lineColor,
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(4),
        ),
        _CardRow(
          l10n.onboardingSalary,
          formatKurus(2200000, showDecimals: false),
        ),
        _CardRow(
          l10n.onboardingSpent,
          formatKurus(1368000, showDecimals: false),
        ),
      ],
    );
  }
}

/// Slide 3: a bill split equally between three roommates.
class _SharedHouseCard extends StatelessWidget {
  const _SharedHouseCard();

  static const _share = 41250;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _GlassCard(
      children: [
        _CardHeader(
          label: l10n.onboardingHouseCard,
          pill: l10n.onboardingSplitFairly,
        ),
        for (final name in [l10n.onboardingYou, 'Ahmet', 'Can'])
          _CardRow(name, formatKurus(_share), leading: _Initial(name)),
        const _Line(),
        _CardRow(
          l10n.onboardingElectricity,
          formatKurus(_share * 3),
          style: _totalStyle,
        ),
      ],
    );
  }
}

class _Initial extends StatelessWidget {
  const _Initial(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: _lineColor, shape: BoxShape.circle),
      child: Text(
        name.characters.first,
        style: AppTextStyles.label.copyWith(
          color: AppColors.surface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
