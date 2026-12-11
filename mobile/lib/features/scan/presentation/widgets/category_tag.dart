import 'package:flutter/material.dart';

import '../../../../core/models/expense_category.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';

/// Small category pill under an item on Tarama Sonucu, e.g. "Market".
class CategoryTag extends StatelessWidget {
  const CategoryTag(this.category, {super.key});

  final ExpenseCategory category;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: category.colors.background,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Text(
        category.label,
        style: AppTextStyles.caption.copyWith(
          fontWeight: FontWeight.w600,
          color: category.colors.text,
        ),
      ),
    );
  }
}
