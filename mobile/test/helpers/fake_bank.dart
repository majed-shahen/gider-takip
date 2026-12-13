import 'dart:async';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/features/bank/data/bank_repository.dart';
import 'package:mobile/features/bank/data/bank_transaction.dart';
import 'package:mobile/features/bank/data/sms_parser.dart';
import 'package:mobile/features/bank/data/sms_source.dart';

import 'fake_data_repositories.dart';

/// The phone's SMS in tests: the permission, the inbox and new messages.
/// Default: not Android (unsupported), so nothing is read.
class FakeSmsSource implements SmsSource {
  SmsPermission permission = SmsPermission.unsupported;

  /// What Android's dialog answers.
  SmsPermission requestAnswer = SmsPermission.granted;

  final inbox = <RawSms>[];
  final _incoming = StreamController<RawSms>.broadcast();

  int requests = 0;
  int inboxReads = 0;
  int settingsOpened = 0;

  /// The flag BankSmsReceiver.kt reads (null: never written).
  bool? backgroundEnabled;

  /// An SMS arriving while the app is open.
  void receive(RawSms sms) => _incoming.add(sms);

  @override
  Future<SmsPermission> status() async => permission;

  @override
  Future<SmsPermission> request() async {
    requests++;
    permission = requestAnswer;
    return permission;
  }

  @override
  Future<List<RawSms>> readInbox(DateTime since) async {
    inboxReads++;
    if (permission != SmsPermission.granted) return const [];
    return [
      for (final sms in inbox)
        if (sms.receivedAt.isAfter(since)) sms,
    ];
  }

  @override
  Stream<RawSms> incoming() => _incoming.stream;

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<void> setBackgroundEnabled(bool enabled) async =>
      backgroundEnabled = enabled;
}

/// One row of the fake public.bank_transactions.
class FakeBankRow {
  FakeBankRow(this.userId, this.tx, this.fingerprint);

  final String userId;
  final BankTransaction tx;
  final String fingerprint;
  String status = 'pending';
  String? expenseId;
}

/// Stand-in for bank_transactions + save_bank_expense (0017).
class FakeBankRepository with FakeCalls implements BankRepository {
  FakeBankRepository(this._expenses);

  final FakeExpenseRepository _expenses;
  final rows = <FakeBankRow>[];
  int _nextId = 1;

  List<FakeBankRow> of(String userId) => [
    for (final r in rows)
      if (r.userId == userId) r,
  ];

  @override
  Future<List<BankTransaction>> fetchPending(String userId) async {
    await before();
    final pending = [
      for (final r in of(userId))
        if (r.status == 'pending') r.tx,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    return pending;
  }

  @override
  Future<int> addCandidates(String userId, List<BankPurchase> purchases) async {
    await before();
    var added = 0;
    for (final p in purchases) {
      // unique (user_id, fingerprint): duplicates are skipped.
      if (of(userId).any((r) => r.fingerprint == p.fingerprint)) continue;
      rows.add(
        FakeBankRow(
          userId,
          BankTransaction(
            id: 'bank-${_nextId++}',
            bank: p.bank,
            merchant: p.merchant,
            amountKurus: p.amountKurus,
            occurredAt: p.occurredAt,
            kind: p.kind,
          ),
          p.fingerprint,
        ),
      );
      added++;
    }
    return added;
  }

  FakeBankRow _row(String txId) => rows.firstWhere((r) => r.tx.id == txId);

  @override
  Future<String> save(
    BankTransaction tx, {
    required ExpenseCategory category,
    String? groupId,
    DateTime? spentAt,
  }) async {
    await before();
    final row = _row(tx.id);
    // A retried save returns the same expense.
    if (row.status == 'added' && row.expenseId != null) return row.expenseId!;
    final expense = Expense(
      id: 'bank-expense-${tx.id}',
      title: tx.title,
      amountKurus: tx.amountKurus,
      category: category,
      date: spentAt ?? tx.occurredAt,
      owner: ExpenseOwner.me,
      source: ExpenseSource.bank,
    );
    final String id;
    if (groupId == null) {
      _expenses.of(row.userId).add(expense);
      id = expense.id;
    } else {
      id = (await _expenses.addGroupExpense(row.userId, groupId, expense)).id;
    }
    row
      ..status = 'added'
      ..expenseId = id;
    return id;
  }

  @override
  Future<void> merge(String txId, String expenseId) async {
    await before();
    _row(txId)
      ..status = 'merged'
      ..expenseId = expenseId;
  }

  @override
  Future<void> ignore(String txId) async {
    await before();
    _row(txId).status = 'ignored';
  }
}
