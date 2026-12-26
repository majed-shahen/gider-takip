import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/category_lookup.dart';
import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../auth/providers/auth_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../groups/providers/groups_providers.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/bank_repository.dart';
import '../data/bank_transaction.dart';
import '../data/sms_parser.dart';
import '../data/sms_source.dart';
import '../../../core/l10n/l10n.dart';

final smsSourceProvider = Provider<SmsSource>((ref) => AndroidSmsSource());

final bankRepositoryProvider = Provider<BankRepository>(
  (ref) => SupabaseBankRepository(
    Supabase.instance.client,
    ref.watch(categoryLookupProvider),
  ),
);

/// How far back the inbox is read. Older purchases are probably already
/// recorded (or forgotten).
const bankInboxWindow = Duration(days: 30);

/// What happened to a pasted SMS ("SMS yapıştır").
enum PasteResult {
  added,
  alreadyKnown,
  transfer,
  noPurchase;

  String get message => switch (this) {
    added => currentL10n.bankPasteAdded,
    alreadyKnown => currentL10n.bankPasteKnown,
    transfer => currentL10n.bankPasteTransfer,
    noPurchase => currentL10n.bankPasteNoPurchase,
  };
}

/// The bank purchases waiting on BankAlert (status pending).
class BankTransactionsNotifier extends AsyncNotifier<List<BankTransaction>> {
  BankRepository get _repo => ref.read(bankRepositoryProvider);

  String? get _userId => ref.read(authProvider)?.id;

  @override
  Future<List<BankTransaction>> build() async {
    // Reload for every user / sign-in (see userSessionProvider).
    final session = ref.watch(userSessionProvider);
    if (session == null) return const [];
    return _repo.fetchPending(session.$1);
  }

  List<BankTransaction> get _current => state.value ?? const [];

  /// Parses [messages] on the phone and saves the purchases as candidates.
  /// The messages themselves are dropped right here. Returns how many new
  /// candidates there are.
  Future<int> addSms(Iterable<RawSms> messages) async {
    final purchases = <String, BankPurchase>{};
    for (final sms in messages) {
      final parsed = parseBankSms(
        sms.body,
        sender: sms.sender,
        receivedAt: sms.receivedAt,
      );
      if (parsed is BankPurchase) purchases[parsed.fingerprint] = parsed;
    }
    return _addPurchases(purchases.values.toList());
  }

  /// Reads the inbox of the last [bankInboxWindow] (when reading is on and
  /// allowed). Never throws: offline or a channel error just finds nothing.
  Future<int> readInbox() async {
    if (!ref.read(bankReadingEnabledProvider)) return 0;
    final source = ref.read(smsSourceProvider);
    try {
      if (await source.status() != SmsPermission.granted) return 0;
      final messages = await source.readInbox(
        DateTime.now().subtract(bankInboxWindow),
      );
      return await addSms(messages);
    } on Object {
      return 0;
    }
  }

  /// "SMS yapıştır".
  Future<PasteResult> addPasted(String text) async {
    final parsed = parseBankSms(text, receivedAt: DateTime.now());
    return switch (parsed) {
      BankPurchase() =>
        await _addPurchases([parsed]) > 0
            ? PasteResult.added
            : PasteResult.alreadyKnown,
      IgnoredSms(reason: IgnoreReason.transfer || IgnoreReason.incoming) =>
        PasteResult.transfer,
      IgnoredSms() => PasteResult.noPurchase,
    };
  }

  Future<int> _addPurchases(List<BankPurchase> purchases) async {
    final userId = _userId;
    if (userId == null || purchases.isEmpty) return 0;
    final added = await _repo.addCandidates(userId, purchases);
    if (added > 0 && ref.mounted) {
      state = AsyncData(await _repo.fetchPending(userId));
    }
    return added;
  }

  /// Kaydet. Throws if it couldn't be saved (the card stays). [spentAt]:
  /// another date than the SMS's (task 41).
  Future<void> save(
    BankTransaction tx, {
    required ExpenseCategory category,
    String? groupId,
    DateTime? spentAt,
  }) async {
    final expenseId = await _repo.save(
      tx,
      category: category,
      groupId: groupId,
      spentAt: spentAt,
    );
    _drop(tx.id);
    if (groupId == null) {
      ref
          .read(expensesProvider.notifier)
          .insertSaved(
            Expense(
              id: expenseId,
              title: tx.title,
              amountKurus: tx.amountKurus,
              category: category,
              date: spentAt ?? tx.occurredAt,
              owner: ExpenseOwner.me,
              source: ExpenseSource.bank,
            ),
          );
    } else {
      // My share and the balances come from the database.
      ref.invalidate(expensesProvider);
      ref.invalidate(myGroupsProvider);
    }
  }

  /// "Aynı harcama, birleştir": no new expense.
  Future<void> merge(BankTransaction tx, Expense existing) async {
    await _repo.merge(tx.id, existing.id);
    _drop(tx.id);
  }

  /// Yoksay: the same SMS never comes back (its fingerprint stays).
  Future<void> ignore(BankTransaction tx) async {
    await _repo.ignore(tx.id);
    _drop(tx.id);
  }

  void _drop(String id) {
    if (!ref.mounted) return;
    state = AsyncData([
      for (final t in _current)
        if (t.id != id) t,
    ]);
  }
}

final bankTransactionsProvider =
    AsyncNotifierProvider<BankTransactionsNotifier, List<BankTransaction>>(
      BankTransactionsNotifier.new,
    );

/// The number on Profil's row and Home's banner.
final pendingBankCountProvider = Provider<int>(
  (ref) => ref.watch(bankTransactionsProvider).value?.length ?? 0,
);

/// The SMS permission; re-checked when the app comes back (the user may
/// have changed it in Android settings).
class SmsPermissionNotifier extends AsyncNotifier<SmsPermission> {
  @override
  Future<SmsPermission> build() => ref.read(smsSourceProvider).status();

  /// Android's permission dialog.
  Future<SmsPermission> request() async {
    final result = await ref.read(smsSourceProvider).request();
    if (ref.mounted) state = AsyncData(result);
    return result;
  }
}

final smsPermissionProvider =
    AsyncNotifierProvider<SmsPermissionNotifier, SmsPermission>(
      SmsPermissionNotifier.new,
    );

/// Reads bank SMS while "Banka mesajlarını oku" is on and allowed: the
/// inbox of the last [bankInboxWindow] on start and whenever the app comes
/// back, and new messages while it's open. Kept alive by the App widget.
final bankSyncProvider = Provider<void>((ref) {
  final session = ref.watch(userSessionProvider);
  final enabled = ref.watch(bankReadingEnabledProvider);
  final permission = ref.watch(smsPermissionProvider).value;

  final active =
      session != null && enabled && permission == SmsPermission.granted;
  final source = ref.read(smsSourceProvider);
  // The same switch controls the notification for an SMS that arrives
  // while the app is closed (BankSmsReceiver.kt reads this flag). Written
  // only once the switch and permission are known (not while loading).
  final known =
      session == null ||
      (ref.watch(profileProvider).hasValue && permission != null);
  if (known) source.setBackgroundEnabled(active).ignore();
  Future<void> readInbox() =>
      ref.read(bankTransactionsProvider.notifier).readInbox();

  // When the app comes back: re-check the permission (it may have changed
  // in Android settings) and read what arrived while it was closed.
  final lifecycle = AppLifecycleListener(
    onResume: () {
      ref.invalidate(smsPermissionProvider);
      if (active) unawaited(readInbox());
    },
  );
  ref.onDispose(lifecycle.dispose);

  if (!active) return;
  unawaited(readInbox());
  final subscription = source.incoming().listen(
    (sms) => ref.read(bankTransactionsProvider.notifier).addSms([sms]).ignore(),
    onError: (_) {},
  );
  ref.onDispose(subscription.cancel);
});
