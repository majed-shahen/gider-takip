import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/scan_providers.dart';
import 'bill_result_screen.dart';
import 'scan_result_screen.dart';

/// The review after a scan (route /scan/result): Tarama Sonucu for a
/// receipt, "Faturayı kontrol et" for a utility bill (task 32).
///
/// One route for both, so "Fatura mı?" / "Fiş mi?" only changes the scan
/// state and this screen shows the other review. The route stays the same,
/// so Fiş tara doesn't think the review was closed (it would delete the
/// photo).
class ScanReviewScreen extends ConsumerWidget {
  const ScanReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scan = ref.watch(scanControllerProvider);
    return switch (scan) {
      BillFound() || BillSaved() => const BillResultScreen(),
      _ => const ScanResultScreen(),
    };
  }
}
