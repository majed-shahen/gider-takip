import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';

/// Monthly income (maaş) in kuruş.
///
/// In memory for now, same pattern as expensesProvider: when Supabase is
/// added only the bodies of these methods change.
class MonthlyIncomeNotifier extends Notifier<int> {
  /// ₺22.000, the number in the mockups.
  static const _seedKurus = 2200000;

  @override
  int build() {
    // Reset for every user (see userSessionProvider).
    ref.watch(userSessionProvider);
    return _seedKurus;
  }

  void set(int kurus) {
    assert(kurus > 0);
    state = kurus;
  }
}

/// "Banka mesajlarını oku". State only; reading SMS / notifications and the
/// Android permission come in the bank phase. Off until then.
class BankReadingNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(userSessionProvider);
    return false;
  }

  void set(bool enabled) => state = enabled;
}

final monthlyIncomeProvider = NotifierProvider<MonthlyIncomeNotifier, int>(
  MonthlyIncomeNotifier.new,
);

final bankReadingEnabledProvider = NotifierProvider<BankReadingNotifier, bool>(
  BankReadingNotifier.new,
);
