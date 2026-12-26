/// Route paths for every screen in docs/design/design-system.md.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const verifyEmail = '/verify-email';
  static const forgotPassword = '/forgot-password';

  /// E-postanı doğrula for [email] (task 48).
  static String verifyEmailPath(String email) =>
      '$verifyEmail?email=${Uri.encodeQueryComponent(email)}';

  /// Şifremi unuttum, with [email] typed in when Giriş had one.
  static String forgotPasswordPath(String email) => email.isEmpty
      ? forgotPassword
      : '$forgotPassword?email=${Uri.encodeQueryComponent(email)}';

  // Tabs shown with the bottom navigation bar.
  static const home = '/home';
  static const history = '/history';
  static const groups = '/groups';
  static const groupDetail = '/groups/:groupId';
  static const report = '/report';

  static const addExpense = '/add-expense';
  static const editExpense = '/expense/:expenseId/edit';
  static const scan = '/scan';
  static const scanResult = '/scan/result';
  static const receiptDetail = '/receipt/:receiptId';
  static const bills = '/bills';
  static const budget = '/budget';
  static const bankAlert = '/bank-alert';
  static const profile = '/profile';
  static const notifications = '/notifications';
  static const categories = '/profile/categories';

  /// Ortak Ev scrolled to the approval card [key] (`expense:<id>`), which
  /// is highlighted (Bildirimler, task 45).
  static String groupsApprovalPath(String key) =>
      '$groups?approval=${Uri.encodeQueryComponent(key)}';

  /// Faturalar with the pay sheet of [billId] open.
  static String billsPayPath(String billId) =>
      '$bills?pay=${Uri.encodeQueryComponent(billId)}';

  /// Faturalar scrolled to "Her ay otomatik".
  static const billsRecurringPath = '$bills?section=recurring';

  /// Bütçe scrolled to the limit [limitId], highlighted.
  static String budgetLimitPath(String limitId) =>
      '$budget?limit=${Uri.encodeQueryComponent(limitId)}';

  static String groupDetailPath(String groupId) => '/groups/$groupId';

  /// Hesap defteri with [userId] in [groupId] (task 42).
  static String ledgerPath(String groupId, String userId) =>
      '/groups/$groupId/ledger/$userId';

  /// The detail of a saved receipt (Geçmiş / Home → tap a receipt). With
  /// [expenseId], the tapped side can be deleted there (Sil).
  static String receiptDetailPath(String receiptId, {String? expenseId}) =>
      expenseId == null
      ? '/receipt/$receiptId'
      : '/receipt/$receiptId?expense=${Uri.encodeQueryComponent(expenseId)}';

  /// Gider Ekle in edit mode (Düzenle on a personal expense).
  static String editExpensePath(String expenseId) => '/expense/$expenseId/edit';

  /// Gider Ekle on "Ortak ev" with [groupId] chosen.
  static String addSharedExpensePath(String groupId) =>
      '$addExpense?group=${Uri.encodeQueryComponent(groupId)}';
}
