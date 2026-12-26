import 'dart:async';
import 'dart:typed_data';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bills/data/bill.dart';
import 'package:mobile/features/bills/data/bills_repository.dart';
import 'package:mobile/features/bills/data/recurring_logic.dart';
import 'package:mobile/features/budget/data/budget_limit.dart';
import 'package:mobile/features/budget/data/budget_repository.dart';
import 'package:mobile/features/categories/data/category_repository.dart';
import 'package:mobile/features/expenses/data/expense_repository.dart';
import 'package:mobile/features/groups/data/equal_split.dart';
import 'package:mobile/features/scan/data/receipt_math.dart';
import 'package:mobile/features/scan/data/receipt_repository.dart';
import 'package:mobile/features/scan/data/saved_receipt.dart';
import 'package:mobile/features/scan/data/scan_answer.dart';
import 'package:mobile/features/scan/data/scanned_bill.dart';
import 'package:mobile/features/scan/data/scan_photo.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'fake_groups_repository.dart';

/// Shared test controls for the in-memory repositories below.
mixin FakeCalls {
  /// The next call throws this (e.g. `SocketException('offline')`), once.
  Object? failNext;

  /// While set, every call waits for it, so a test can see the loading state.
  Completer<void>? gate;

  Future<void> before() async {
    final gate = this.gate;
    if (gate != null) await gate.future;
    final error = failNext;
    if (error != null) {
      failNext = null;
      throw error;
    }
  }
}

Expense _withId(Expense e, String id, {int? shareKurus, String? createdBy}) =>
    Expense(
      id: id,
      title: e.title,
      amountKurus: e.amountKurus,
      category: e.category,
      date: e.date,
      owner: e.owner,
      source: e.source,
      note: e.note,
      badge: e.badge,
      billId: e.billId,
      billType: e.billType,
      recurringId: e.recurringId,
      groupId: e.groupId,
      shareKurus: shareKurus ?? e.shareKurus,
      receiptId: e.receiptId,
      receiptItems: e.receiptItems,
      createdBy: createdBy ?? e.createdBy,
    );

/// A group expense in [FakeExpenseRepository]: the row and its
/// expense_shares (user id → share).
class FakeGroupExpense {
  FakeGroupExpense(this.expense, this.shares, {required this.paidBy});

  final Expense expense;
  final Map<String, int> shares;

  /// The creator (expenses.user_id), who paid it.
  final String paidBy;
}

/// Stand-in for public.expenses: personal rows per user, and group
/// expenses with their shares (add_group_expense, 0003).
class FakeExpenseRepository with FakeCalls implements ExpenseRepository {
  final rows = <String, List<Expense>>{};
  int _nextId = 1;

  /// The `people` of the last addGroupExpense ("Kişiye özel"), or null.
  List<String>? lastPeople;

  /// The groups (members, balances) group expenses belong to. Set by
  /// FakeBackend.
  FakeGroupsRepository? groups;

  /// Group expenses, oldest first.
  final groupRows = <FakeGroupExpense>[];

  /// Shared recurring items (recurring_expenses with a group_id). Written
  /// by [FakeBillsRepository], recorded by [recordGroupRecurring].
  final groupRecurring = <RecurringExpense>[];

  /// The signed-in user (auth.uid() in record_group_recurring). Set by
  /// FakeBackend.
  String? Function() currentUserId = () => null;

  /// How often [recordGroupRecurring] was called.
  int recordCalls = 0;

  List<Expense> of(String userId) => rows.putIfAbsent(userId, () => []);

  @override
  Future<List<Expense>> fetchPersonal(String userId) async {
    await before();
    // Like `order by spent_at desc, created_at desc`: newest day first, and
    // on the same day the row added last comes first.
    final rows = of(userId);
    final indexed = [for (final (i, e) in rows.indexed) (i, e)];
    indexed.sort((a, b) {
      final byDate = b.$2.date.compareTo(a.$2.date);
      return byDate != 0 ? byDate : b.$1.compareTo(a.$1);
    });
    return [for (final (_, e) in indexed) e];
  }

  @override
  Future<List<Expense>> fetchMyShares(String userId) async {
    await before();
    // RLS: only groups I'm a current member of; `!inner`: only expenses
    // with a share for me. Newest first, like fetchPersonal.
    final mine = [
      for (final (i, g) in groupRows.indexed)
        if (g.shares.containsKey(userId) &&
            _group(g.expense.groupId!).hasCurrent(userId))
          (
            i,
            _withId(
              g.expense,
              g.expense.id,
              shareKurus: g.shares[userId],
              createdBy: g.paidBy,
            ),
          ),
    ];
    mine.sort((a, b) {
      final byDate = b.$2.date.compareTo(a.$2.date);
      return byDate != 0 ? byDate : b.$1.compareTo(a.$1);
    });
    return [for (final (_, e) in mine) e];
  }

  @override
  Future<Expense> addGroupExpense(
    String userId,
    String groupId,
    Expense expense, {
    List<String>? people,
  }) async {
    await before();
    final group = _group(groupId);
    if (!group.hasCurrent(userId)) {
      throw const PostgrestException(message: 'not_a_member');
    }
    // Like add_group_expense: equal shares between the current members,
    // leftover kuruş to the payer.
    final members = [
      for (final m in group.members)
        if (m.isCurrent) m.userId,
    ];
    final split = equalSplit(expense.amountKurus, members.length);
    // "Kişiye özel" (add_group_expense_shares): only [people], others 0.
    final shares = people == null
        ? {
            for (final id in members)
              id: id == userId ? split.payer : split.each,
          }
        : {
            for (final id in members) id: 0,
            ...peopleSplit(expense.amountKurus, people, userId),
          };
    lastPeople = people;
    final saved = _withId(
      Expense(
        id: '',
        title: expense.title,
        amountKurus: expense.amountKurus,
        category: expense.category,
        date: expense.date,
        owner: ExpenseOwner.shared,
        source: expense.source,
        note: expense.note,
        badge: expense.badge,
        billId: expense.billId,
        billType: expense.billType,
        recurringId: expense.recurringId,
        groupId: groupId,
        receiptId: expense.receiptId,
        receiptItems: expense.receiptItems,
      ),
      'expense-${_nextId++}',
    );
    groupRows.add(FakeGroupExpense(saved, shares, paidBy: userId));
    // group_balances: net = paid − owed (+ sent − received).
    group.monthPaid[userId] =
        (group.monthPaid[userId] ?? 0) + expense.amountKurus;
    group.nets[userId] = (group.nets[userId] ?? 0) + expense.amountKurus;
    shares.forEach((id, share) {
      group.nets[id] = (group.nets[id] ?? 0) - share;
      group.monthOwed[id] = (group.monthOwed[id] ?? 0) + share;
    });
    return _withId(
      saved,
      saved.id,
      shareKurus: shares[userId],
      createdBy: userId,
    );
  }

  FakeGroup _group(String id) => groups!.groups.firstWhere((g) => g.id == id);

  /// Deletes group expenses (as their creator would): their shares go too,
  /// and the group's balances are back to what they were.
  void removeGroupExpensesWhere(bool Function(Expense e) test) {
    for (final g in [...groupRows.where((g) => test(g.expense))]) {
      groupRows.remove(g);
      final group = _group(g.expense.groupId!);
      final amount = g.expense.amountKurus;
      group.monthPaid[g.paidBy] = (group.monthPaid[g.paidBy] ?? 0) - amount;
      group.nets[g.paidBy] = (group.nets[g.paidBy] ?? 0) - amount;
      g.shares.forEach((id, share) {
        group.nets[id] = (group.nets[id] ?? 0) + share;
      });
    }
  }

  @override
  Future<Expense> add(String userId, Expense expense) async {
    await before();
    final saved = _withId(expense, 'expense-${_nextId++}');
    of(userId).add(saved);
    return saved;
  }

  @override
  Future<void> addRecurring(String userId, List<Expense> expenses) async {
    await before();
    for (final e in expenses) {
      // unique (recurring_id, recurring_month): an existing one is skipped.
      final exists = of(userId).any(
        (x) =>
            x.recurringId == e.recurringId &&
            x.date.year == e.date.year &&
            x.date.month == e.date.month,
      );
      if (!exists) of(userId).add(_withId(e, 'expense-${_nextId++}'));
    }
  }

  /// Like record_group_recurring (0012): for the caller's current groups,
  /// every active item due this month whose payer is still a current member
  /// and that has no expense this month yet becomes a group expense paid by
  /// the payer, split equally between the current members.
  @override
  Future<int> recordGroupRecurring() async {
    await before();
    recordCalls++;
    final caller =
        currentUserId() ??
        (throw const PostgrestException(message: 'not_signed_in'));
    final today = DateTime.now();
    var recorded = 0;
    for (final r in groupRecurring) {
      final group = _group(r.groupId!);
      final payer = r.payerId;
      if (!group.hasCurrent(caller) ||
          payer == null ||
          !group.hasCurrent(payer) ||
          !isDueThisMonth(r, today)) {
        continue;
      }
      // unique (recurring_id, recurring_month)
      final exists = groupRows.any(
        (g) =>
            g.expense.recurringId == r.id &&
            g.expense.date.year == today.year &&
            g.expense.date.month == today.month,
      );
      if (exists) continue;
      await addGroupExpense(
        payer,
        r.groupId!,
        expenseForRecurring(r, dueDateInMonth(r, today.year, today.month)),
      );
      recorded++;
    }
    return recorded;
  }

  /// The receipt side of delete_expense. Set by FakeBackend.
  FakeReceiptRepository? receipts;

  /// How often [delete] reached the "database".
  int deleteCalls = 0;

  @override
  Future<Expense> update(String userId, Expense expense) async {
    await before();
    final list = of(userId);
    final i = list.indexWhere((e) => e.id == expense.id);
    // RLS: only my own personal row is updated.
    if (i == -1) {
      throw const PostgrestException(message: 'not found', code: 'PGRST116');
    }
    return list[i] = expense;
  }

  /// Like delete_expense (0018).
  @override
  Future<String?> delete(String expenseId) async {
    await before();
    deleteCalls++;
    final caller =
        currentUserId() ??
        (throw const PostgrestException(message: 'not_signed_in'));
    final personal = of(caller).where((e) => e.id == expenseId).firstOrNull;
    final group = groupRows
        .where(
          (g) =>
              g.expense.id == expenseId &&
              _group(g.expense.groupId!).hasCurrent(caller),
        )
        .firstOrNull;
    final expense = personal ?? group?.expense;
    if (expense == null) {
      throw const PostgrestException(message: 'expense_not_found');
    }
    if (group != null && group.paidBy != caller) {
      throw const PostgrestException(message: 'not_expense_payer');
    }
    if (expense.billId != null) {
      throw const PostgrestException(message: 'bill_expense_use_undo');
    }
    if (expense.recurringId != null) {
      throw const PostgrestException(
        message: 'recurring_expense_cannot_delete',
      );
    }
    if (personal != null) {
      of(caller).remove(personal);
    } else {
      removeGroupExpensesWhere((e) => e.id == expenseId);
    }
    final receiptId = expense.receiptId;
    if (receiptId == null) return null;
    final otherSide =
        of(caller).any((e) => e.receiptId == receiptId) ||
        groupRows.any((g) => g.expense.receiptId == receiptId);
    return receipts?.deleteSide(
      receiptId,
      keepShared: expense.groupId == null,
      otherSideExists: otherSide,
    );
  }
}

/// Stand-in for public.budgets + budget_categories (0020): one limit per
/// id, a category in at most one limit per user.
class FakeBudgetRepository with FakeCalls implements BudgetRepository {
  final rows = <String, List<BudgetLimit>>{};
  var _nextId = 0;

  List<BudgetLimit> of(String userId) => rows.putIfAbsent(userId, () => []);

  @override
  Future<List<BudgetLimit>> fetch(String userId) async {
    await before();
    return [...of(userId)]; // insertion order, like `order by created_at`
  }

  @override
  Future<String> save(String userId, BudgetLimit limit) async {
    await before();
    final list = of(userId);
    // The primary key (user_id, category_id) of budget_categories.
    if (list.any((l) => l.id != limit.id && limit.categories.any(l.contains))) {
      throw StateError('category_already_limited');
    }
    final id = limit.id.isEmpty ? 'limit-new-${_nextId++}' : limit.id;
    final saved = BudgetLimit(
      id: id,
      name: limit.name,
      categories: limit.categories,
      limitKurus: limit.limitKurus,
    );
    final i = list.indexWhere((l) => l.id == id);
    // An edited limit keeps its place.
    if (i >= 0) {
      list[i] = saved;
    } else {
      list.add(saved);
    }
    return id;
  }

  @override
  Future<void> remove(String userId, String limitId) async {
    await before();
    of(userId).removeWhere((l) => l.id == limitId);
  }
}

/// Stand-in for public.categories (my custom ones) and save_category /
/// delete_category (0020).
class FakeCategoryRepository with FakeCalls implements CategoryRepository {
  /// The signed-in user's custom categories (one user is enough here).
  final custom = <ExpenseCategory>[];
  var _nextId = 0;

  /// What countExpenses / delete report (the fake keeps no link to the
  /// expenses).
  int expenseCount = 0;

  @override
  Future<List<ExpenseCategory>> fetchCustom(String userId) async {
    await before();
    return [...custom];
  }

  @override
  Future<ExpenseCategory> save({
    String? id,
    required String name,
    required String iconName,
    required String colorName,
  }) async {
    await before();
    final saved = ExpenseCategory.custom(
      id: id ?? 'cat-${_nextId++}',
      name: name,
      iconName: iconName,
      colorName: colorName,
    );
    final i = custom.indexOf(saved);
    if (i >= 0) {
      custom[i] = saved;
    } else {
      custom.add(saved);
    }
    return saved;
  }

  @override
  Future<int> countExpenses(String categoryId) async {
    await before();
    return expenseCount;
  }

  @override
  Future<int> delete(String categoryId) async {
    await before();
    custom.removeWhere((c) => c.id == categoryId);
    return expenseCount;
  }
}

/// Stand-in for public.bills + public.recurring_expenses, with the same
/// behaviour as mark_bill_paid / undo_bill_paid (0009).
class FakeBillsRepository with FakeCalls implements BillsRepository {
  FakeBillsRepository(this._expenses, {required this.currentUserId});

  final FakeExpenseRepository _expenses;

  /// The signed-in user (auth.uid() in mark_bill_paid / undo_bill_paid).
  final String? Function() currentUserId;

  final bills = <String, List<Bill>>{};
  final recurring = <String, List<RecurringExpense>>{};

  /// Group bills (any member of the group sees them).
  final groupBills = <Bill>[];
  int _nextId = 1;

  List<Bill> billsOf(String userId) => bills.putIfAbsent(userId, () => []);

  List<RecurringExpense> recurringOf(String userId) =>
      recurring.putIfAbsent(userId, () => []);

  String _ownerOf(String billId) =>
      bills.entries.firstWhere((e) => e.value.any((b) => b.id == billId)).key;

  String _caller() =>
      currentUserId() ??
      (throw const PostgrestException(message: 'not_signed_in'));

  FakeGroup _group(String id) =>
      _expenses.groups!.groups.firstWhere((g) => g.id == id);

  int _groupBillIndex(String billId) =>
      groupBills.indexWhere((b) => b.id == billId);

  @override
  Future<List<Bill>> fetchBills(String userId) async {
    await before();
    // RLS: group bills only of groups I'm a current member of.
    return [
      ...billsOf(userId),
      for (final b in groupBills)
        if (_group(b.groupId!).hasCurrent(userId)) b,
    ];
  }

  @override
  Future<Bill> addBill(String userId, Bill bill) async {
    await before();
    final groupId = bill.groupId;
    if (groupId != null && !_group(groupId).hasCurrent(userId)) {
      // Like the insert policy (0004): members only.
      throw const PostgrestException(message: 'new row violates RLS');
    }
    // A scanned bill brings its own id; saving it again finds the same row
    // (like the 23505 handling in the Supabase repository).
    if (bill.id.isNotEmpty) {
      for (final b in [...billsOf(userId), ...groupBills]) {
        if (b.id == bill.id) return b;
      }
    }
    final saved = Bill(
      id: bill.id.isNotEmpty ? bill.id : 'bill-${_nextId++}',
      type: bill.type,
      amountKurus: bill.amountKurus,
      dueDate: bill.dueDate,
      owner: bill.owner,
      groupId: groupId,
      company: bill.company,
      periodMonth: bill.periodMonth,
      imagePath: bill.imagePath,
    );
    if (groupId == null) {
      billsOf(userId).add(saved);
    } else {
      groupBills.add(saved);
    }
    return saved;
  }

  @override
  Future<String> markPaid(Bill bill) async {
    await before();
    final i = _groupBillIndex(bill.id);
    if (i >= 0) return _markGroupBillPaid(i);

    final userId = _ownerOf(bill.id);
    final expenses = _expenses.of(userId);
    // Already paid: same expense (unique bill_id).
    for (final e in expenses) {
      if (e.billId == bill.id) return e.id;
    }
    final now = DateTime.now();
    final list = billsOf(userId);
    final j = list.indexWhere((b) => b.id == bill.id);
    list[j] = list[j].copyWith(paidAt: now, paidBy: userId);
    final id = 'expense-paid-${bill.id}';
    expenses.add(expenseForPaidBill(bill, now, id: id));
    return id;
  }

  /// Like mark_bill_paid (0011) for a group bill: a group expense paid by
  /// the caller, split equally.
  Future<String> _markGroupBillPaid(int i) async {
    final bill = groupBills[i];
    for (final g in _expenses.groupRows) {
      if (g.expense.billId == bill.id) return g.expense.id;
    }
    final caller = _caller();
    final now = DateTime.now();
    final saved = await _expenses.addGroupExpense(
      caller,
      bill.groupId!,
      expenseForPaidBill(bill, now, id: ''),
    );
    groupBills[i] = bill.copyWith(paidAt: now, paidBy: caller);
    return saved.id;
  }

  @override
  Future<void> undoPaid(String billId) async {
    await before();
    final i = _groupBillIndex(billId);
    if (i >= 0) {
      final bill = groupBills[i];
      if (!bill.isPaid) return;
      // 0011: only whoever paid it (only they can delete its expense).
      if (bill.paidBy != _caller()) {
        throw const PostgrestException(message: 'only_payer_can_undo');
      }
      _expenses.removeGroupExpensesWhere((e) => e.billId == billId);
      groupBills[i] = bill.copyWith(paidAt: null);
      return;
    }
    final userId = _ownerOf(billId);
    _expenses.of(userId).removeWhere((e) => e.billId == billId);
    final list = billsOf(userId);
    final j = list.indexWhere((b) => b.id == billId);
    list[j] = list[j].copyWith(paidAt: null);
  }

  /// Shared recurring items live in the expenses fake, which records them.
  List<RecurringExpense> get groupRecurring => _expenses.groupRecurring;

  @override
  Future<List<RecurringExpense>> fetchRecurring(String userId) async {
    await before();
    // RLS: group items only of groups I'm a current member of.
    return [
      ...recurringOf(userId),
      for (final r in groupRecurring)
        if (_group(r.groupId!).hasCurrent(userId)) r,
    ];
  }

  /// Like the 0012 policies: a shared item only by the group owner, with a
  /// payer who is a current member (stopping needs only the owner).
  void _checkOwner(RecurringExpense r, {bool stopping = false}) {
    final group = _group(r.groupId!);
    final payer = r.payerId;
    if (!group.details.isOwnedBy(_caller()) ||
        (!stopping && (payer == null || !group.hasCurrent(payer)))) {
      throw const PostgrestException(message: onlyOwnerRecurringCode);
    }
  }

  @override
  Future<RecurringExpense> addRecurring(
    String userId,
    RecurringExpense r,
  ) async {
    await before();
    if (r.isShared) _checkOwner(r);
    final saved = RecurringExpense(
      id: 'recurring-${_nextId++}',
      title: r.title,
      amountKurus: r.amountKurus,
      dayOfMonth: r.dayOfMonth,
      category: r.category,
      owner: r.owner,
      groupId: r.groupId,
      payerId: r.payerId,
    );
    if (r.isShared) {
      groupRecurring.add(saved);
    } else {
      recurringOf(userId).add(saved);
    }
    return saved;
  }

  @override
  Future<RecurringExpense> updateRecurring(RecurringExpense r) async {
    await before();
    if (r.isShared) {
      _checkOwner(r);
      final i = groupRecurring.indexWhere((x) => x.id == r.id);
      groupRecurring[i] = r;
    } else {
      final list = recurringOf(_caller());
      final i = list.indexWhere((x) => x.id == r.id);
      if (i < 0) {
        throw const PostgrestException(message: onlyOwnerRecurringCode);
      }
      list[i] = r;
    }
    return r;
  }

  @override
  Future<void> stopRecurring(String recurringId) async {
    await before();
    final i = groupRecurring.indexWhere((x) => x.id == recurringId);
    if (i >= 0) {
      _checkOwner(groupRecurring[i], stopping: true);
      groupRecurring.removeAt(i);
    } else {
      recurringOf(_caller()).removeWhere((x) => x.id == recurringId);
    }
  }
}

/// In-memory receipts bucket + scan-receipt function + save_receipt.
class FakeReceiptRepository with FakeCalls implements ReceiptRepository {
  FakeReceiptRepository(this._expenses);

  final FakeExpenseRepository _expenses;

  /// What the "function" answers for the next scans.
  ScannedReceipt nextAnswer = const ScannedReceipt(
    status: ScanStatus.unreadable,
  );

  /// When set, scan() throws this instead of answering.
  Object? scanError;

  /// Photos currently "in Storage".
  final photos = <String>{};
  final deleted = <String>[];
  final scanned = <String>[];
  final saved =
      <
        String,
        ({
          ScannedReceipt receipt,
          String imagePath,
          String? groupId,
          DateTime? countedAt,
        })
      >{};
  int _nextId = 1;

  /// receipt id → the "Ortak kısım adı" save got (task 42).
  final sharedLabels = <String, String>{};

  /// receipt id → the other member save was told paid (task 44).
  final paidBy = <String, String>{};

  @override
  Future<String> uploadPhoto(
    String userId,
    Uint8List bytes,
    String extension,
  ) async {
    await before();
    final path = receiptPhotoPath(userId, 'photo-${_nextId++}', extension);
    photos.add(path);
    return path;
  }

  /// When set, scan() answers with this bill instead of [nextAnswer].
  ScannedBill? nextBill;

  /// When set, scan() answers with this function JSON, parsed like the
  /// real repository does (so the answer carries its JSON, task 49).
  Map<String, dynamic>? nextJson;

  @override
  Future<ScanAnswer> scan(String imagePath) async {
    await before();
    scanned.add(imagePath);
    final error = scanError;
    if (error != null) throw error;
    final json = nextJson;
    if (json != null) return parseScanDocument(json);
    final bill = nextBill;
    return bill != null ? BillAnswer(bill) : ReceiptAnswer(nextAnswer);
  }

  @override
  Future<void> deletePhoto(String imagePath) async {
    photos.remove(imagePath);
    deleted.add(imagePath);
  }

  @override
  Future<Uint8List> downloadPhoto(String imagePath) async {
    await before();
    if (!photos.contains(imagePath)) throw StateError('No photo $imagePath');
    return Uint8List(10);
  }

  @override
  Future<String> save({
    required String receiptId,
    required ScannedReceipt receipt,
    required String imagePath,
    String? groupId,
    DateTime? countedAt,
    String? sharedLabel,
    String? paidBy,
  }) async {
    await before();
    if (sharedLabel != null) sharedLabels[receiptId] = sharedLabel;
    if (paidBy != null) this.paidBy[receiptId] = paidBy;
    final userId = imagePath.split('/').first;
    // Like save_receipt + the receipt's own date (task 41).
    final expenseDate = countedAt ?? receipt.purchasedAt ?? DateTime.now();
    final id = 'expense-$receiptId';
    // Like save_receipt: the same id again changes nothing.
    if (saved.containsKey(receiptId)) return savedIds[receiptId]!;
    final split = splitReceipt(
      receipt.items,
      discountKurus: receipt.discountKurus,
    );
    final shared = split.shared;
    if (receipt.items.any((i) => i.shared) && groupId == null) {
      throw const PostgrestException(message: 'shared_items_need_group');
    }
    String? groupExpenseId;
    if (shared != null) {
      // Through add_group_expense, like 0011 (refuses a non-member).
      final groupExpense = await _expenses.addGroupExpense(
        userId,
        groupId!,
        Expense(
          id: '',
          title: receipt.merchant,
          amountKurus: shared.amountKurus,
          category: shared.category,
          date: expenseDate,
          owner: ExpenseOwner.shared,
          source: ExpenseSource.receipt,
          badge: receipt.badge,
          receiptId: receiptId,
          receiptItems: _categoryItems(receipt, shared: true),
        ),
      );
      groupExpenseId = groupExpense.id;
    }
    saved[receiptId] = (
      receipt: receipt,
      imagePath: imagePath,
      groupId: groupId,
      countedAt: countedAt,
    );
    final mine = split.mine;
    if (mine != null) {
      _expenses
          .of(userId)
          .insert(
            0,
            Expense(
              id: id,
              title: receipt.merchant,
              amountKurus: mine.amountKurus,
              category: mine.category,
              date: expenseDate,
              owner: ExpenseOwner.me,
              source: ExpenseSource.receipt,
              badge: receipt.badge,
              receiptId: receiptId,
              receiptItems: _categoryItems(receipt, shared: false),
            ),
          );
    }
    return savedIds[receiptId] = mine != null ? id : groupExpenseId!;
  }

  /// receipt id → the expense id save returned.
  final savedIds = <String, String>{};

  /// The receipt part of delete_expense (0018). With the other side still
  /// there, only the deleted side's items go and the receipt keeps the
  /// other side's total and discount (and its photo). Otherwise the receipt
  /// goes and its photo path is returned (the app deletes the file).
  String? deleteSide(
    String receiptId, {
    required bool keepShared,
    required bool otherSideExists,
  }) {
    final s = saved[receiptId];
    if (s == null) return null;
    if (!otherSideExists) {
      saved.remove(receiptId);
      savedIds.remove(receiptId);
      return s.imagePath;
    }
    final receipt = s.receipt;
    final split = splitReceipt(
      receipt.items,
      discountKurus: receipt.discountKurus,
    );
    final kept = keepShared ? split.shared : split.mine;
    final items = [
      for (final i in receipt.items)
        if (i.shared == keepShared) i,
    ];
    final itemsTotal = items.fold(0, (sum, i) => sum + i.totalKurus);
    final keptAmount = kept?.amountKurus ?? itemsTotal;
    saved[receiptId] = (
      receipt: ScannedReceipt(
        status: receipt.status,
        merchant: receipt.merchant,
        badge: receipt.badge,
        purchasedAt: receipt.purchasedAt,
        totalKurus: keptAmount,
        discountKurus: itemsTotal - keptAmount < 0
            ? 0
            : itemsTotal - keptAmount,
        items: items,
        model: receipt.model,
      ),
      imagePath: s.imagePath,
      groupId: s.groupId,
      countedAt: s.countedAt,
    );
    return null;
  }

  /// Like the expenses query's embedded receipt_items: one side's items.
  static List<CategoryItem> _categoryItems(
    ScannedReceipt receipt, {
    required bool shared,
  }) => [
    for (final i in receipt.items)
      if (i.shared == shared) (category: i.category, totalKurus: i.totalKurus),
  ];

  /// What [photoUrl] answers (null: no link, the detail shows no photo).
  String? photoUrlAnswer;
  final photoUrlRequests = <String>[];

  @override
  Future<SavedReceipt> fetchReceipt(String receiptId) async {
    await before();
    final s = saved[receiptId];
    if (s == null) {
      throw const PostgrestException(message: 'not found', code: 'PGRST116');
    }
    // The group expense of this receipt, like the embedded
    // expenses(group_id, user_id, expense_shares(...)).
    final group = _expenses.groupRows
        .where((g) => g.expense.receiptId == receiptId)
        .firstOrNull;
    return SavedReceipt(
      receipt: s.receipt,
      imagePath: s.imagePath,
      groupId: group?.expense.groupId,
      payerId: group?.paidBy,
      groupShares: group == null ? const {} : Map.of(group.shares),
    );
  }

  @override
  Future<String?> photoUrl(String imagePath) async {
    photoUrlRequests.add(imagePath);
    return photoUrlAnswer;
  }
}
