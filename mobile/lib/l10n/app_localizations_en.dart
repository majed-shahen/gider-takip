// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonSaving => 'Saving…';

  @override
  String get commonRetry => 'Try again';

  @override
  String get commonBack => 'Back';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonAllow => 'Allow';

  @override
  String get commonOpenSettings => 'Open settings';

  @override
  String get commonAmount => 'Amount';

  @override
  String get commonOnlyMe => 'Only me';

  @override
  String get commonSharedHouse => 'Shared home';

  @override
  String get commonEmail => 'Email';

  @override
  String get commonEmailHint => 'name@example.com';

  @override
  String get commonName => 'Name';

  @override
  String get commonPassword => 'Password';

  @override
  String get commonShowPassword => 'Show password';

  @override
  String get commonHidePassword => 'Hide password';

  @override
  String get commonComingSoon => 'Coming soon';

  @override
  String get errorNetwork =>
      'No internet connection. Check your connection and try again.';

  @override
  String get errorLoad => 'Couldn\'t load the data. Try again.';

  @override
  String get errorSave => 'Couldn\'t save. Try again.';

  @override
  String get navHome => 'Home';

  @override
  String get navHistory => 'History';

  @override
  String get navGroups => 'Shared';

  @override
  String get navReport => 'Report';

  @override
  String get navAddExpense => 'Add expense';

  @override
  String navPendingApprovals(int count) {
    return '$count awaiting approval';
  }

  @override
  String sharedTotalLabel(String amount) {
    return 'Shared · total $amount';
  }

  @override
  String get largeAmountTitle => 'Check the amount';

  @override
  String largeAmountMessage(String amount) {
    return 'You entered $amount. Is that right?';
  }

  @override
  String get largeAmountFix => 'Fix';

  @override
  String get ownerToggleNoGroup =>
      'To add a shared expense, first join a group in the Shared home tab.';

  @override
  String get homeScanReceipt => 'Scan receipt';

  @override
  String get homeBills => 'Bills';

  @override
  String get homeSharedHouse => 'Shared home';

  @override
  String get homeRecentExpenses => 'Recent expenses';

  @override
  String get homeSeeAll => 'See all';

  @override
  String get homeNoExpensesTitle => 'No expenses yet';

  @override
  String get homeNoExpensesMessage =>
      'Add your first expense with the + button.';

  @override
  String get homeLeftThisMonth => 'Left this month';

  @override
  String get homeIncome => 'Income';

  @override
  String get homeExpense => 'Spent';

  @override
  String homeGreeting(String name) {
    return 'Hi, $name';
  }

  @override
  String get homeProfile => 'Profile';

  @override
  String get onboardingLogo => 'Payım logo';

  @override
  String get onboardingStart => 'Get started';

  @override
  String get onboardingHaveAccount => 'I already have an account';

  @override
  String onboardingPage(int page, int count) {
    return 'Page $page of $count';
  }

  @override
  String get onboardingSlide1Title => 'Snap your receipt, we\'ll do the rest';

  @override
  String get onboardingSlide1Text =>
      'Track your spending automatically and split the shared budget with your roommates easily.';

  @override
  String get onboardingSlide2Title => 'Enter your income, see what\'s left';

  @override
  String get onboardingSlide2Text =>
      'Set your monthly income and limits, and get a warning before you go over.';

  @override
  String get onboardingSlide3Title => 'Split costs fairly with your roommates';

  @override
  String get onboardingSlide3Text =>
      'Add bills and shared shopping, and see at once who owes whom how much.';

  @override
  String get onboardingReceiptCard => 'ŞOK Market receipt';

  @override
  String get onboardingAiRead => 'Read by AI';

  @override
  String get onboardingBread => 'Bread';

  @override
  String get onboardingMilk => 'Milk 1L';

  @override
  String get onboardingDetergent => 'Detergent';

  @override
  String get onboardingTotal => 'Total';

  @override
  String onboardingBudgetCard(String month) {
    return 'Your $month budget';
  }

  @override
  String get onboardingLeft => 'Left';

  @override
  String get onboardingSalary => 'Salary';

  @override
  String get onboardingSpent => 'Spent';

  @override
  String get onboardingHouseCard => 'Home · 3 people';

  @override
  String get onboardingSplitFairly => 'Split fairly';

  @override
  String get onboardingYou => 'You';

  @override
  String get onboardingElectricity => 'Electricity bill';

  @override
  String get authLoginTitle => 'Welcome back';

  @override
  String get authLoginSubtitle => 'Sign in and keep tracking your spending.';

  @override
  String get authForgotPassword => 'Forgot password';

  @override
  String get authSignIn => 'Sign in';

  @override
  String get authNoAccount => 'No account yet?';

  @override
  String get authSignUp => 'Sign up';

  @override
  String get authOr => 'or';

  @override
  String get authGoogle => 'Continue with Google';

  @override
  String get authRegisterTitle => 'Create an account';

  @override
  String get authRegisterSubtitle =>
      'Start tracking your spending in a few steps.';

  @override
  String get authNameHint => 'Your name';

  @override
  String authPasswordHint(int min) {
    return 'At least $min characters';
  }

  @override
  String get authPasswordAgain => 'Password (again)';

  @override
  String get authHaveAccount => 'Already have an account?';

  @override
  String get authVerifyTitle => 'Verify your email';

  @override
  String authVerifySubtitle(String email) {
    return 'We sent a 6-digit code to $email. If it hasn\'t arrived, check your spam folder too.';
  }

  @override
  String get authVerify => 'Verify';

  @override
  String get authDifferentEmail => 'A different email?';

  @override
  String get authGoBack => 'Go back';

  @override
  String get authNewCodeSent => 'A new code was sent.';

  @override
  String get authCodeLabel => 'Verification code';

  @override
  String authCodeHint(int length) {
    return '$length-digit code';
  }

  @override
  String authResendIn(String time) {
    return 'Resend ($time)';
  }

  @override
  String get authResendCode => 'Resend the code';

  @override
  String get authResetTitle => 'Reset your password';

  @override
  String get authResetSubtitle =>
      'Enter your account\'s email and we\'ll send you a 6-digit code.';

  @override
  String get authSendCode => 'Send code';

  @override
  String get authEnterCodeTitle => 'Enter the code';

  @override
  String authEnterCodeSubtitle(String email) {
    return 'If $email has an account, we sent it a 6-digit code. If it hasn\'t arrived, check your spam folder too.';
  }

  @override
  String get authContinue => 'Continue';

  @override
  String get authNewPasswordTitle => 'New password';

  @override
  String get authNewPasswordSubtitle =>
      'Choose a new password for your account.';

  @override
  String get authUpdatePassword => 'Update password';

  @override
  String get authNewPasswordAgain => 'New password (again)';

  @override
  String get authRememberPassword => 'Remember your password?';

  @override
  String get authPasswordUpdated => 'Your password was updated.';

  @override
  String get authErrorInvalidCredentials => 'Wrong email or password.';

  @override
  String get authErrorEmailInUse =>
      'This email is already registered. Try signing in.';

  @override
  String get authErrorWeakPassword =>
      'The password is too weak. Choose a longer one that is hard to guess.';

  @override
  String get authErrorEmailNotConfirmed =>
      'You haven\'t verified your email yet.';

  @override
  String get authErrorInvalidCode =>
      'The code is wrong or has expired. Check it or ask for a new one.';

  @override
  String get authErrorSamePassword =>
      'Your new password can\'t be the same as the old one.';

  @override
  String get authErrorEmailNotAuthorized =>
      'The verification email couldn\'t be sent. Try again later.';

  @override
  String get authErrorTooManyRequests =>
      'Too many attempts. Wait a little and try again.';

  @override
  String get authErrorUnknown => 'Something went wrong. Try again.';

  @override
  String get validatorNameRequired => 'Name is required';

  @override
  String get validatorEmailRequired => 'Email is required';

  @override
  String get validatorEmailInvalid => 'Enter a valid email address';

  @override
  String get validatorPasswordRequired => 'Password is required';

  @override
  String validatorPasswordTooShort(int min) {
    return 'The password must be at least $min characters';
  }

  @override
  String get validatorCodeRequired => 'Code is required';

  @override
  String validatorCodeInvalid(int length) {
    return 'Enter the $length-digit code';
  }

  @override
  String get validatorPasswordAgain => 'Enter the password again';

  @override
  String get validatorPasswordsDontMatch => 'The passwords don\'t match';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileMoney => 'Money';

  @override
  String get profileAutoTracking => 'Automatic tracking';

  @override
  String get profileNotifications => 'Notifications';

  @override
  String get profileLanguage => 'Language';

  @override
  String get profileData => 'Data';

  @override
  String get profileIncome => 'Monthly income (salary)';

  @override
  String get profileBudgetLimits => 'Budget limits';

  @override
  String get profileNoLimits => 'None yet';

  @override
  String profileLimitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count limits',
      one: '1 limit',
    );
    return '$_temp0';
  }

  @override
  String get profileCategories => 'Categories';

  @override
  String get profileRecurringAndBills => 'Recurring expenses and bills';

  @override
  String get profileBankSmsAndroidOnly =>
      'Bank SMS can only be read on Android. \"Paste SMS\" in Bank expenses works on every phone.';

  @override
  String get profileSmsPermissionOffTitle => 'SMS permission is off';

  @override
  String get profileSmsPermissionOffMessage =>
      'Android no longer asks for this permission. You can turn it on in Settings › Permissions › SMS.';

  @override
  String get profileReadBankSms => 'Read bank SMS';

  @override
  String get profileBankPermissionExplanation =>
      'Payım reads bank SMS only on your phone. The message itself, codes, card and account numbers are never stored; only the amount, merchant, date and bank name are kept. Nothing is added as an expense until you approve it.';

  @override
  String get profileBankPermissionDenied =>
      'SMS permission wasn\'t given. You can still add them with \"Paste SMS\" in Bank expenses.';

  @override
  String get profileBankReadingInfo =>
      'Only bank SMS are read, and they are processed on your phone; messages are never sent to the server. Expenses are added when you approve them. Android only.';

  @override
  String get profileBankExpenses => 'Bank expenses';

  @override
  String profileBankPending(int count) {
    return '$count waiting';
  }

  @override
  String get profileBillReminders => 'Remind me of due dates';

  @override
  String get profileBillRemindersInfo =>
      'Get a notification before your bills.';

  @override
  String get profilePhoneNotificationsOff => 'Phone notifications are off.';

  @override
  String get profileReminderSettings => 'Reminder settings';

  @override
  String get profileSignOutQuestion => 'Sign out?';

  @override
  String get profileSignOutMessage => 'You can continue by signing in again.';

  @override
  String get profileSignOut => 'Sign out';

  @override
  String get profileLanguageSaveFailed =>
      'The language couldn\'t be saved to your profile; it is still used on this phone.';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';

  @override
  String get profileIncomeSheetTitle => 'Monthly income';

  @override
  String get profileIncomeSheetInfo =>
      '\"Left this month\" on Home is calculated from this amount.';

  @override
  String get profileEditNameTitle => 'Edit your name';

  @override
  String get resetConfirmWord => 'RESET';

  @override
  String get resetDone => 'Your data was reset';

  @override
  String get resetPersonalExplanation =>
      'Deleted: your personal expenses, bills, recurring expenses, budget limits, monthly income and receipts (with their photos).\n\nKept: your account, your name, your groups and shared expenses. Of receipts with shared items, only the shared part is kept.';

  @override
  String get resetAreYouSure => 'Are you sure?';

  @override
  String get resetAction => 'Reset';

  @override
  String get resetResetting => 'Resetting…';

  @override
  String get resetPersonal => 'Reset my expenses';

  @override
  String get resetEverything => 'Reset everything';

  @override
  String get resetEverythingExplanation =>
      'This can\'t be undone. Your personal expenses, bills, recurring expenses, budget limits, monthly income and receipts are deleted, and you leave all your groups.\n\nIf you own a group, ownership passes to the oldest member; if you are the last member, the group is closed. Past shared expenses stay with the other members, and your name shows as \"left\".\n\nYour account and name are kept.';

  @override
  String resetTypeToConfirm(String word) {
    return 'Type $word to confirm';
  }

  @override
  String resetSettleFirst(String group) {
    return 'First settle up in $group';
  }

  @override
  String resetPendingApprovalsFirst(String group) {
    return 'There are items waiting for approval in $group. Finish them first.';
  }
}
