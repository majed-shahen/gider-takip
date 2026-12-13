import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../groups/data/equal_split.dart';
import '../../groups/data/group.dart';
import '../../groups/providers/groups_providers.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/bill.dart';
import '../data/bills_repository.dart';
import '../data/bills_summary.dart';
import '../data/recurring_logic.dart';
import '../../../core/providers/today_provider.dart';

/// Where bills and recurring expenses are stored. Tests override this.
final billsRepositoryProvider = Provider<BillsRepository>(
  (ref) => SupabaseBillsRepository(
    Supabase.instance.client,
    ref.watch(categoryLookupProvider),
  ),
);

/// The signed-in user's bills from public.bills: personal ones and those of
/// their groups. Every change is saved first; the list changes only after
/// the database confirms. Methods throw if saving fails.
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
    // A retried save returns the row already in the list: keep it once.
    state = AsyncData([
      for (final b in _current)
        if (b.id != saved.id) b,
      saved,
    ]);
  }

  /// Marks the bill paid and records ONE expense for it, both in one
  /// database transaction (mark_bill_paid). Calling it again does nothing.
  Future<void> markPaid(String billId) async {
    final bill = _find(billId);
    if (bill == null || bill.isPaid) return;

    final expenseId = await _repo.markPaid(bill);
    final now = DateTime.now();
    _replace(bill.copyWith(paidAt: now, paidBy: ref.read(authProvider)?.id));
    if (bill.isGroupBill) {
      _groupChanged();
    } else {
      ref
          .read(expensesProvider.notifier)
          .insertSaved(expenseForPaidBill(bill, now, id: expenseId));
    }
  }

  /// Reverts [markPaid]: the bill is unpaid again and its expense is gone.
  /// For a group bill only the payer can (the database refuses others).
  Future<void> undoMarkPaid(String billId) async {
    final bill = _find(billId);
    if (bill == null) return;

    await _repo.undoPaid(billId);
    _replace(bill.copyWith(paidAt: null));
    if (bill.isGroupBill) {
      _groupChanged();
    } else {
      ref
          .read(expensesProvider.notifier)
          .removeSavedWhere((e) => e.billId == billId);
    }
  }

  /// A group bill's expense is a group expense: reload the expenses (with my
  /// share of it) and the groups (balances, "Kim ne kadar ödedi?").
  void _groupChanged() {
    ref.invalidate(expensesProvider);
    ref.invalidate(myGroupsProvider);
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

/// The signed-in user's active recurring expenses (rent...): personal ones
/// and those of their groups. expensesProvider watches this and records the
/// missing expenses of this month.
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

  /// Saves a new amount, day or payer of [r] (a shared item: group owner
  /// only, the database refuses others). Throws if it couldn't be saved.
  Future<void> edit(RecurringExpense r) async {
    final saved = await ref.read(billsRepositoryProvider).updateRecurring(r);
    state = AsyncData([
      for (final x in state.value ?? const <RecurringExpense>[])
        x.id == saved.id ? saved : x,
    ]);
  }

  /// Stops [recurringId]: no more monthly expenses; recorded ones stay.
  Future<void> stop(String recurringId) async {
    await ref.read(billsRepositoryProvider).stopRecurring(recurringId);
    state = AsyncData([
      for (final x in state.value ?? const <RecurringExpense>[])
        if (x.id != recurringId) x,
    ]);
  }
}

final billsProvider = AsyncNotifierProvider<BillsNotifier, List<Bill>>(
  BillsNotifier.new,
);

final recurringExpensesProvider =
    AsyncNotifierProvider<RecurringExpensesNotifier, List<RecurringExpense>>(
      RecurringExpensesNotifier.new,
    );

final billsSummaryProvider = Provider<BillsSummary>((ref) {
  final groups = ref.watch(myGroupsProvider).value ?? const [];
  // A group bill costs me an equal share (the payer also gets the leftover
  // kuruş, unknown until someone pays).
  int myPart(Bill bill) {
    final group = groupById(groups, bill.groupId);
    if (group == null) return bill.amountKurus;
    return equalSplit(bill.amountKurus, group.currentMembers.length).each;
  }

  // A shared recurring item: my equal share; as its payer, also the
  // leftover kuruş (the same rule as record_group_recurring).
  final myId = ref.watch(authProvider)?.id;
  int myRecurringPart(RecurringExpense r) {
    final group = groupById(groups, r.groupId);
    if (group == null) return r.amountKurus;
    final split = equalSplit(r.amountKurus, group.currentMembers.length);
    return r.payerId == myId ? split.payer : split.each;
  }

  return summarizeBills(
    ref.watch(billsProvider).value ?? const [],
    ref.watch(recurringExpensesProvider).value ?? const [],
    ref.watch(todayProvider),
    myPart: myPart,
    myRecurringPart: myRecurringPart,
  );
});

/// "Kira yarın — ₺8.000 (Test evi)": recurring items due tomorrow that I
/// pay (a shared one only reminds its payer), while "Son ödeme günü
/// hatırlat" is on. Shown as a card on Home and Faturalar.
final recurringRemindersProvider = Provider<List<String>>((ref) {
  final groups = ref.watch(myGroupsProvider).value ?? const [];
  return recurringReminders(
    ref.watch(recurringExpensesProvider).value ?? const [],
    myId: ref.watch(authProvider)?.id,
    today: ref.watch(todayProvider),
    enabled: ref.watch(billRemindersProvider),
    groupName: (id) => groupById(groups, id)?.group.name,
    // Until the groups load, nobody counts as the payer.
    isCurrentPayer: (r) =>
        groupById(groups, r.groupId)?.isCurrentMember(r.payerId) ?? false,
  );
});
