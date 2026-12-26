import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/l10n/l10n.dart';

/// "Fiş tara · Elle gir · Fatura" bar at the top of Gider Ekle.
/// "Elle gir" is the current screen; the other two navigate away.
class EntryModeTabs extends StatelessWidget {
  const EntryModeTabs({super.key, required this.onScan, required this.onBills});

  final VoidCallback onScan;
  final VoidCallback onBills;

  static const double _height = 40;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.segmentTrack,
        borderRadius: BorderRadius.circular(AppSpacing.innerBoxRadius),
      ),
      child: Row(
        children: [
          Expanded(child: _tab(context.l10n.homeScanReceipt, onScan)),
          Expanded(child: _selectedTab(context.l10n.entryManual)),
          Expanded(child: _tab(context.l10n.entryBill, onBills)),
        ],
      ),
    );
  }

  Widget _tab(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.segmentRadius),
      child: SizedBox(
        height: _height,
        child: Center(
          child: Text(
            label,
            style: AppTextStyles.control.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _selectedTab(String label) {
    return Semantics(
      selected: true,
      child: Container(
        height: _height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.segmentRadius),
          boxShadow: const [
            BoxShadow(
              color: AppColors.segmentShadow,
              offset: Offset(0, 1),
              blurRadius: 3,
            ),
          ],
        ),
        child: Text(
          label,
          style: AppTextStyles.control.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
