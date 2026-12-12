/// Route paths for every screen in docs/design/design-system.md.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';

  // Tabs shown with the bottom navigation bar.
  static const home = '/home';
  static const history = '/history';
  static const groups = '/groups';
  static const groupDetail = '/groups/:groupId';
  static const report = '/report';

  static const addExpense = '/add-expense';
  static const scan = '/scan';
  static const scanResult = '/scan/result';
  static const receiptDetail = '/receipt/:receiptId';
  static const bills = '/bills';
  static const budget = '/budget';
  static const bankAlert = '/bank-alert';
  static const profile = '/profile';

  static String groupDetailPath(String groupId) => '/groups/$groupId';

  /// The detail of a saved receipt (Geçmiş / Home → tap a receipt).
  static String receiptDetailPath(String receiptId) => '/receipt/$receiptId';

  /// Gider Ekle on "Ortak ev" with [groupId] chosen.
  static String addSharedExpensePath(String groupId) =>
      '$addExpense?group=${Uri.encodeQueryComponent(groupId)}';
}
