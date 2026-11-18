import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../data/bill.dart';
import '../data/bills_repository.dart';
import '../data/bills_summary.dart';
import '../data/recurring_logic.dart';

/// Where bills and recurring expenses are stored. Tests override this.
final billsRepositoryProvider = Provider<BillsRepository>(
  (ref) => SupabaseBillsRepository(
    Supabase.instance.client,
    ref.watch(categoryLookupProvider),
  ),
);

/// The signed-in user's personal bills from public.bills. Every change is
/// saved first; the list changes only after the database confirms. Methods
/// throw if saving fails.
class BillsNotifier extends AsyncNotifier<List<Bill>> {
  BillsRepository get _repo => ref.read(billsRepositoryProvider);

  @override
  Future<List<Bill>> build() async {
    // Reload for every user / sign-in (see userSessionProvider).
    final session = ref.watch(userSessionProvider);
    if (session == null) return const [];
    return _repo.fetchBills(session.$1);
  }

  List<Bill> get _current => state.value ?? const [];

  Future<void> add(Bill bill) async {
    final userId = ref.read(authProvider)?.id;
    if (userId == null) return;
    final saved = await _repo.addBill(userId, bill);
    state = AsyncData([..._current, saved]);
  }

  /// Marks the bill paid and records ONE expense for it, both in one
  /// database transaction (mark_bill_paid). Calling it again does nothing.
  Future<void> markPaid(String billId) async {
    final bill = _find(billId);
    if (bill == null || bill.isPaid) return;

    final expenseId = await _repo.markPaid(bill);
    final now = DateTime.now();
    _replace(bill.copyWith(paidAt: now));
    ref
        .read(expensesProvider.notifier)
        .insertSaved(expenseForPaidBill(bill, now, id: expenseId));
  }

  /// Reverts [markPaid]: the bill is unpaid again and its expense is gone.
  Future<void> undoMarkPaid(String billId) async {
    final bill = _find(billId);
    if (bill == null) return;

    await _repo.undoPaid(billId);
    _replace(bill.copyWith(paidAt: null));
    ref
        .read(expensesProvider.notifier)
        .removeSavedWhere((e) => e.billId == billId);
  }

  Bill? _find(String id) {
    for (final b in _current) {
      if (b.id == id) return b;
    }
    return null;
  }

  void _replace(Bill bill) =>
      state = AsyncData([for (final b in _current) b.id == bill.id ? bill : b]);
}

/// The signed-in user's active recurring expenses (rent...). expensesProvider
/// watches this and creates the missing expenses of this month.
class RecurringExpensesNotifier extends AsyncNotifier<List<RecurringExpense>> {
  @override
  Future<List<RecurringExpense>> build() async {
    final session = ref.watch(userSessionProvider);
    if (session == null) return const [];
    return ref.read(billsRepositoryProvider).fetchRecurring(session.$1);
  }

  /// Saves [r]. expensesProvider then reloads and, if its day has already
  /// come this month, creates this month's expense.
  Future<void> add(RecurringExpense r) async {
    final userId = ref.read(authProvider)?.id;
    if (userId == null) return;
    final saved = await ref
        .read(billsRepositoryProvider)
        .addRecurring(userId, r);
    state = AsyncData([...state.value ?? const [], saved]);
  }
}

/// "Son ödeme günü hatırlat". UI state only; notifications come later
/// (profiles.bill_reminders_enabled is used in a later step).
class BillRemindersNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void set(bool enabled) => state = enabled;
}

final billsProvider = AsyncNotifierProvider<BillsNotifier, List<Bill>>(
  BillsNotifier.new,
);

final recurringExpensesProvider =
    AsyncNotifierProvider<RecurringExpensesNotifier, List<RecurringExpense>>(
      RecurringExpensesNotifier.new,
    );

final billRemindersProvider = NotifierProvider<BillRemindersNotifier, bool>(
  BillRemindersNotifier.new,
);

final billsSummaryProvider = Provider<BillsSummary>(
  (ref) => summarizeBills(
    ref.watch(billsProvider).value ?? const [],
    ref.watch(recurringExpensesProvider).value ?? const [],
    DateTime.now(),
  ),
);
