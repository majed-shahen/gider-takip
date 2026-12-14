import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../../core/models/expense.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bills/data/recurring_logic.dart';
import '../../bills/providers/bills_providers.dart';
import '../../groups/providers/groups_providers.dart';
import '../../scan/providers/scan_providers.dart';
import '../data/expense_repository.dart';
import '../../../core/providers/today_provider.dart';

/// Where expenses are stored. Tests override this with a fake.
final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => SupabaseExpenseRepository(
    Supabase.instance.client,
    ref.watch(categoryLookupProvider),
  ),
);

/// The signed-in user's expenses, newest first, from public.expenses: their
/// personal ones and the group expenses they have a share in (with that
/// share). Loading / error states are shown by the screens.
///
/// Every change is saved first; the list changes only after the database
/// confirms, so the screen never shows something that isn't saved.
class ExpensesNotifier extends AsyncNotifier<List<Expense>> {
  ExpenseRepository get _repo => ref.read(expenseRepositoryProvider);

  String? get _userId => ref.read(authProvider)?.id;

  @override
  Future<List<Expense>> build() async {
    // Reload for every user / sign-in (see userSessionProvider).
    final session = ref.watch(userSessionProvider);
    if (session == null) return const [];
    final userId = session.$1;

    // Rebuilds when a recurring item is added, so its expense appears.
    final recurring = await ref.watch(recurringExpensesProvider.future);
    // Both at once; Future.wait reports the first error (and handles the
    // other), so a failed load becomes the error state.
    final loaded = await Future.wait([
      _repo.fetchPersonal(userId),
      _repo.fetchMyShares(userId),
    ]);
    var expenses = loaded[0];
    var shared = loaded[1];
    final now = ref.read(todayProvider);
    // A new day can make rent etc. due while the app stays open: reload
    // then (only if something is due, so most midnights change nothing).
    ref.listen(todayProvider, (_, today) {
      final current = state.value;
      if (current == null) return;
      final due =
          missingRecurringExpenses(
            recurring,
            current.where((e) => e.groupId == null).toList(),
            today,
          ).isNotEmpty ||
          hasDueSharedRecurring(
            recurring,
            current.where((e) => e.groupId != null).toList(),
            today,
          );
      if (due) ref.invalidateSelf();
    });

    // This month's rent etc. that is due and not recorded yet. The database
    // skips any that already exist (e.g. added from another phone), so this
    // can never create a duplicate.
    final missing = missingRecurringExpenses(recurring, expenses, now);
    if (missing.isNotEmpty) {
      await _repo.addRecurring(userId, missing);
      expenses = await _repo.fetchPersonal(userId);
    }

    // The same for shared items (group rent): whichever member opens the app
    // first records the month, paid by the item's payer. The database picks
    // the month itself and never records one twice (0012).
    if (hasDueSharedRecurring(recurring, shared, now)) {
      final recorded = await _repo.recordGroupRecurring();
      if (recorded > 0) {
        shared = await _repo.fetchMyShares(userId);
        // Balances changed. Not during this build: other providers can't be
        // changed while one is building.
        Future.microtask(() {
          if (ref.mounted) ref.invalidate(myGroupsProvider);
        });
      }
    }
    return mergeNewestFirst(expenses, shared);
  }

  List<Expense> get _current => state.value ?? const [];

  /// Saves [expense] and adds it to the list. Throws if it couldn't be saved
  /// (the list stays unchanged).
  Future<void> add(Expense expense) async {
    final userId = _userId;
    if (userId == null) return;
    final saved = await _repo.add(userId, expense);
    state = AsyncData(_inserted(_current, saved));
  }

  /// Saves [expense] as a group expense of [groupId] paid by me (split
  /// equally, add_group_expense; or only between [people], task 38) and
  /// adds it with my share. Throws if it couldn't be saved.
  Future<void> addGroupExpense(
    String groupId,
    Expense expense, {
    List<String>? people,
  }) async {
    final userId = _userId;
    if (userId == null) return;
    final saved = await _repo.addGroupExpense(
      userId,
      groupId,
      expense,
      people: people,
    );
    state = AsyncData(_inserted(_current, saved));
  }

  /// Saves the edited fields of my personal [expense] (Düzenle) and puts it
  /// back in date order. Throws if it couldn't be saved.
  Future<void> edit(Expense expense) async {
    final userId = _userId;
    if (userId == null) return;
    final saved = await _repo.update(userId, expense);
    final others = [
      for (final e in _current)
        if (e.id != expense.id) e,
    ];
    state = AsyncData(_inserted(others, saved));
  }

  /// Deletes [expense] (delete_expense, 0018) and takes it off the list.
  /// Throws if the database refused (e.g. 'not_expense_payer').
  ///
  /// Everything built on the list (Home, Bütçe, Rapor) follows by itself; a
  /// group expense also changes the group's balances, and a receipt's
  /// detail and photo may be gone.
  Future<void> delete(Expense expense) => deleteById(
    expense.id,
    group: expense.groupId != null,
    receiptId: expense.receiptId,
  );

  /// [delete] by id, also for an expense that isn't on my list (task 44b:
  /// a rejected group expense I entered). [group]: it's a group expense.
  Future<void> deleteById(
    String expenseId, {
    required bool group,
    String? receiptId,
  }) async {
    final photo = await _repo.delete(expenseId);
    state = AsyncData([
      for (final e in _current)
        if (e.id != expenseId) e,
    ]);
    if (group) ref.invalidate(myGroupsProvider);
    if (receiptId != null) ref.invalidate(savedReceiptProvider(receiptId));
    if (photo != null) {
      // Never throws: a photo left behind is only wasted space.
      await ref.read(receiptRepositoryProvider).deletePhoto(photo);
    }
  }

  /// "Geri al" after deleting a plain personal expense: saved again (with a
  /// new id). See canUndoDelete.
  Future<void> restore(Expense expense) => add(expense);

  /// For changes the database already made itself (paying a bill creates
  /// its expense in mark_bill_paid): update the list without saving again.
  void insertSaved(Expense expense) {
    if (_current.any((e) => e.id == expense.id)) return;
    state = AsyncData(_inserted(_current, expense));
  }

  /// Like [insertSaved], for removals (undo_bill_paid).
  void removeSavedWhere(bool Function(Expense) test) =>
      state = AsyncData([..._current]..removeWhere(test));

  /// Inserts [expense] keeping the list sorted by date (newest first).
  /// Among expenses on the same day, the one added last comes first.
  static List<Expense> _inserted(List<Expense> list, Expense expense) {
    final day = _dayOf(expense.date);
    final index = list.indexWhere((e) => !_dayOf(e.date).isAfter(day));
    return [...list]..insert(index == -1 ? list.length : index, expense);
  }

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
}

/// Merges two newest-first lists into one, newest first. On the same instant
/// the row from [a] comes first.
List<Expense> mergeNewestFirst(List<Expense> a, List<Expense> b) {
  final merged = <Expense>[];
  var i = 0, j = 0;
  while (i < a.length || j < b.length) {
    final takeB =
        i == a.length || (j < b.length && b[j].date.isAfter(a[i].date));
    merged.add(takeB ? b[j++] : a[i++]);
  }
  return merged;
}

final expensesProvider = AsyncNotifierProvider<ExpensesNotifier, List<Expense>>(
  ExpensesNotifier.new,
);

/// "Tekrar dene" after a failed load. Also reloads the recurring items (and
/// bills), because the expense load waits for them and their error would
/// otherwise stay.
void reloadExpenses(WidgetRef ref) {
  ref.invalidate(recurringExpensesProvider);
  ref.invalidate(billsProvider);
  ref.invalidate(expensesProvider);
}

/// The loaded expenses, or an empty list while loading / after an error.
/// For the derived numbers (totals, budget); screens show the state itself.
final loadedExpensesProvider = Provider<List<Expense>>(
  (ref) => ref.watch(expensesProvider).value ?? const [],
);

/// What I spent this month, in kuruş: personal expenses plus my shares of
/// group expenses (what I paid for others is owed back, not spent).
final monthlySpentProvider = Provider<int>((ref) {
  final now = ref.watch(currentMonthProvider);
  return ref
      .watch(loadedExpensesProvider)
      .where((e) => e.date.year == now.year && e.date.month == now.month)
      .fold(0, (sum, e) => sum + e.myAmountKurus);
});
