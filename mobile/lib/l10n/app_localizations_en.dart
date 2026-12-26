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

  @override
  String get categoryMarket => 'Groceries';

  @override
  String get categoryYemeIcme => 'Food & drink';

  @override
  String get categoryUlasim => 'Transport';

  @override
  String get categoryTemizlik => 'Cleaning';

  @override
  String get categoryEglence => 'Entertainment';

  @override
  String get categoryFatura => 'Bills';

  @override
  String get categoryKira => 'Rent';

  @override
  String get categoryKisiselBakim => 'Personal care';

  @override
  String get categorySebzeMeyve => 'Fruit & veg';

  @override
  String get categoryDiger => 'Other';

  @override
  String get billTypeElektrik => 'Electricity';

  @override
  String get billTypeSu => 'Water';

  @override
  String get billTypeDogalgaz => 'Natural gas';

  @override
  String get billTypeInternet => 'Internet';

  @override
  String get billTypeTelefon => 'Phone';

  @override
  String get billTypeDiger => 'Other';

  @override
  String get sourceReceipt => 'Read from receipt';

  @override
  String get sourceBank => 'Bank SMS';

  @override
  String get sourceManual => 'Added manually';

  @override
  String get sourceReceiptShort => 'Receipt';

  @override
  String get sourceBankShort => 'Bank';

  @override
  String get sourceManualShort => 'Manual';

  @override
  String pastMonthTitle(String noun, String day) {
    return 'This $noun is dated $day.';
  }

  @override
  String get pastMonthOtherYear => 'Save on that date';

  @override
  String pastMonthSaveTo(String month, String suffix) {
    return 'Save to $month';
  }

  @override
  String get pastMonthChangeDate => 'Change the date';

  @override
  String get pastMonthThisMonth => 'Save to this month';

  @override
  String get pastMonthNounReceipt => 'receipt';

  @override
  String get pastMonthNounExpense => 'expense';

  @override
  String get expenseBillInfo => 'Undo it with \"Undo\" in Bills.';

  @override
  String get expenseRecurringInfo =>
      'A recurring expense. To stop it: Bills › Recurring expenses.';

  @override
  String get historyFilterAll => 'All';

  @override
  String get historyFilterShared => 'Shared';

  @override
  String get dayToday => 'Today';

  @override
  String get dayYesterday => 'Yesterday';

  @override
  String get groupNotMember => 'You are no longer a member of this group.';

  @override
  String get expenseUpdated => 'Expense updated';

  @override
  String get expenseNotFound => 'This expense wasn\'t found.';

  @override
  String get commonClose => 'Close';

  @override
  String get expenseEditTitle => 'Edit expense';

  @override
  String get commonCategory => 'Category';

  @override
  String get commonDate => 'Date';

  @override
  String get expenseTitleLabel => 'Title';

  @override
  String get commonNote => 'Note';

  @override
  String get commonOptional => 'Optional';

  @override
  String get commonWhoseIsIt => 'Whose is it?';

  @override
  String get groupsLoadFailed => 'Couldn\'t load the groups.';

  @override
  String get splitEqual => 'Split equally';

  @override
  String get splitCustom => 'Per person';

  @override
  String get splitPickPeople => 'Choose who it\'s for.';

  @override
  String get splitOnlyYou => 'Only you are chosen: this is your own expense.';

  @override
  String splitHead(String group, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$group · $_temp0';
  }

  @override
  String splitEqualPreview(String head) {
    return '$head · split equally';
  }

  @override
  String splitHeadYourShare(String head, String amount) {
    return '$head · your share $amount';
  }

  @override
  String splitPerPerson(String head, String amount) {
    return '$head · $amount each';
  }

  @override
  String splitYouAndOthers(String head, String mine, String others) {
    return '$head · your share $mine, others $others';
  }

  @override
  String get deleteSharedTitle => 'Delete the shared expense?';

  @override
  String get deleteSharedMessage => 'The group balances will change.';

  @override
  String get deleteExpenseTitle => 'Delete the expense?';

  @override
  String get deleteOwnSideMessage =>
      'Only your part is deleted; the shared part stays in the group.';

  @override
  String get deleteReceiptTitle => 'Delete the receipt?';

  @override
  String get deleteReceiptMessage =>
      'The receipt, its items and its photo are deleted.';

  @override
  String deleteNamedMessage(String title) {
    return '\"$title\" will be deleted.';
  }

  @override
  String get deleteOnlyPayer => 'Only the payer can delete it.';

  @override
  String get deleteGone => 'This expense no longer exists.';

  @override
  String get deleteFailed => 'Couldn\'t delete. Try again.';

  @override
  String get commonDelete => 'Delete';

  @override
  String get deleted => 'Deleted';

  @override
  String get commonUndo => 'Undo';

  @override
  String historyMonthLabel(String month) {
    return '$month: ';
  }

  @override
  String get historySearchHint => 'Search shops or items';

  @override
  String get historySharedSuffix => ' · Shared';

  @override
  String get historyNoResults => 'No results';

  @override
  String get historyNoResultsHint => 'Try a different search or filter.';

  @override
  String get entryManual => 'Enter manually';

  @override
  String get entryBill => 'Bill';

  @override
  String expenseYourShare(String amount) {
    return 'Your share $amount';
  }

  @override
  String get expenseSourceLabel => 'Source';

  @override
  String get commonGroup => 'Group';

  @override
  String budgetLeft(String amount) {
    return '$amount left';
  }

  @override
  String budgetLeftCareful(String amount) {
    return '$amount left · careful';
  }

  @override
  String budgetOver(String amount) {
    return '$amount over';
  }

  @override
  String get budgetLastDay => 'Today is the last day of the month.';

  @override
  String budgetDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0 left in the month.';
  }

  @override
  String budgetAlertMessage(int percent, String suffixed, String days) {
    return ' limit: you\'ve used $percent%. $days';
  }

  @override
  String budgetLimitOver(String name, String amount) {
    return '$name limit exceeded by $amount';
  }

  @override
  String budgetLimitUsed(String name, int percent, String suffixed) {
    return '$percent% of the $name limit used';
  }

  @override
  String get budgetCategoryTaken => 'A category is already in another limit.';

  @override
  String get budgetEmptyTitle => 'No limits yet';

  @override
  String get budgetEmptyMessage =>
      'Set a monthly limit for a category and we\'ll warn you when you get close.';

  @override
  String budgetOfLimit(String limit) {
    return ' / $limit';
  }

  @override
  String get budgetAddLimit => '+ Add a new limit';

  @override
  String budgetLimitTitle(String name) {
    return '$name limit';
  }

  @override
  String get budgetNewLimit => 'New limit';

  @override
  String get categoryNewShort => '+ New';

  @override
  String get budgetNameOptional => 'Name (optional)';

  @override
  String get budgetNameHint => 'e.g. Kitchen';

  @override
  String get budgetDeleteLimit => 'Delete limit';

  @override
  String budgetCategoryInOther(String category, String limit) {
    return '$category is already in the \"$limit\" limit';
  }

  @override
  String get budgetEnable => 'Open';

  @override
  String get categoryNameTaken => 'A category with this name already exists.';

  @override
  String get categoryMine => 'My categories';

  @override
  String get categoryNew => '+ New category';

  @override
  String get categoryBuiltIn => 'Built-in categories';

  @override
  String get categoryCannotChange => 'Can\'t be changed';

  @override
  String get categoryNoneYet => 'You have no categories of your own yet.';

  @override
  String categoryDeleteQuestion(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get categoryNoExpenses => 'There are no expenses in this category.';

  @override
  String categoryMoveToOther(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count expenses',
      one: 'The 1 expense',
    );
    return '$_temp0 in this category will move to \"Other\".';
  }

  @override
  String get categoryDeleted => 'Category deleted';

  @override
  String get categoryNameRequired => 'Enter a name.';

  @override
  String categoryNameTooLong(int max) {
    return 'At most $max characters.';
  }

  @override
  String get categoryNewTitle => 'New category';

  @override
  String get categoryEditTitle => 'Edit category';

  @override
  String get categoryNameHint => 'e.g. Stationery';

  @override
  String get categoryIcon => 'Icon';

  @override
  String get categoryColor => 'Color';

  @override
  String get groupPendingApprovals =>
      'There are items waiting for approval. Finish them first.';

  @override
  String get groupSettleBeforeLeaving =>
      'Settle up first: your balance must be ₺0 to leave.';

  @override
  String get groupErrorInvalidCode =>
      'No open group has this code. Check the code.';

  @override
  String get groupErrorNameRequired => 'Enter the group\'s name.';

  @override
  String get groupErrorSignedOut => 'Your session has ended. Sign in again.';

  @override
  String get groupErrorNotMember =>
      'This person is no longer a member of the group.';

  @override
  String get groupErrorOnlyOwnerRemoves =>
      'Only the group\'s owner can remove members.';

  @override
  String get groupErrorOnlyPayerUndoes =>
      'Only the person who paid this bill can undo it.';

  @override
  String get groupErrorNotCreditor =>
      'Only the person who is owed can mark this line.';

  @override
  String get groupErrorLinePaid => 'A paid line can\'t be changed.';

  @override
  String get groupErrorNotEntryCreator =>
      'Only the person who added this line can change it.';

  @override
  String get groupErrorLineNotApproved =>
      'A line that isn\'t approved can\'t be marked paid.';

  @override
  String get groupErrorNothingToApprove =>
      'This item no longer waits for approval.';

  @override
  String get groupErrorNothingToResubmit =>
      'This item is already waiting for approval.';

  @override
  String get groupErrorEntryNotFound => 'This item no longer exists.';

  @override
  String get groupErrorReasonTooLong =>
      'The reason can be at most 200 characters.';

  @override
  String get groupErrorOnlyOwnerRecurring =>
      'Only the group\'s owner can change a shared recurring expense, and the payer must be in the group.';

  @override
  String get ledgerPayment => 'Payment';

  @override
  String get ledgerManualLine => 'Manually added line';

  @override
  String ledgerSharedPart(String label) {
    return '$label · shared';
  }

  @override
  String ledgerWithDetail(String label, String detail) {
    return '$label ($detail)';
  }

  @override
  String get groupsSubtitle =>
      'Split costs with your housemates and dorm mates.';

  @override
  String get groupsEmptyTitle => 'You have no group yet';

  @override
  String get groupsEmptyMessage =>
      'Create a group with your roommates or join one with an invite code.';

  @override
  String get groupsYours => 'Your groups';

  @override
  String get groupCreate => 'Create a group';

  @override
  String get groupJoinWithCode => 'Join with a code';

  @override
  String groupJoined(String name) {
    return 'You joined $name';
  }

  @override
  String groupAlreadyIn(String name) {
    return 'You are already in $name';
  }

  @override
  String get groupOwesYou => 'Owes you';

  @override
  String get groupYouOwe => 'You owe';

  @override
  String get groupNotFound => 'Group not found';

  @override
  String get groupNotMemberYou => 'You are not a member of this group.';

  @override
  String get groupInvite => 'Invite members';

  @override
  String get groupInviteInfo =>
      'Your roommates can join the group with this code using \"Join with a code\".';

  @override
  String get groupAddSharedExpense => 'Add a shared expense';

  @override
  String get groupSettlement => 'Settling up';

  @override
  String get groupWhoPaidWhat => 'Who paid how much?';

  @override
  String get groupMembers => 'Members';

  @override
  String get groupLeave => 'Leave the group';

  @override
  String get groupLeaveLastMember =>
      'You are the last member: the group closes and nobody can join.';

  @override
  String groupLeaveOwnerPasses(String name) {
    return 'Ownership passes to $name.';
  }

  @override
  String get groupLeaveNeedCode => 'You\'ll need an invite code to join again.';

  @override
  String groupLeaveQuestion(String name) {
    return 'Leave $name?';
  }

  @override
  String get groupLeaveAction => 'Leave';

  @override
  String groupLeft(String name) {
    return 'You left $name';
  }

  @override
  String get groupTotalOwedToYou => 'In total, they owe you';

  @override
  String get groupTotalYouOwe => 'In total, you owe';

  @override
  String get groupAllSquare => 'All square';

  @override
  String groupMonthShared(String month, String total, String share) {
    return '$month shared spending: $total · your share $share';
  }

  @override
  String get groupNoOtherMembers => 'No other members yet.';

  @override
  String memberYou(String name) {
    return '$name (you)';
  }

  @override
  String groupMemberMonthShare(String amount) {
    return 'Share this month $amount';
  }

  @override
  String get groupOwner => 'Owner';

  @override
  String groupRemoveMember(String name) {
    return 'Remove $name';
  }

  @override
  String groupRemoveQuestion(String name) {
    return 'Remove $name from the group?';
  }

  @override
  String get groupRemoveInfo =>
      'Their balance stays in the group and still shows in settling up.';

  @override
  String get groupRemoveAction => 'Remove';

  @override
  String groupRemoved(String name) {
    return '$name was removed from the group';
  }

  @override
  String memberLeft(String name) {
    return '$name (left)';
  }

  @override
  String get memberFormer => 'Former member';

  @override
  String get ledgerTitle => 'Ledger';

  @override
  String ledgerWith(String name) {
    return 'Account with $name';
  }

  @override
  String get ledgerAddLine => 'Add a line';

  @override
  String get ledgerEmptyTitle => 'No lines yet';

  @override
  String get ledgerEmptyMessage =>
      'Shared expenses and the lines you add show up here.';

  @override
  String get commonYou => 'You';

  @override
  String get ledgerPayer => 'Payer';

  @override
  String get ledgerStatus => 'Status';

  @override
  String get ledgerPaid => 'Paid';

  @override
  String get ledgerYouPaid => 'You paid';

  @override
  String ledgerOtherPaid(String name) {
    return '$name paid';
  }

  @override
  String get approvalPending => 'Awaiting approval';

  @override
  String get approvalRejected => 'Rejected';

  @override
  String approvalRejectedReason(String reason) {
    return 'Rejected · $reason';
  }

  @override
  String get ledgerMarkAfterApproval => 'Can be marked after approval';

  @override
  String get ledgerMarkUnpaid => 'Mark as unpaid';

  @override
  String get ledgerMarkPaid => 'Mark as paid';

  @override
  String get approvalsWaiting => 'Awaiting approval';

  @override
  String get approvalsRejected => 'Rejected';

  @override
  String get approvalsSomeMember => 'A member';

  @override
  String approvalNameAmount(String name, String amount) {
    return '$name: $amount';
  }

  @override
  String approvalYouPaid(String amount) {
    return 'You paid · $amount';
  }

  @override
  String approvalYouOwe(String amount) {
    return 'You owe $amount';
  }

  @override
  String approvalOwesYou(String amount) {
    return 'Owes you $amount';
  }

  @override
  String approvalRejectedBy(String name, String label) {
    return '$name rejected · $label';
  }

  @override
  String approvalAddedBy(String name, String label) {
    return '$name added · $label';
  }

  @override
  String approvalReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get approvalReject => 'Reject';

  @override
  String get approvalApprove => 'Approve';

  @override
  String get approvalEditInLedger => 'Edit in the ledger';

  @override
  String get billUndoPayment => 'Undo the payment';

  @override
  String get approvalResend => 'Send again';

  @override
  String get approvalRejectInfo => 'The person who added it sees the reason.';

  @override
  String get approvalReasonLabel => 'Reason (optional)';

  @override
  String get approvalReasonHint => 'e.g. wrong amount';

  @override
  String get groupCreateInfo =>
      'Create a group for your home or dorm room and invite your friends.';

  @override
  String get groupNameLabel => 'Group name';

  @override
  String get groupNameHint => 'e.g. Maple Street House';

  @override
  String get groupCreating => 'Creating…';

  @override
  String get groupCreateAction => 'Create';

  @override
  String groupReady(String name) {
    return '$name is ready';
  }

  @override
  String get commonOk => 'OK';

  @override
  String groupCardLine(int count, String month, String total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0 · $month: $total';
  }

  @override
  String get groupSquare => 'Square';

  @override
  String get groupWhich => 'Which group?';

  @override
  String get inviteCopied => 'Code copied';

  @override
  String get inviteCode => 'Invite code';

  @override
  String get inviteCopy => 'Copy';

  @override
  String get inviteShare => 'Share';

  @override
  String get groupJoinInfo =>
      'Enter the 6-character invite code you got from your roommate.';

  @override
  String get groupJoining => 'Joining…';

  @override
  String get groupJoinAction => 'Join';

  @override
  String get ledgerTheyOweMe => 'They owe me';

  @override
  String get ledgerIOweThem => 'I owe them';

  @override
  String get ledgerDeleteQuestion => 'Delete the line?';

  @override
  String get ledgerDeleteInfo =>
      'The line is deleted from both people\'s ledgers.';

  @override
  String get ledgerEditLine => 'Edit the line';

  @override
  String get ledgerNoteHint => 'What for?';

  @override
  String get commonChange => 'Change';

  @override
  String get ledgerDeleteLine => 'Delete the line';

  @override
  String ledgerYouAreOwed(String amount) {
    return 'You are owed $amount';
  }

  @override
  String get ledgerClosed => 'Settled';

  @override
  String get memberPickerTitle => 'Who is it for?';

  @override
  String get memberPickerInfo => 'Split equally between the people chosen.';

  @override
  String get payerWho => 'Who pays?';

  @override
  String get payerYou => 'You pay';

  @override
  String payerName(String name) {
    return '$name pays';
  }

  @override
  String get payerLeft => 'The payer left the group';

  @override
  String inviteShareText(String name, String code) {
    return 'Join $name on Payım. Invite code: $code';
  }

  @override
  String get dueOverdue => 'Overdue';

  @override
  String get dueToday => 'Due today';

  @override
  String dueDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
    );
    return '$_temp0';
  }

  @override
  String recurringReminder(String title, String amount) {
    return '$title tomorrow — $amount';
  }

  @override
  String recurringReminderGroup(String text, String group) {
    return '$text ($group)';
  }

  @override
  String paidBillTitle(String type) {
    return '$type bill';
  }

  @override
  String dayOfMonthLabel(String day) {
    return 'Every month on the $day';
  }

  @override
  String get dayOfMonthQuestion => 'Which day of the month?';

  @override
  String get profileRecurringExpenses => 'Recurring expenses';

  @override
  String get billsNoRecurring => 'No recurring expenses';

  @override
  String get billsNone => 'No bills yet';

  @override
  String get billsAdd => 'Add a bill';

  @override
  String billsRecurringOwnerLine(String day, String owner) {
    return '$day · $owner';
  }

  @override
  String billsDue(String date) {
    return 'Due $date';
  }

  @override
  String billsTitleCompany(String type, String company) {
    return '$type · $company';
  }

  @override
  String billsGroupLine(String due, String group) {
    return '$due · Shared · $group';
  }

  @override
  String get billsForMe => 'Mine';

  @override
  String get billsFixedThisMonth => 'Fixed costs this month';

  @override
  String get billsPending => 'Pending';

  @override
  String get billOnlyOwnerRecurring =>
      'Only the group\'s owner can add a shared recurring expense.';

  @override
  String get billAddNew => 'Add new';

  @override
  String get billRecurringExpense => 'Recurring expense';

  @override
  String get billTitleHint => 'e.g. Rent';

  @override
  String get billDueDate => 'Due date';

  @override
  String billSplitWhenPaid(String group, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$group · $_temp0 · split equally when paid';
  }

  @override
  String billSplitPayer(String group, int count, String payer) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$group · $_temp0 · $payer, split equally';
  }

  @override
  String get billType => 'Type';

  @override
  String billPaidSnack(String type) {
    return '$type paid';
  }

  @override
  String billSplitYourShare(String group, int count, String share) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$group · split between $_temp0 · your share $share';
  }

  @override
  String billsDueOn(String date) {
    return 'Due $date';
  }

  @override
  String get recurringOnlyOwner => 'Only the group\'s owner can change it.';

  @override
  String recurringStopQuestion(String title) {
    return 'Stop $title?';
  }

  @override
  String get recurringStopInfo =>
      'It won\'t be recorded every month anymore. This month\'s expense stays.';

  @override
  String get recurringStop => 'Stop';

  @override
  String recurringDayGroup(String day, String group) {
    return '$day · $group';
  }

  @override
  String recurringPayerLeft(String label) {
    return '$label · the owner must pick a new payer';
  }

  @override
  String recurringSplit(String payer, int count, String share) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$payer · split between $_temp0 · your share $share';
  }

  @override
  String get billUndoQuestion => 'Undo the payment?';

  @override
  String get billUndoInfo =>
      'The shared expense is deleted and the bill shows as unpaid again.';

  @override
  String get billUndone => 'Payment undone';

  @override
  String get billNeedAmount => 'Enter the amount due.';

  @override
  String get billNeedDueDate => 'Pick the due date.';

  @override
  String get receiptNeedMerchant => 'Enter the shop name.';

  @override
  String get receiptNeedItem => 'Add at least one item.';

  @override
  String get receiptFixUnpriced =>
      'Fix or delete the item whose price couldn\'t be read.';

  @override
  String get receiptZeroTotal => 'The total can\'t be ₺0.';

  @override
  String receiptItemsTotalDiscounted(String amount) {
    return 'Items total (with discount) $amount';
  }

  @override
  String receiptItemsTotal(String amount) {
    return 'Items total $amount';
  }

  @override
  String receiptMismatch(String read, String printed, String difference) {
    return '$read, total on the receipt $printed. $difference off. Fix the missing or misread item.';
  }

  @override
  String get scanErrorDailyLimit =>
      'You\'ve used today\'s scans. Try again tomorrow or enter the expense manually.';

  @override
  String get scanErrorTooLarge => 'The photo is too large (5 MB at most).';

  @override
  String get scanErrorUnsupported =>
      'This photo format isn\'t supported. Choose a JPG or PNG.';

  @override
  String get scanErrorFailed => 'Couldn\'t read the receipt, try again.';

  @override
  String get scanErrorSignedOut => 'Your session ended. Sign in again.';

  @override
  String get cameraNoPermission =>
      'No camera permission. Turn it on in Settings › Apps › Payım › Permissions.';

  @override
  String get cameraNotFound =>
      'No camera found. You can choose a photo from the gallery.';

  @override
  String get cameraFailed =>
      'Couldn\'t open the camera. You can choose a photo from the gallery.';

  @override
  String get scanNotReceipt => 'This doesn\'t look like a receipt or a bill.';

  @override
  String get scanUnreadable =>
      'Couldn\'t read it. Hold the receipt or bill flat, add light and take it again.';

  @override
  String get billPickGroup => 'Pick a group for the shared bill.';

  @override
  String get scanUnsavedTitle => 'Changes not saved';

  @override
  String get scanUnsavedMessage => 'If you leave, your corrections are lost.';

  @override
  String get scanLeave => 'Leave';

  @override
  String get billDuplicateTitle => 'This bill is already saved';

  @override
  String billDuplicateMessage(String summary) {
    return '$summary is already in Bills. Save it anyway?';
  }

  @override
  String get billSaveAnyway => 'Save anyway';

  @override
  String billSavedSnack(String type, String amount) {
    return 'Bill saved · $type · $amount';
  }

  @override
  String get scanSwitchToReceipt => 'A receipt? Check it as a receipt';

  @override
  String get billCompany => 'Company';

  @override
  String get billCompanyHint => 'e.g. CK Enerji';

  @override
  String get billCheckTitle => 'Check the bill';

  @override
  String get billPhoto => 'Photo of the bill';

  @override
  String get commonPickDate => 'Pick a date';

  @override
  String get billPeriod => 'Period';

  @override
  String get commonPrevMonth => 'Previous month';

  @override
  String get commonNotChosen => 'Not chosen';

  @override
  String get commonNextMonth => 'Next month';

  @override
  String get billDueMissing =>
      'The due date couldn\'t be read. Pick it before saving.';

  @override
  String get billAmountMissing => 'The amount due couldn\'t be read. Enter it.';

  @override
  String get billAiRead => 'AI read the bill. Check and correct it.';

  @override
  String get receiptMe => 'Me';

  @override
  String get receiptGroupNeeded => 'Shared items need a group.';

  @override
  String get receiptPickGroup => 'Pick a group for the shared items.';

  @override
  String get receiptGroupFirst => 'Pick the group first, then the people.';

  @override
  String get groupsLoading => 'Loading the groups…';

  @override
  String get receiptNotMember => 'You are no longer a member of this group.';

  @override
  String get receiptPayerNotMember =>
      'The payer is no longer a member of this group.';

  @override
  String get scanSwitchToBill => 'A bill? Check it as a bill';

  @override
  String get receiptItemHeader => 'Item';

  @override
  String get receiptSaveAndSplit => 'Save and split';

  @override
  String get receiptCheckTitle => 'Check the receipt';

  @override
  String receiptPayerPaid(String name) {
    return '$name (paid)';
  }

  @override
  String receiptPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String receiptGroupTotalShare(String group, int count, String share) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$group · $_temp0 · your total share $share';
  }

  @override
  String get receiptSharedLabel => 'Name of the shared part (optional)';

  @override
  String get receiptSharedLabelHint => 'e.g. dinner';

  @override
  String get receiptAddItem => 'Add an item';

  @override
  String receiptItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get receiptEditInfo => 'Edit the shop and date';

  @override
  String receiptDateMissingLine(String today, String count) {
    return 'Date not read · today ($today) will be used · $count';
  }

  @override
  String get receiptYearFixed =>
      'Year corrected (last year was read on the receipt)';

  @override
  String get receiptTotalMissing =>
      'The receipt total couldn\'t be read. Check the items.';

  @override
  String get receiptAiRead =>
      'AI read the items and sorted them into categories. Check and correct them.';

  @override
  String get receiptPriceMissing => 'Price not read';

  @override
  String get receiptQuantityMismatch => 'Quantity and price don\'t match';

  @override
  String get receiptMyShare => 'My share';

  @override
  String get receiptMember => 'Member';

  @override
  String get receiptItems => 'Items';

  @override
  String get receiptDiscount => 'Receipt discount';

  @override
  String get receiptPhoto => 'Photo of the receipt';

  @override
  String get receiptBudgetImpact => 'Effect on your budget';

  @override
  String get scanTakeFailed => 'Couldn\'t take the photo. Try again.';

  @override
  String get scanPickFailed => 'Couldn\'t choose the photo. Try again.';

  @override
  String get scanTitle => 'Scan a receipt';

  @override
  String get scanFlashOff => 'Turn off the flash';

  @override
  String get scanFlashOn => 'Turn on the flash';

  @override
  String get scanReading => 'Reading the receipt…';

  @override
  String get scanHint =>
      'Fit the receipt in the frame. Every line should show.';

  @override
  String get scanGallery => 'Choose from gallery';

  @override
  String get scanShutter => 'Take a photo';

  @override
  String get receiptPeoplePick => 'People…';

  @override
  String get receiptPayerPrefix => 'Paid by: ';

  @override
  String get receiptPickPayer => 'Choose the payer';

  @override
  String get receiptWhoPaid => 'Who paid?';

  @override
  String get receiptInfoTitle => 'Receipt details';

  @override
  String get receiptShop => 'Shop';

  @override
  String get receiptShopHint => 'e.g. ŞOK Market';

  @override
  String get receiptNoDateHint => 'No date on the receipt: saved as today';

  @override
  String get receiptEditItem => 'Edit the item';

  @override
  String get receiptItemName => 'Item name';

  @override
  String get receiptItemNameHint => 'e.g. Milk 1L';

  @override
  String receiptOnPaper(String name) {
    return 'On the receipt: $name';
  }

  @override
  String get receiptDeleteItem => 'Delete the item';

  @override
  String get receiptPinchHint => 'Pinch with two fingers to zoom';

  @override
  String get bankMerged => 'Merged · it won\'t be counted twice';

  @override
  String bankSaved(String category, String amount) {
    return 'Expense saved · $category · $amount';
  }

  @override
  String get bankIgnored => 'Ignored';

  @override
  String get bankPasteSms => 'Paste an SMS';

  @override
  String get bankEmptyTitle => 'No new bank expenses';

  @override
  String get bankEmptyMessage =>
      'Purchases from your bank SMS show here; you approve them before they\'re saved.';

  @override
  String get bankTitle => 'Bank expenses';

  @override
  String get bankSmsUnsupported =>
      'SMS can\'t be read on this phone. You can add a bank message with \"Paste an SMS\".';

  @override
  String get bankReadingOff =>
      'Reading bank SMS is off. You can turn it on in Profile or paste an SMS.';

  @override
  String get bankNoSmsPermission =>
      'No SMS permission. You can turn it on again in Profile or paste an SMS.';

  @override
  String bankPendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bank expenses wait for approval',
      one: '1 bank expense waits for approval',
    );
    return '$_temp0';
  }

  @override
  String bankSuggested(String category) {
    return 'Suggested: $category';
  }

  @override
  String get bankIgnore => 'Ignore';

  @override
  String get bankOnlineCode => 'Online payment (approval code)';

  @override
  String get bankOnlineCodeInfo =>
      'The payment may not have gone through; save it once it\'s final.';

  @override
  String bankExistingItems(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$title · $_temp0';
  }

  @override
  String get bankDuplicateTitle => 'This expense may already be saved';

  @override
  String get bankDuplicateInfo =>
      'The amount in the bank message matches an expense you saved the same day. Is it the same one? You can merge them into one record.';

  @override
  String get bankLabel => 'Bank';

  @override
  String get bankMatches => 'Amount and day match';

  @override
  String get bankMerge => 'Same expense, merge';

  @override
  String get bankSeparate => 'Different expense, add separately';

  @override
  String get bankPasteInfo =>
      'Paste the bank message here. It is read only on your phone and isn\'t stored; passwords and numbers aren\'t taken.';

  @override
  String get bankPasteHint => 'Bank SMS text';

  @override
  String get bankReading => 'Reading…';

  @override
  String get bankRead => 'Read';

  @override
  String get bankPickGroup => 'Pick a group for the shared expense.';

  @override
  String bankSplitEqual(String group, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$group · $_temp0 · split equally';
  }

  @override
  String get bankPasteAdded => 'Expense found and added to the list';

  @override
  String get bankPasteKnown => 'This message was already handled.';

  @override
  String get bankPasteTransfer =>
      'Transfer and incoming-money messages aren\'t added for now.';

  @override
  String get bankPasteNoPurchase => 'No expense was found in this message.';

  @override
  String get reportErrorDailyLimit =>
      'You can create at most 3 reports a day. Try again tomorrow.';

  @override
  String get reportErrorNoData =>
      'There are no expenses this month, so no report can be created.';

  @override
  String get reportErrorFailed =>
      'Couldn\'t create the report. Try again in a moment.';

  @override
  String reportChangeUp(String percent) {
    return '↑ $percent%';
  }

  @override
  String reportChangeDown(String percent) {
    return '↓ $percent%';
  }

  @override
  String get reportNew => 'New';

  @override
  String get reportSame => 'Same';

  @override
  String get reportEmptyTitle => 'No expenses this month';

  @override
  String get reportEmptyMessage =>
      'Your report builds up here as you add expenses.';

  @override
  String get reportAiTitle => 'AI insights';

  @override
  String get reportPreparing => 'Preparing the report…';

  @override
  String get reportCreate => 'Create an AI report';

  @override
  String reportCreatedAt(String at) {
    return 'Created: $at';
  }

  @override
  String get reportRefresh => 'Refresh';

  @override
  String get reportLoadFailed => 'Couldn\'t load the AI report.';

  @override
  String reportPercentThisMonth(String percent) {
    return '$percent% · this month';
  }

  @override
  String get reportLastSixMonths => 'Last 6 months';

  @override
  String get reportTotalSpent => 'Total spending';

  @override
  String reportVsLastDown(String percent) {
    return '−$percent% vs last month';
  }

  @override
  String reportVsLastUp(String percent) {
    return '+$percent% vs last month';
  }

  @override
  String get reportSameAsLast => 'Same as last month';

  @override
  String notifBillLate(String title) {
    return '$title is overdue';
  }

  @override
  String notifBillToday(String title) {
    return '$title is due today';
  }

  @override
  String notifBillInDays(String title, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$title is due in $days days',
      one: '$title is due in 1 day',
    );
    return '$_temp0';
  }

  @override
  String notifRecurringTomorrow(String title) {
    return '$title tomorrow';
  }

  @override
  String notifBankPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bank expenses waiting',
      one: '1 bank expense waiting',
    );
    return '$_temp0';
  }

  @override
  String notifLimitExceeded(String name) {
    return '$name limit exceeded';
  }

  @override
  String notifLimitFull(String name) {
    return '$name limit reached';
  }

  @override
  String notifAwaitsApproval(String name, String label) {
    return '$name awaits your approval: $label';
  }

  @override
  String notifApproved(String name, String label) {
    return '$name approved: $label';
  }

  @override
  String notifRejected(String name, String label) {
    return '$name rejected: $label';
  }

  @override
  String notifMarkedPaid(String name, String label) {
    return '$name marked as paid: $label';
  }

  @override
  String notifJoined(String name, String group) {
    return '$name joined $group';
  }

  @override
  String notifLeft(String name, String group) {
    return '$name left $group';
  }

  @override
  String get notifLastWeek => 'Last 7 days';

  @override
  String get notifOlder => 'Older';

  @override
  String get notifJustNow => 'Just now';

  @override
  String notifMinutesAgo(int minutes) {
    return '$minutes min ago';
  }

  @override
  String notifHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String notifDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get reminderErrorDays =>
      'The number of days must be between 1 and 14.';

  @override
  String get reminderErrorEvery =>
      'How often can\'t be more than how many days before.';

  @override
  String get reminderErrorTimes => 'Choose at least 1 and at most 3 times.';

  @override
  String get reminderErrorBadTime => 'Invalid time.';

  @override
  String get reminderErrorSameTime => 'The same time can\'t be chosen twice.';

  @override
  String reminderSummary(int before, int every, String times) {
    String _temp0 = intl.Intl.pluralLogic(
      before,
      locale: localeName,
      other: '$before days before',
      one: '1 day before',
    );
    String _temp1 = intl.Intl.pluralLogic(
      every,
      locale: localeName,
      other: 'every $every days',
      one: 'every day',
    );
    return '$_temp0 · $_temp1 · $times';
  }

  @override
  String reminderPreview(String due, String days, String times) {
    return 'If due $due: $days · $times';
  }

  @override
  String commonListAnd(String head, String last) {
    return '$head and $last';
  }

  @override
  String get notifPermissionExplanation =>
      'Payım notifies your phone before your bills\' due dates and a day before recurring expenses such as rent. If reading bank SMS is on, it also tells you about bank expenses that arrive while the app is closed.';

  @override
  String get notifRemindersDenied =>
      'Notification permission wasn\'t given. Reminders keep showing inside the app.';

  @override
  String get notifBankDenied =>
      'Notification permission wasn\'t given; you\'ll see new bank expenses when you open the app.';

  @override
  String get notifBackgroundTitle =>
      'Allow background work so notifications arrive on time';

  @override
  String get notifPermissionOffTitle => 'Notifications are off';

  @override
  String get notifPermissionOffMessage =>
      'Android no longer asks for this permission. You can turn it on for Payım in Settings › Notifications.';

  @override
  String get notifOpenSettings => 'Open settings';

  @override
  String get notifAllowTitle => 'Allow notifications';

  @override
  String get notifAllow => 'Allow';

  @override
  String get notifTurnOn => 'Turn on';

  @override
  String get notifNotNow => 'Not now';

  @override
  String get notifEmptyTitle => 'No new notifications';

  @override
  String get notifEmptyMessage =>
      'Approvals, bills, budget and bank expenses show here.';

  @override
  String get notifTitle => 'Notifications';

  @override
  String get reminderSettingsTitle => 'Reminder settings';

  @override
  String get reminderDaysBefore => 'How many days before';

  @override
  String get reminderEvery => 'How often (days)';

  @override
  String get reminderTimes => 'Times';

  @override
  String get reminderAddTime => 'Add a time';

  @override
  String get reminderRemoveTime => 'Remove the time';

  @override
  String get splashTagline => 'Everyone\'s share on every receipt.';

  @override
  String receiptSaved(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'Receipt saved · $_temp0 · $amount';
  }

  @override
  String receiptYourShare(String amount) {
    return 'your share $amount';
  }

  @override
  String get reminderBillTitle => 'Bill reminder';

  @override
  String get reminderRecurringTitle => 'Payment reminder';

  @override
  String reminderBillToday(String title, String amount) {
    return '$title is due today — $amount';
  }

  @override
  String reminderBillInDays(String title, int days, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$title is due in $days days — $amount',
      one: '$title is due in 1 day — $amount',
    );
    return '$_temp0';
  }

  @override
  String get channelReminders => 'Bill reminders';

  @override
  String get channelRemindersInfo => 'Due-date and rent reminders';

  @override
  String get channelBankInfo =>
      'Bank expenses that arrive while the app is closed';

  @override
  String get channelApprovals => 'Awaiting approval';

  @override
  String get channelApprovalsInfo => 'Items your roommates added for you';

  @override
  String approvalsNotifyTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items await your approval',
      one: '1 item awaits your approval',
    );
    return '$_temp0';
  }

  @override
  String get approvalsNotifyBody => 'Approve or reject it in the Shared tab.';

  @override
  String get bankNotifyTitle => 'New bank expense';

  @override
  String bankNotifyBody(String merchant, String amount) {
    return '$merchant $amount';
  }
}
