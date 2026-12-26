import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:mobile/core/l10n/app_language.dart';
import 'package:mobile/core/l10n/language_store.dart';
import 'package:mobile/core/providers/today_provider.dart';
import 'package:mobile/features/auth/data/app_user.dart';
import 'package:mobile/features/auth/data/auth_repository.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/bank/providers/bank_providers.dart';
import 'package:mobile/features/bills/providers/bills_providers.dart';
import 'package:mobile/features/budget/providers/budget_providers.dart';
import 'package:mobile/features/categories/providers/categories_providers.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';
import 'package:mobile/features/groups/providers/groups_providers.dart';
import 'package:mobile/features/notifications/data/reminder_settings.dart';
import 'package:mobile/features/notifications/providers/notification_center_providers.dart';
import 'package:mobile/features/notifications/providers/notification_providers.dart';
import 'package:mobile/features/profile/data/data_reset_repository.dart';
import 'package:mobile/features/profile/data/profile.dart';
import 'package:mobile/features/profile/data/profile_repository.dart';
import 'package:mobile/features/profile/providers/language_provider.dart';
import 'package:mobile/features/profile/providers/profile_providers.dart';
import 'package:mobile/features/report/providers/report_providers.dart';
import 'package:mobile/features/scan/data/receipt_math.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';
import 'package:mobile/features/scan/providers/scan_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'fake_bank.dart';
import 'fake_data_repositories.dart';
import 'fake_groups_repository.dart';
import 'fake_notifications.dart';
import 'fake_report_repository.dart';
import 'sample_bills.dart';
import 'sample_budget_limits.dart';
import 'sample_expenses.dart';
import 'sample_groups.dart';

export 'fake_bank.dart';
export 'fake_data_repositories.dart';
export 'fake_groups_repository.dart';
export 'fake_notifications.dart';
export 'fake_report_repository.dart';

/// The test account, already registered in every [FakeBackend].
const testEmail = 'majed@example.com';
const testPassword = 'secret1';
const testUserId = 'user-majed';

/// In-memory stand-in for Supabase Auth + public.profiles, so tests never
/// touch the network. Use [overrides] in a ProviderScope / ProviderContainer.
class FakeBackend {
  /// [signedIn]: start with the test user's session "restored", like
  /// Supabase.initialize does after an app restart.
  /// [confirmEmail]: sign-up returns no session, like Supabase with
  /// "Confirm email" on.
  FakeBackend({bool signedIn = true, bool confirmEmail = false}) {
    profiles.rows[testUserId] = const Profile(
      displayName: 'Majed',
      monthlyIncomeKurus: 2200000,
    );
    // The test user's data = the mockup numbers (₺13.680 spent, 4 bills,
    // rent). Reversed, so the newest sample is the "last added" row and
    // comes first on its day, like `created_at desc`.
    final now = DateTime.now();
    expenses.of(testUserId).addAll(buildSampleExpenses(now).reversed);
    bills.billsOf(testUserId).addAll(buildSampleBills(now));
    bills.recurringOf(testUserId).addAll(sampleRecurringExpenses);
    budget.of(testUserId).addAll(sampleBudgetLimits);
    groups.groups.addAll(buildSampleGroups(testUserId));
    expenses.groups = groups;
    expenses.receipts = receipts;
    expenses.currentUserId = () => auth.currentUser?.id;
    auth = FakeAuthRepository(profiles, confirmEmail: confirmEmail)
      .._accounts[testEmail] = FakeAccount(testUserId, testPassword);
    if (signedIn) {
      auth._current = const AppUser(id: testUserId, email: testEmail);
    }
  }

  late final FakeAuthRepository auth;
  final profiles = FakeProfileRepository();
  final expenses = FakeExpenseRepository();
  late final bills = FakeBillsRepository(
    expenses,
    currentUserId: () => auth.currentUser?.id,
  );
  final budget = FakeBudgetRepository();
  final categories = FakeCategoryRepository();
  late final receipts = FakeReceiptRepository(expenses);
  late final groups = FakeGroupsRepository(
    currentUserId: () => auth.currentUser?.id,
    displayName: (id) => profiles.rows[id]?.displayName ?? id,
  );
  late final reset = FakeDataResetRepository(this);
  late final bank = FakeBankRepository(expenses);
  final sms = FakeSmsSource();
  final notifications = FakeNotifications();
  final notificationCenter = FakeNotificationCenter();
  late final reports = FakeReportRepository(
    currentUserId: () => auth.currentUser?.id,
  );

  /// Texts sent to the share sheet (share_plus is replaced in tests).
  final sharedTexts = <String>[];

  /// The phone's cameras. Default: none, so Fiş tara shows "Kamera
  /// bulunamadı". Tests can replace it (e.g. to count camera starts).
  Future<List<CameraDescription>> Function() cameraList = () async => const [];

  /// The app's clock (todayProvider). Tests move it to cross midnight.
  DateTime Function() clock = DateTime.now;

  List<Override> get overrides => [
    authRepositoryProvider.overrideWithValue(auth),
    profileRepositoryProvider.overrideWithValue(profiles),
    expenseRepositoryProvider.overrideWithValue(expenses),
    billsRepositoryProvider.overrideWithValue(bills),
    budgetRepositoryProvider.overrideWithValue(budget),
    categoryRepositoryProvider.overrideWithValue(categories),
    receiptRepositoryProvider.overrideWithValue(receipts),
    groupsRepositoryProvider.overrideWithValue(groups),
    dataResetRepositoryProvider.overrideWithValue(reset),
    reportRepositoryProvider.overrideWithValue(reports),
    bankRepositoryProvider.overrideWithValue(bank),
    smsSourceProvider.overrideWithValue(sms),
    localNotificationsProvider.overrideWithValue(notifications),
    notificationCenterRepositoryProvider.overrideWithValue(notificationCenter),
    shareTextProvider.overrideWithValue((text) async => sharedTexts.add(text)),
    cameraListProvider.overrideWithValue(() => cameraList()),
    clockProvider.overrideWithValue(() => clock()),
    // Task 51: tests are Turkish (the test platform's locale is en_US)
    // unless a test sets [phoneLanguage] or chooses English.
    phoneLanguageProvider.overrideWithValue(phoneLanguage),
    languageStoreProvider.overrideWithValue(languageStore),
  ];

  /// The phone's language (task 51); Turkish by default.
  AppLanguage phoneLanguage = AppLanguage.tr;

  final languageStore = FakeLanguageStore();

  /// Like the app: no automatic retries, so a failure stays visible (and no
  /// retry timers are left running at the end of a test).
  static Duration? noRetry(int _, Object _) => null;

  ProviderContainer container() {
    final container = ProviderContainer(overrides: overrides, retry: noRetry);
    // Build authProvider now (it subscribes to auth events).
    container.read(authProvider);
    return container;
  }

  /// Waits until the signed-in user's data is loaded (for provider tests).
  static Future<void> loaded(ProviderContainer container) async {
    await container.read(expensesProvider.future);
    await container.read(billsProvider.future);
    await container.read(budgetLimitsProvider.future);
  }
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository(this._profiles, {required this.confirmEmail});

  final FakeProfileRepository _profiles;
  bool confirmEmail;

  /// The next call fails with this, then it's cleared.
  AuthFailureKind? failNext;

  final _accounts = <String, FakeAccount>{};
  final _events = StreamController<AppUser?>.broadcast();
  AppUser? _current;
  int _nextId = 1;

  /// How many sign-up and reset codes were "emailed".
  int signupCodesSent = 0;
  int resetCodesSent = 0;

  /// Adds an account whose email isn't confirmed yet (signed up while
  /// "Confirm email" was on, the code never entered).
  void addUnconfirmed(String email, String password) {
    final id = 'user-${_nextId++}';
    _accounts[email] = FakeAccount(id, password, confirmed: false);
    _profiles.rows[id] = const Profile(
      displayName: 'Elif',
      monthlyIncomeKurus: 0,
    );
  }

  bool isConfirmed(String email) => _accounts[email]?.confirmed ?? false;

  void _checkCode(String code) {
    if (code != fakeOtpCode) {
      throw const AuthFailure(AuthFailureKind.invalidCode);
    }
  }

  AppUser _signInAs(String email) {
    final user = AppUser(id: _accounts[email]!.id, email: email);
    _setCurrent(user);
    return user;
  }

  void _maybeFail() {
    final kind = failNext;
    if (kind == null) return;
    failNext = null;
    throw AuthFailure(kind);
  }

  void _setCurrent(AppUser? user) {
    _current = user;
    _events.add(user);
  }

  @override
  AppUser? get currentUser => _current;

  @override
  Stream<AppUser?> authStateChanges() => _events.stream;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    _maybeFail();
    final account = _accounts[email];
    if (account == null || account.password != password) {
      throw const AuthFailure(AuthFailureKind.invalidCredentials);
    }
    if (!account.confirmed) {
      throw const AuthFailure(AuthFailureKind.emailNotConfirmed);
    }
    return _signInAs(email);
  }

  @override
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    _maybeFail();
    if (_accounts.containsKey(email)) {
      throw const AuthFailure(AuthFailureKind.emailInUse);
    }
    final id = 'user-${_nextId++}';
    _accounts[email] = FakeAccount(id, password, confirmed: !confirmEmail);
    // Like the 0002 trigger: the profile row comes with the account.
    _profiles.rows[id] = Profile(displayName: name, monthlyIncomeKurus: 0);
    if (confirmEmail) {
      signupCodesSent++;
      return const SignUpResult(null);
    }
    return SignUpResult(_signInAs(email));
  }

  @override
  Future<void> signOut() async {
    _maybeFail();
    _setCurrent(null);
  }

  @override
  Future<AppUser> verifySignupCode({
    required String email,
    required String code,
  }) async {
    _maybeFail();
    _checkCode(code);
    _accounts[email]!.confirmed = true;
    return _signInAs(email);
  }

  @override
  Future<void> resendSignupCode(String email) async {
    _maybeFail();
    signupCodesSent++;
  }

  @override
  Future<void> sendPasswordResetCode(String email) async {
    _maybeFail();
    // Like Supabase: no error for an unknown email, but nothing is sent.
    if (_accounts.containsKey(email)) resetCodesSent++;
  }

  @override
  Future<void> verifyRecoveryCode({
    required String email,
    required String code,
  }) async {
    _maybeFail();
    _checkCode(code);
    // Like Supabase: the recovery code signs in (and fires an auth event).
    _signInAs(email);
  }

  @override
  Future<AppUser> updatePassword(String password) async {
    _maybeFail();
    final user = _current!;
    final account = _accounts[user.email]!;
    if (account.password == password) {
      throw const AuthFailure(AuthFailureKind.samePassword);
    }
    account.password = password;
    return user;
  }
}

/// The code every fake "email" contains.
const fakeOtpCode = '123456';

class FakeAccount {
  FakeAccount(this.id, this.password, {this.confirmed = true});

  final String id;
  String password;
  bool confirmed;
}

class FakeProfileRepository implements ProfileRepository {
  final rows = <String, Profile>{};

  /// When true, every update throws (like having no internet).
  bool failWrites = false;

  @override
  Future<Profile> fetch(String userId) async =>
      rows[userId] ?? (throw StateError('no profile for $userId'));

  @override
  Future<void> updateDisplayName(String userId, String displayName) async {
    if (failWrites) throw StateError('offline');
    rows[userId] = rows[userId]!.copyWith(displayName: displayName);
  }

  @override
  Future<void> updateMonthlyIncome(String userId, int kurus) async {
    if (failWrites) throw StateError('offline');
    rows[userId] = rows[userId]!.copyWith(monthlyIncomeKurus: kurus);
  }

  @override
  Future<void> updateBankReading(String userId, bool enabled) async {
    if (failWrites) throw StateError('offline');
    rows[userId] = rows[userId]!.copyWith(bankReadingEnabled: enabled);
  }

  @override
  Future<void> updateBillReminders(String userId, bool enabled) async {
    if (failWrites) throw StateError('offline');
    rows[userId] = rows[userId]!.copyWith(billRemindersEnabled: enabled);
  }

  @override
  Future<void> updateReminderSettings(
    String userId,
    ReminderSettings settings,
  ) async {
    if (failWrites) throw StateError('offline');
    rows[userId] = rows[userId]!.copyWith(reminderSettings: settings);
  }

  @override
  Future<void> updateLanguage(String userId, AppLanguage language) async {
    if (failWrites) throw StateError('offline');
    rows[userId] = rows[userId]!.copyWith(language: language);
  }
}

/// Like reset_personal_data / reset_everything (0014), on the fakes.
class FakeDataResetRepository implements DataResetRepository {
  FakeDataResetRepository(this._backend);

  final FakeBackend _backend;

  /// Thrown once by the next call instead of resetting (then cleared).
  Object? failNext;

  int personalResets = 0;
  int everythingResets = 0;

  String _caller() =>
      _backend.auth.currentUser?.id ??
      (throw const PostgrestException(message: 'not_signed_in'));

  void _maybeFail() {
    final error = failNext;
    if (error == null) return;
    failNext = null;
    throw error;
  }

  @override
  Future<void> resetPersonalData() async {
    _maybeFail();
    personalResets++;
    _resetPersonal(_caller());
  }

  @override
  Future<void> resetEverything() async {
    _maybeFail();
    final userId = _caller();
    final mine = _backend.groups.groups.where((g) => g.hasCurrent(userId));
    final sorted = [...mine]..sort((a, b) => a.name.compareTo(b.name));
    for (final g in sorted) {
      if ((g.nets[userId] ?? 0) != 0) {
        // What the Supabase repository makes of 'settle_before_reset'.
        throw SettleBeforeReset(g.name);
      }
    }
    everythingResets++;
    _resetPersonal(userId);
    for (final g in sorted) {
      await _backend.groups.leaveGroup(g.id);
    }
  }

  void _resetPersonal(String userId) {
    _backend.reports.deleteOf(userId);
    _backend.bank.rows.removeWhere((r) => r.userId == userId);
    final receipts = _backend.receipts;
    for (final entry in receipts.saved.entries.toList()) {
      final (:receipt, :imagePath, :groupId, :countedAt) = entry.value;
      if (!imagePath.startsWith('$userId/')) continue;
      final shared = splitReceipt(
        receipt.items,
        discountKurus: receipt.discountKurus,
      ).shared;
      if (groupId != null && shared != null) {
        // Linked to a group expense: keep the Ortak side (and the photo).
        final items = [
          for (final i in receipt.items)
            if (i.shared) i,
        ];
        final itemsTotal = items.fold(0, (sum, i) => sum + i.totalKurus);
        receipts.saved[entry.key] = (
          receipt: ScannedReceipt(
            status: receipt.status,
            merchant: receipt.merchant,
            badge: receipt.badge,
            purchasedAt: receipt.purchasedAt,
            totalKurus: shared.amountKurus,
            discountKurus: itemsTotal - shared.amountKurus,
            items: items,
            model: receipt.model,
          ),
          imagePath: imagePath,
          groupId: groupId,
          countedAt: countedAt,
        );
      } else {
        receipts.saved.remove(entry.key);
        receipts.savedIds.remove(entry.key);
        receipts.photos.remove(imagePath);
        receipts.deleted.add(imagePath);
      }
    }
    _backend.expenses.of(userId).clear();
    // Personal bills go, and the photos of the scanned ones (0015).
    final bills = _backend.bills.billsOf(userId);
    for (final b in bills) {
      final photo = b.imagePath;
      if (b.groupId == null && photo != null) {
        receipts.photos.remove(photo);
        receipts.deleted.add(photo);
      }
    }
    bills.removeWhere((b) => b.groupId == null);
    _backend.bills.recurringOf(userId).removeWhere((r) => r.groupId == null);
    _backend.budget.of(userId).clear();
    final profile = _backend.profiles.rows[userId];
    if (profile != null) {
      _backend.profiles.rows[userId] = profile.copyWith(monthlyIncomeKurus: 0);
    }
  }
}

/// The phone's copy of the chosen language (task 51), in memory.
class FakeLanguageStore implements LanguageStore {
  AppLanguage? saved;

  @override
  Future<AppLanguage?> read() async => saved;

  @override
  Future<void> save(AppLanguage language) async => saved = language;
}
