import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @commonCancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get commonSave;

  /// No description provided for @commonSaving.
  ///
  /// In tr, this message translates to:
  /// **'Kaydediliyor…'**
  String get commonSaving;

  /// No description provided for @commonRetry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get commonRetry;

  /// No description provided for @commonBack.
  ///
  /// In tr, this message translates to:
  /// **'Geri'**
  String get commonBack;

  /// No description provided for @commonEdit.
  ///
  /// In tr, this message translates to:
  /// **'Düzenle'**
  String get commonEdit;

  /// No description provided for @commonAllow.
  ///
  /// In tr, this message translates to:
  /// **'İzin ver'**
  String get commonAllow;

  /// No description provided for @commonOpenSettings.
  ///
  /// In tr, this message translates to:
  /// **'Ayarları aç'**
  String get commonOpenSettings;

  /// No description provided for @commonAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar'**
  String get commonAmount;

  /// No description provided for @commonOnlyMe.
  ///
  /// In tr, this message translates to:
  /// **'Sadece bana'**
  String get commonOnlyMe;

  /// No description provided for @commonSharedHouse.
  ///
  /// In tr, this message translates to:
  /// **'Ortak Ev'**
  String get commonSharedHouse;

  /// No description provided for @commonEmail.
  ///
  /// In tr, this message translates to:
  /// **'E-posta'**
  String get commonEmail;

  /// No description provided for @commonEmailHint.
  ///
  /// In tr, this message translates to:
  /// **'ornek@mail.com'**
  String get commonEmailHint;

  /// No description provided for @commonName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get commonName;

  /// No description provided for @commonPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifre'**
  String get commonPassword;

  /// No description provided for @commonShowPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi göster'**
  String get commonShowPassword;

  /// No description provided for @commonHidePassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi gizle'**
  String get commonHidePassword;

  /// No description provided for @commonComingSoon.
  ///
  /// In tr, this message translates to:
  /// **'Yakında'**
  String get commonComingSoon;

  /// No description provided for @errorNetwork.
  ///
  /// In tr, this message translates to:
  /// **'İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene.'**
  String get errorNetwork;

  /// No description provided for @errorLoad.
  ///
  /// In tr, this message translates to:
  /// **'Veriler yüklenemedi. Tekrar dene.'**
  String get errorLoad;

  /// No description provided for @errorSave.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedilemedi. Tekrar dene.'**
  String get errorSave;

  /// No description provided for @navHome.
  ///
  /// In tr, this message translates to:
  /// **'Ana Sayfa'**
  String get navHome;

  /// No description provided for @navHistory.
  ///
  /// In tr, this message translates to:
  /// **'Geçmiş'**
  String get navHistory;

  /// No description provided for @navGroups.
  ///
  /// In tr, this message translates to:
  /// **'Ortak Ev'**
  String get navGroups;

  /// No description provided for @navReport.
  ///
  /// In tr, this message translates to:
  /// **'Rapor'**
  String get navReport;

  /// No description provided for @navAddExpense.
  ///
  /// In tr, this message translates to:
  /// **'Gider ekle'**
  String get navAddExpense;

  /// No description provided for @navPendingApprovals.
  ///
  /// In tr, this message translates to:
  /// **'{count} onay bekliyor'**
  String navPendingApprovals(int count);

  /// No description provided for @sharedTotalLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ortak · toplam {amount}'**
  String sharedTotalLabel(String amount);

  /// No description provided for @largeAmountTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tutarı kontrol et'**
  String get largeAmountTitle;

  /// No description provided for @largeAmountMessage.
  ///
  /// In tr, this message translates to:
  /// **'{amount} girdin. Doğru mu?'**
  String largeAmountMessage(String amount);

  /// No description provided for @largeAmountFix.
  ///
  /// In tr, this message translates to:
  /// **'Düzelt'**
  String get largeAmountFix;

  /// No description provided for @ownerToggleNoGroup.
  ///
  /// In tr, this message translates to:
  /// **'Ortak gider için önce Ortak Ev sekmesinden bir gruba katıl.'**
  String get ownerToggleNoGroup;

  /// No description provided for @homeScanReceipt.
  ///
  /// In tr, this message translates to:
  /// **'Fiş tara'**
  String get homeScanReceipt;

  /// No description provided for @homeBills.
  ///
  /// In tr, this message translates to:
  /// **'Faturalar'**
  String get homeBills;

  /// No description provided for @homeSharedHouse.
  ///
  /// In tr, this message translates to:
  /// **'Ortak Ev'**
  String get homeSharedHouse;

  /// No description provided for @homeRecentExpenses.
  ///
  /// In tr, this message translates to:
  /// **'Son harcamalar'**
  String get homeRecentExpenses;

  /// No description provided for @homeSeeAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get homeSeeAll;

  /// No description provided for @homeNoExpensesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz gider yok'**
  String get homeNoExpensesTitle;

  /// No description provided for @homeNoExpensesMessage.
  ///
  /// In tr, this message translates to:
  /// **'+ butonuyla ilk giderini ekle.'**
  String get homeNoExpensesMessage;

  /// No description provided for @homeLeftThisMonth.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay kalan'**
  String get homeLeftThisMonth;

  /// No description provided for @homeIncome.
  ///
  /// In tr, this message translates to:
  /// **'Gelir'**
  String get homeIncome;

  /// No description provided for @homeExpense.
  ///
  /// In tr, this message translates to:
  /// **'Gider'**
  String get homeExpense;

  /// No description provided for @homeGreeting.
  ///
  /// In tr, this message translates to:
  /// **'Merhaba, {name}'**
  String homeGreeting(String name);

  /// No description provided for @homeProfile.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get homeProfile;

  /// No description provided for @onboardingLogo.
  ///
  /// In tr, this message translates to:
  /// **'Payım logosu'**
  String get onboardingLogo;

  /// No description provided for @onboardingStart.
  ///
  /// In tr, this message translates to:
  /// **'Başlayalım'**
  String get onboardingStart;

  /// No description provided for @onboardingHaveAccount.
  ///
  /// In tr, this message translates to:
  /// **'Zaten hesabım var'**
  String get onboardingHaveAccount;

  /// No description provided for @onboardingPage.
  ///
  /// In tr, this message translates to:
  /// **'Sayfa {page} / {count}'**
  String onboardingPage(int page, int count);

  /// No description provided for @onboardingSlide1Title.
  ///
  /// In tr, this message translates to:
  /// **'Fişini çek, gerisini biz halledelim'**
  String get onboardingSlide1Title;

  /// No description provided for @onboardingSlide1Text.
  ///
  /// In tr, this message translates to:
  /// **'Harcamalarını otomatik takip et, ev arkadaşlarınla ortak bütçeyi kolayca böl.'**
  String get onboardingSlide1Text;

  /// No description provided for @onboardingSlide2Title.
  ///
  /// In tr, this message translates to:
  /// **'Maaşını gir, ne kadar kaldığını gör'**
  String get onboardingSlide2Title;

  /// No description provided for @onboardingSlide2Text.
  ///
  /// In tr, this message translates to:
  /// **'Aylık gelirini ve limitlerini belirle, sınırı aşmadan uyarı al.'**
  String get onboardingSlide2Text;

  /// No description provided for @onboardingSlide3Title.
  ///
  /// In tr, this message translates to:
  /// **'Ev arkadaşlarınla masrafları adil böl'**
  String get onboardingSlide3Title;

  /// No description provided for @onboardingSlide3Text.
  ///
  /// In tr, this message translates to:
  /// **'Faturaları ve ortak alışverişi ekle, kimin kime ne kadar borcu olduğunu anında gör.'**
  String get onboardingSlide3Text;

  /// No description provided for @onboardingReceiptCard.
  ///
  /// In tr, this message translates to:
  /// **'ŞOK Market fişi'**
  String get onboardingReceiptCard;

  /// No description provided for @onboardingAiRead.
  ///
  /// In tr, this message translates to:
  /// **'AI okudu'**
  String get onboardingAiRead;

  /// No description provided for @onboardingBread.
  ///
  /// In tr, this message translates to:
  /// **'Ekmek'**
  String get onboardingBread;

  /// No description provided for @onboardingMilk.
  ///
  /// In tr, this message translates to:
  /// **'Süt 1L'**
  String get onboardingMilk;

  /// No description provided for @onboardingDetergent.
  ///
  /// In tr, this message translates to:
  /// **'Deterjan'**
  String get onboardingDetergent;

  /// No description provided for @onboardingTotal.
  ///
  /// In tr, this message translates to:
  /// **'Toplam'**
  String get onboardingTotal;

  /// No description provided for @onboardingBudgetCard.
  ///
  /// In tr, this message translates to:
  /// **'{month} bütçen'**
  String onboardingBudgetCard(String month);

  /// No description provided for @onboardingLeft.
  ///
  /// In tr, this message translates to:
  /// **'Kalan'**
  String get onboardingLeft;

  /// No description provided for @onboardingSalary.
  ///
  /// In tr, this message translates to:
  /// **'Maaş'**
  String get onboardingSalary;

  /// No description provided for @onboardingSpent.
  ///
  /// In tr, this message translates to:
  /// **'Harcanan'**
  String get onboardingSpent;

  /// No description provided for @onboardingHouseCard.
  ///
  /// In tr, this message translates to:
  /// **'Ev · 3 kişi'**
  String get onboardingHouseCard;

  /// No description provided for @onboardingSplitFairly.
  ///
  /// In tr, this message translates to:
  /// **'Adil bölündü'**
  String get onboardingSplitFairly;

  /// No description provided for @onboardingYou.
  ///
  /// In tr, this message translates to:
  /// **'Sen'**
  String get onboardingYou;

  /// No description provided for @onboardingElectricity.
  ///
  /// In tr, this message translates to:
  /// **'Elektrik faturası'**
  String get onboardingElectricity;

  /// No description provided for @authLoginTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar hoş geldin'**
  String get authLoginTitle;

  /// No description provided for @authLoginSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesabına giriş yap ve harcamalarını takip etmeye devam et.'**
  String get authLoginSubtitle;

  /// No description provided for @authForgotPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifremi unuttum'**
  String get authForgotPassword;

  /// No description provided for @authSignIn.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yap'**
  String get authSignIn;

  /// No description provided for @authNoAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın yok mu?'**
  String get authNoAccount;

  /// No description provided for @authSignUp.
  ///
  /// In tr, this message translates to:
  /// **'Kayıt ol'**
  String get authSignUp;

  /// No description provided for @authOr.
  ///
  /// In tr, this message translates to:
  /// **'veya'**
  String get authOr;

  /// No description provided for @authGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Google ile devam et'**
  String get authGoogle;

  /// No description provided for @authRegisterTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesap oluştur'**
  String get authRegisterTitle;

  /// No description provided for @authRegisterSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Harcamalarını takip etmeye birkaç adımda başla.'**
  String get authRegisterSubtitle;

  /// No description provided for @authNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Adın'**
  String get authNameHint;

  /// No description provided for @authPasswordHint.
  ///
  /// In tr, this message translates to:
  /// **'En az {min} karakter'**
  String authPasswordHint(int min);

  /// No description provided for @authPasswordAgain.
  ///
  /// In tr, this message translates to:
  /// **'Şifre (tekrar)'**
  String get authPasswordAgain;

  /// No description provided for @authHaveAccount.
  ///
  /// In tr, this message translates to:
  /// **'Zaten hesabın var mı?'**
  String get authHaveAccount;

  /// No description provided for @authVerifyTitle.
  ///
  /// In tr, this message translates to:
  /// **'E-postanı doğrula'**
  String get authVerifyTitle;

  /// No description provided for @authVerifySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'{email} adresine 6 haneli bir kod gönderdik. Gelmediyse spam klasörüne de bak.'**
  String authVerifySubtitle(String email);

  /// No description provided for @authVerify.
  ///
  /// In tr, this message translates to:
  /// **'Doğrula'**
  String get authVerify;

  /// No description provided for @authDifferentEmail.
  ///
  /// In tr, this message translates to:
  /// **'Farklı bir e-posta mı?'**
  String get authDifferentEmail;

  /// No description provided for @authGoBack.
  ///
  /// In tr, this message translates to:
  /// **'Geri dön'**
  String get authGoBack;

  /// No description provided for @authNewCodeSent.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kod gönderildi.'**
  String get authNewCodeSent;

  /// No description provided for @authCodeLabel.
  ///
  /// In tr, this message translates to:
  /// **'Doğrulama kodu'**
  String get authCodeLabel;

  /// No description provided for @authCodeHint.
  ///
  /// In tr, this message translates to:
  /// **'{length} haneli kod'**
  String authCodeHint(int length);

  /// No description provided for @authResendIn.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar gönder ({time})'**
  String authResendIn(String time);

  /// No description provided for @authResendCode.
  ///
  /// In tr, this message translates to:
  /// **'Kodu tekrar gönder'**
  String get authResendCode;

  /// No description provided for @authResetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Şifreni sıfırla'**
  String get authResetTitle;

  /// No description provided for @authResetSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesabının e-postasını gir, sana 6 haneli bir kod gönderelim.'**
  String get authResetSubtitle;

  /// No description provided for @authSendCode.
  ///
  /// In tr, this message translates to:
  /// **'Kod gönder'**
  String get authSendCode;

  /// No description provided for @authEnterCodeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kodu gir'**
  String get authEnterCodeTitle;

  /// No description provided for @authEnterCodeSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'{email} kayıtlıysa 6 haneli bir kod gönderdik. Gelmediyse spam klasörüne de bak.'**
  String authEnterCodeSubtitle(String email);

  /// No description provided for @authContinue.
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get authContinue;

  /// No description provided for @authNewPasswordTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni şifre'**
  String get authNewPasswordTitle;

  /// No description provided for @authNewPasswordSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın için yeni bir şifre belirle.'**
  String get authNewPasswordSubtitle;

  /// No description provided for @authUpdatePassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi güncelle'**
  String get authUpdatePassword;

  /// No description provided for @authNewPasswordAgain.
  ///
  /// In tr, this message translates to:
  /// **'Yeni şifre (tekrar)'**
  String get authNewPasswordAgain;

  /// No description provided for @authRememberPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreni hatırladın mı?'**
  String get authRememberPassword;

  /// No description provided for @authPasswordUpdated.
  ///
  /// In tr, this message translates to:
  /// **'Şifren güncellendi.'**
  String get authPasswordUpdated;

  /// No description provided for @authErrorInvalidCredentials.
  ///
  /// In tr, this message translates to:
  /// **'E-posta veya şifre hatalı.'**
  String get authErrorInvalidCredentials;

  /// No description provided for @authErrorEmailInUse.
  ///
  /// In tr, this message translates to:
  /// **'Bu e-posta zaten kayıtlı. Giriş yapmayı dene.'**
  String get authErrorEmailInUse;

  /// No description provided for @authErrorWeakPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifre çok zayıf. Daha uzun ve tahmin edilmesi zor bir şifre seç.'**
  String get authErrorWeakPassword;

  /// No description provided for @authErrorEmailNotConfirmed.
  ///
  /// In tr, this message translates to:
  /// **'E-postanı henüz doğrulamadın.'**
  String get authErrorEmailNotConfirmed;

  /// No description provided for @authErrorInvalidCode.
  ///
  /// In tr, this message translates to:
  /// **'Kod hatalı ya da süresi dolmuş. Kontrol et veya yeni kod iste.'**
  String get authErrorInvalidCode;

  /// No description provided for @authErrorSamePassword.
  ///
  /// In tr, this message translates to:
  /// **'Yeni şifren eskisiyle aynı olamaz.'**
  String get authErrorSamePassword;

  /// No description provided for @authErrorEmailNotAuthorized.
  ///
  /// In tr, this message translates to:
  /// **'Doğrulama e-postası gönderilemedi. Daha sonra tekrar dene.'**
  String get authErrorEmailNotAuthorized;

  /// No description provided for @authErrorTooManyRequests.
  ///
  /// In tr, this message translates to:
  /// **'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.'**
  String get authErrorTooManyRequests;

  /// No description provided for @authErrorUnknown.
  ///
  /// In tr, this message translates to:
  /// **'Bir şeyler ters gitti. Tekrar dene.'**
  String get authErrorUnknown;

  /// No description provided for @validatorNameRequired.
  ///
  /// In tr, this message translates to:
  /// **'Ad gerekli'**
  String get validatorNameRequired;

  /// No description provided for @validatorEmailRequired.
  ///
  /// In tr, this message translates to:
  /// **'E-posta gerekli'**
  String get validatorEmailRequired;

  /// No description provided for @validatorEmailInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Geçerli bir e-posta adresi gir'**
  String get validatorEmailInvalid;

  /// No description provided for @validatorPasswordRequired.
  ///
  /// In tr, this message translates to:
  /// **'Şifre gerekli'**
  String get validatorPasswordRequired;

  /// No description provided for @validatorPasswordTooShort.
  ///
  /// In tr, this message translates to:
  /// **'Şifre en az {min} karakter olmalı'**
  String validatorPasswordTooShort(int min);

  /// No description provided for @validatorCodeRequired.
  ///
  /// In tr, this message translates to:
  /// **'Kod gerekli'**
  String get validatorCodeRequired;

  /// No description provided for @validatorCodeInvalid.
  ///
  /// In tr, this message translates to:
  /// **'{length} haneli kodu gir'**
  String validatorCodeInvalid(int length);

  /// No description provided for @validatorPasswordAgain.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi tekrar gir'**
  String get validatorPasswordAgain;

  /// No description provided for @validatorPasswordsDontMatch.
  ///
  /// In tr, this message translates to:
  /// **'Şifreler eşleşmiyor'**
  String get validatorPasswordsDontMatch;

  /// No description provided for @profileTitle.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get profileTitle;

  /// No description provided for @profileMoney.
  ///
  /// In tr, this message translates to:
  /// **'Para'**
  String get profileMoney;

  /// No description provided for @profileAutoTracking.
  ///
  /// In tr, this message translates to:
  /// **'Otomatik takip'**
  String get profileAutoTracking;

  /// No description provided for @profileNotifications.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get profileNotifications;

  /// No description provided for @profileLanguage.
  ///
  /// In tr, this message translates to:
  /// **'Dil'**
  String get profileLanguage;

  /// No description provided for @profileData.
  ///
  /// In tr, this message translates to:
  /// **'Veriler'**
  String get profileData;

  /// No description provided for @profileIncome.
  ///
  /// In tr, this message translates to:
  /// **'Aylık gelir (maaş)'**
  String get profileIncome;

  /// No description provided for @profileBudgetLimits.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe limitleri'**
  String get profileBudgetLimits;

  /// No description provided for @profileNoLimits.
  ///
  /// In tr, this message translates to:
  /// **'Henüz yok'**
  String get profileNoLimits;

  /// No description provided for @profileLimitCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} limit'**
  String profileLimitCount(int count);

  /// No description provided for @profileCategories.
  ///
  /// In tr, this message translates to:
  /// **'Kategoriler'**
  String get profileCategories;

  /// No description provided for @profileRecurringAndBills.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlanan giderler ve faturalar'**
  String get profileRecurringAndBills;

  /// No description provided for @profileBankSmsAndroidOnly.
  ///
  /// In tr, this message translates to:
  /// **'Banka SMS\'leri yalnızca Android\'de okunabilir. Banka harcamalarında \"SMS yapıştır\" her telefonda çalışır.'**
  String get profileBankSmsAndroidOnly;

  /// No description provided for @profileSmsPermissionOffTitle.
  ///
  /// In tr, this message translates to:
  /// **'SMS izni kapalı'**
  String get profileSmsPermissionOffTitle;

  /// No description provided for @profileSmsPermissionOffMessage.
  ///
  /// In tr, this message translates to:
  /// **'Android bu izni artık sormuyor. Ayarlar › İzinler › SMS bölümünden açabilirsin.'**
  String get profileSmsPermissionOffMessage;

  /// No description provided for @profileReadBankSms.
  ///
  /// In tr, this message translates to:
  /// **'Banka SMS\'lerini oku'**
  String get profileReadBankSms;

  /// No description provided for @profileBankPermissionExplanation.
  ///
  /// In tr, this message translates to:
  /// **'Payım banka SMS\'lerini sadece telefonunda okur. Mesajın kendisi, şifreler, kart ve hesap numaraları asla kaydedilmez; sadece tutar, iş yeri, tarih ve banka adı saklanır. Hiçbir şey sen onaylamadan harcama olarak eklenmez.'**
  String get profileBankPermissionExplanation;

  /// No description provided for @profileBankPermissionDenied.
  ///
  /// In tr, this message translates to:
  /// **'SMS izni verilmedi. Banka harcamalarında \"SMS yapıştır\" ile yine ekleyebilirsin.'**
  String get profileBankPermissionDenied;

  /// No description provided for @profileBankReadingInfo.
  ///
  /// In tr, this message translates to:
  /// **'Sadece banka SMS\'leri okunur ve telefonunda işlenir; mesajlar sunucuya gönderilmez. Harcamalar sen onaylayınca eklenir. Yalnızca Android.'**
  String get profileBankReadingInfo;

  /// No description provided for @profileBankExpenses.
  ///
  /// In tr, this message translates to:
  /// **'Banka harcamaları'**
  String get profileBankExpenses;

  /// No description provided for @profileBankPending.
  ///
  /// In tr, this message translates to:
  /// **'{count} bekliyor'**
  String profileBankPending(int count);

  /// No description provided for @profileBillReminders.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme günü hatırlat'**
  String get profileBillReminders;

  /// No description provided for @profileBillRemindersInfo.
  ///
  /// In tr, this message translates to:
  /// **'Faturalardan önce bildirim al.'**
  String get profileBillRemindersInfo;

  /// No description provided for @profilePhoneNotificationsOff.
  ///
  /// In tr, this message translates to:
  /// **'Telefon bildirimleri kapalı.'**
  String get profilePhoneNotificationsOff;

  /// No description provided for @profileReminderSettings.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatma ayarları'**
  String get profileReminderSettings;

  /// No description provided for @profileSignOutQuestion.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yapılsın mı?'**
  String get profileSignOutQuestion;

  /// No description provided for @profileSignOutMessage.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar giriş yaparak devam edebilirsin.'**
  String get profileSignOutMessage;

  /// No description provided for @profileSignOut.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yap'**
  String get profileSignOut;

  /// No description provided for @profileLanguageSaveFailed.
  ///
  /// In tr, this message translates to:
  /// **'Dil profiline kaydedilemedi; bu telefonda yine de kullanılıyor.'**
  String get profileLanguageSaveFailed;

  /// No description provided for @languageTurkish.
  ///
  /// In tr, this message translates to:
  /// **'Türkçe'**
  String get languageTurkish;

  /// No description provided for @languageEnglish.
  ///
  /// In tr, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @profileIncomeSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Aylık gelir'**
  String get profileIncomeSheetTitle;

  /// No description provided for @profileIncomeSheetInfo.
  ///
  /// In tr, this message translates to:
  /// **'Ana sayfadaki \"Bu ay kalan\" bu tutara göre hesaplanır.'**
  String get profileIncomeSheetInfo;

  /// No description provided for @profileEditNameTitle.
  ///
  /// In tr, this message translates to:
  /// **'Adını düzenle'**
  String get profileEditNameTitle;

  /// No description provided for @resetConfirmWord.
  ///
  /// In tr, this message translates to:
  /// **'SIFIRLA'**
  String get resetConfirmWord;

  /// No description provided for @resetDone.
  ///
  /// In tr, this message translates to:
  /// **'Verilerin sıfırlandı'**
  String get resetDone;

  /// No description provided for @resetPersonalExplanation.
  ///
  /// In tr, this message translates to:
  /// **'Silinecek: kişisel harcamaların, faturaların, tekrarlanan giderlerin, bütçe limitlerin, aylık gelirin ve fişlerin (fotoğraflarıyla).\n\nKalacak: hesabın, adın, grupların ve ortak harcamalar. Ortak ürünlü fişlerin yalnızca ortak kısmı kalır.'**
  String get resetPersonalExplanation;

  /// No description provided for @resetAreYouSure.
  ///
  /// In tr, this message translates to:
  /// **'Emin misin?'**
  String get resetAreYouSure;

  /// No description provided for @resetAction.
  ///
  /// In tr, this message translates to:
  /// **'Sıfırla'**
  String get resetAction;

  /// No description provided for @resetResetting.
  ///
  /// In tr, this message translates to:
  /// **'Sıfırlanıyor…'**
  String get resetResetting;

  /// No description provided for @resetPersonal.
  ///
  /// In tr, this message translates to:
  /// **'Harcamalarımı sıfırla'**
  String get resetPersonal;

  /// No description provided for @resetEverything.
  ///
  /// In tr, this message translates to:
  /// **'Her şeyi sıfırla'**
  String get resetEverything;

  /// No description provided for @resetEverythingExplanation.
  ///
  /// In tr, this message translates to:
  /// **'Bu geri alınamaz. Kişisel harcamaların, faturaların, tekrarlanan giderlerin, bütçe limitlerin, aylık gelirin ve fişlerin silinir; ayrıca tüm gruplarından ayrılırsın.\n\nGrup kurucusuysan kuruculuk en eski üyeye geçer; son üyeysen grup kapanır. Geçmiş ortak harcamalar diğer üyelerde kalır, adın \"ayrıldı\" olarak görünür.\n\nHesabın ve adın kalır.'**
  String get resetEverythingExplanation;

  /// No description provided for @resetTypeToConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Onaylamak için {word} yaz'**
  String resetTypeToConfirm(String word);

  /// No description provided for @resetSettleFirst.
  ///
  /// In tr, this message translates to:
  /// **'Önce {group} grubunda hesaplaş'**
  String resetSettleFirst(String group);

  /// No description provided for @resetPendingApprovalsFirst.
  ///
  /// In tr, this message translates to:
  /// **'{group} grubunda onay bekleyen kayıtlar var. Önce onları tamamla.'**
  String resetPendingApprovalsFirst(String group);

  /// No description provided for @categoryMarket.
  ///
  /// In tr, this message translates to:
  /// **'Market'**
  String get categoryMarket;

  /// No description provided for @categoryYemeIcme.
  ///
  /// In tr, this message translates to:
  /// **'Yeme İçme'**
  String get categoryYemeIcme;

  /// No description provided for @categoryUlasim.
  ///
  /// In tr, this message translates to:
  /// **'Ulaşım'**
  String get categoryUlasim;

  /// No description provided for @categoryTemizlik.
  ///
  /// In tr, this message translates to:
  /// **'Temizlik'**
  String get categoryTemizlik;

  /// No description provided for @categoryEglence.
  ///
  /// In tr, this message translates to:
  /// **'Eğlence'**
  String get categoryEglence;

  /// No description provided for @categoryFatura.
  ///
  /// In tr, this message translates to:
  /// **'Fatura'**
  String get categoryFatura;

  /// No description provided for @categoryKira.
  ///
  /// In tr, this message translates to:
  /// **'Kira'**
  String get categoryKira;

  /// No description provided for @categoryKisiselBakim.
  ///
  /// In tr, this message translates to:
  /// **'Kişisel bakım'**
  String get categoryKisiselBakim;

  /// No description provided for @categorySebzeMeyve.
  ///
  /// In tr, this message translates to:
  /// **'Sebze Meyve'**
  String get categorySebzeMeyve;

  /// No description provided for @categoryDiger.
  ///
  /// In tr, this message translates to:
  /// **'Diğer'**
  String get categoryDiger;

  /// No description provided for @billTypeElektrik.
  ///
  /// In tr, this message translates to:
  /// **'Elektrik'**
  String get billTypeElektrik;

  /// No description provided for @billTypeSu.
  ///
  /// In tr, this message translates to:
  /// **'Su'**
  String get billTypeSu;

  /// No description provided for @billTypeDogalgaz.
  ///
  /// In tr, this message translates to:
  /// **'Doğal gaz'**
  String get billTypeDogalgaz;

  /// No description provided for @billTypeInternet.
  ///
  /// In tr, this message translates to:
  /// **'İnternet'**
  String get billTypeInternet;

  /// No description provided for @billTypeTelefon.
  ///
  /// In tr, this message translates to:
  /// **'Telefon'**
  String get billTypeTelefon;

  /// No description provided for @billTypeDiger.
  ///
  /// In tr, this message translates to:
  /// **'Diğer'**
  String get billTypeDiger;

  /// No description provided for @sourceReceipt.
  ///
  /// In tr, this message translates to:
  /// **'Fişten okundu'**
  String get sourceReceipt;

  /// No description provided for @sourceBank.
  ///
  /// In tr, this message translates to:
  /// **'Banka SMS\'i'**
  String get sourceBank;

  /// No description provided for @sourceManual.
  ///
  /// In tr, this message translates to:
  /// **'Elle eklendi'**
  String get sourceManual;

  /// No description provided for @sourceReceiptShort.
  ///
  /// In tr, this message translates to:
  /// **'Fiş'**
  String get sourceReceiptShort;

  /// No description provided for @sourceBankShort.
  ///
  /// In tr, this message translates to:
  /// **'Banka'**
  String get sourceBankShort;

  /// No description provided for @sourceManualShort.
  ///
  /// In tr, this message translates to:
  /// **'Elle'**
  String get sourceManualShort;

  /// No description provided for @pastMonthTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu {noun} {day} tarihli.'**
  String pastMonthTitle(String noun, String day);

  /// No description provided for @pastMonthOtherYear.
  ///
  /// In tr, this message translates to:
  /// **'O tarihe kaydet'**
  String get pastMonthOtherYear;

  /// No description provided for @pastMonthSaveTo.
  ///
  /// In tr, this message translates to:
  /// **'{month}\'{suffix} kaydet'**
  String pastMonthSaveTo(String month, String suffix);

  /// No description provided for @pastMonthChangeDate.
  ///
  /// In tr, this message translates to:
  /// **'Tarihi değiştir'**
  String get pastMonthChangeDate;

  /// No description provided for @pastMonthThisMonth.
  ///
  /// In tr, this message translates to:
  /// **'Bu aya kaydet'**
  String get pastMonthThisMonth;

  /// No description provided for @pastMonthNounReceipt.
  ///
  /// In tr, this message translates to:
  /// **'fiş'**
  String get pastMonthNounReceipt;

  /// No description provided for @pastMonthNounExpense.
  ///
  /// In tr, this message translates to:
  /// **'harcama'**
  String get pastMonthNounExpense;

  /// No description provided for @expenseBillInfo.
  ///
  /// In tr, this message translates to:
  /// **'Faturalar\'dan \"Geri al\" ile geri alabilirsin.'**
  String get expenseBillInfo;

  /// No description provided for @expenseRecurringInfo.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlanan gider. Durdurmak için Faturalar › Tekrarlanan giderler.'**
  String get expenseRecurringInfo;

  /// No description provided for @historyFilterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get historyFilterAll;

  /// No description provided for @historyFilterShared.
  ///
  /// In tr, this message translates to:
  /// **'Ortak'**
  String get historyFilterShared;

  /// No description provided for @dayToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get dayToday;

  /// No description provided for @dayYesterday.
  ///
  /// In tr, this message translates to:
  /// **'Dün'**
  String get dayYesterday;

  /// No description provided for @groupNotMember.
  ///
  /// In tr, this message translates to:
  /// **'Artık bu grubun üyesi değilsin.'**
  String get groupNotMember;

  /// No description provided for @expenseUpdated.
  ///
  /// In tr, this message translates to:
  /// **'Gider güncellendi'**
  String get expenseUpdated;

  /// No description provided for @expenseNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Bu gider bulunamadı.'**
  String get expenseNotFound;

  /// No description provided for @commonClose.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get commonClose;

  /// No description provided for @expenseEditTitle.
  ///
  /// In tr, this message translates to:
  /// **'Gideri düzenle'**
  String get expenseEditTitle;

  /// No description provided for @commonCategory.
  ///
  /// In tr, this message translates to:
  /// **'Kategori'**
  String get commonCategory;

  /// No description provided for @commonDate.
  ///
  /// In tr, this message translates to:
  /// **'Tarih'**
  String get commonDate;

  /// No description provided for @expenseTitleLabel.
  ///
  /// In tr, this message translates to:
  /// **'Başlık'**
  String get expenseTitleLabel;

  /// No description provided for @commonNote.
  ///
  /// In tr, this message translates to:
  /// **'Not'**
  String get commonNote;

  /// No description provided for @commonOptional.
  ///
  /// In tr, this message translates to:
  /// **'İsteğe bağlı'**
  String get commonOptional;

  /// No description provided for @commonWhoseIsIt.
  ///
  /// In tr, this message translates to:
  /// **'Kime ait?'**
  String get commonWhoseIsIt;

  /// No description provided for @groupsLoadFailed.
  ///
  /// In tr, this message translates to:
  /// **'Gruplar yüklenemedi.'**
  String get groupsLoadFailed;

  /// No description provided for @splitEqual.
  ///
  /// In tr, this message translates to:
  /// **'Eşit böl'**
  String get splitEqual;

  /// No description provided for @splitCustom.
  ///
  /// In tr, this message translates to:
  /// **'Kişiye özel'**
  String get splitCustom;

  /// No description provided for @splitPickPeople.
  ///
  /// In tr, this message translates to:
  /// **'Kimler için olduğunu seç.'**
  String get splitPickPeople;

  /// No description provided for @splitOnlyYou.
  ///
  /// In tr, this message translates to:
  /// **'Sadece sen seçildin: bu senin giderin.'**
  String get splitOnlyYou;

  /// No description provided for @splitHead.
  ///
  /// In tr, this message translates to:
  /// **'{group} · {count} kişi'**
  String splitHead(String group, int count);

  /// No description provided for @splitEqualPreview.
  ///
  /// In tr, this message translates to:
  /// **'{head} · eşit bölünür'**
  String splitEqualPreview(String head);

  /// No description provided for @splitHeadYourShare.
  ///
  /// In tr, this message translates to:
  /// **'{head} · senin payın {amount}'**
  String splitHeadYourShare(String head, String amount);

  /// No description provided for @splitPerPerson.
  ///
  /// In tr, this message translates to:
  /// **'{head} · kişi başı {amount}'**
  String splitPerPerson(String head, String amount);

  /// No description provided for @splitYouAndOthers.
  ///
  /// In tr, this message translates to:
  /// **'{head} · senin payın {mine}, diğerleri {others}'**
  String splitYouAndOthers(String head, String mine, String others);

  /// No description provided for @deleteSharedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ortak gider silinsin mi?'**
  String get deleteSharedTitle;

  /// No description provided for @deleteSharedMessage.
  ///
  /// In tr, this message translates to:
  /// **'Grup bakiyeleri değişecek.'**
  String get deleteSharedMessage;

  /// No description provided for @deleteExpenseTitle.
  ///
  /// In tr, this message translates to:
  /// **'Gider silinsin mi?'**
  String get deleteExpenseTitle;

  /// No description provided for @deleteOwnSideMessage.
  ///
  /// In tr, this message translates to:
  /// **'Sadece senin kısmın silinir; ortak kısım grupta kalır.'**
  String get deleteOwnSideMessage;

  /// No description provided for @deleteReceiptTitle.
  ///
  /// In tr, this message translates to:
  /// **'Fiş silinsin mi?'**
  String get deleteReceiptTitle;

  /// No description provided for @deleteReceiptMessage.
  ///
  /// In tr, this message translates to:
  /// **'Fiş, ürünleri ve fotoğrafı silinir.'**
  String get deleteReceiptMessage;

  /// No description provided for @deleteNamedMessage.
  ///
  /// In tr, this message translates to:
  /// **'\"{title}\" silinecek.'**
  String deleteNamedMessage(String title);

  /// No description provided for @deleteOnlyPayer.
  ///
  /// In tr, this message translates to:
  /// **'Sadece ödeyen silebilir.'**
  String get deleteOnlyPayer;

  /// No description provided for @deleteGone.
  ///
  /// In tr, this message translates to:
  /// **'Bu gider artık yok.'**
  String get deleteGone;

  /// No description provided for @deleteFailed.
  ///
  /// In tr, this message translates to:
  /// **'Silinemedi. Tekrar dene.'**
  String get deleteFailed;

  /// No description provided for @commonDelete.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get commonDelete;

  /// No description provided for @deleted.
  ///
  /// In tr, this message translates to:
  /// **'Silindi'**
  String get deleted;

  /// No description provided for @commonUndo.
  ///
  /// In tr, this message translates to:
  /// **'Geri al'**
  String get commonUndo;

  /// No description provided for @historyMonthLabel.
  ///
  /// In tr, this message translates to:
  /// **'{month}: '**
  String historyMonthLabel(String month);

  /// No description provided for @historySearchHint.
  ///
  /// In tr, this message translates to:
  /// **'Mağaza veya ürün ara'**
  String get historySearchHint;

  /// No description provided for @historySharedSuffix.
  ///
  /// In tr, this message translates to:
  /// **' · Ortak'**
  String get historySharedSuffix;

  /// No description provided for @historyNoResults.
  ///
  /// In tr, this message translates to:
  /// **'Sonuç bulunamadı'**
  String get historyNoResults;

  /// No description provided for @historyNoResultsHint.
  ///
  /// In tr, this message translates to:
  /// **'Farklı bir arama veya filtre dene.'**
  String get historyNoResultsHint;

  /// No description provided for @entryManual.
  ///
  /// In tr, this message translates to:
  /// **'Elle gir'**
  String get entryManual;

  /// No description provided for @entryBill.
  ///
  /// In tr, this message translates to:
  /// **'Fatura'**
  String get entryBill;

  /// No description provided for @expenseYourShare.
  ///
  /// In tr, this message translates to:
  /// **'Payın {amount}'**
  String expenseYourShare(String amount);

  /// No description provided for @expenseSourceLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kaynak'**
  String get expenseSourceLabel;

  /// No description provided for @commonGroup.
  ///
  /// In tr, this message translates to:
  /// **'Grup'**
  String get commonGroup;

  /// No description provided for @budgetLeft.
  ///
  /// In tr, this message translates to:
  /// **'{amount} kaldı'**
  String budgetLeft(String amount);

  /// No description provided for @budgetLeftCareful.
  ///
  /// In tr, this message translates to:
  /// **'{amount} kaldı · dikkat'**
  String budgetLeftCareful(String amount);

  /// No description provided for @budgetOver.
  ///
  /// In tr, this message translates to:
  /// **'{amount} aşıldı'**
  String budgetOver(String amount);

  /// No description provided for @budgetLastDay.
  ///
  /// In tr, this message translates to:
  /// **'Bugün ayın son günü.'**
  String get budgetLastDay;

  /// No description provided for @budgetDaysLeft.
  ///
  /// In tr, this message translates to:
  /// **'Ay bitimine {days} gün var.'**
  String budgetDaysLeft(int days);

  /// No description provided for @budgetAlertMessage.
  ///
  /// In tr, this message translates to:
  /// **' limitinin %{suffixed} kullandın. {days}'**
  String budgetAlertMessage(int percent, String suffixed, String days);

  /// No description provided for @budgetLimitOver.
  ///
  /// In tr, this message translates to:
  /// **'{name} limiti {amount} aşıldı'**
  String budgetLimitOver(String name, String amount);

  /// No description provided for @budgetLimitUsed.
  ///
  /// In tr, this message translates to:
  /// **'{name} limitinin %{suffixed} kullanıldı'**
  String budgetLimitUsed(String name, int percent, String suffixed);

  /// No description provided for @budgetCategoryTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bir kategori zaten başka bir limitte.'**
  String get budgetCategoryTaken;

  /// No description provided for @budgetEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz limit yok'**
  String get budgetEmptyTitle;

  /// No description provided for @budgetEmptyMessage.
  ///
  /// In tr, this message translates to:
  /// **'Bir kategori için aylık limit belirle, yaklaştığında seni uyaralım.'**
  String get budgetEmptyMessage;

  /// No description provided for @budgetOfLimit.
  ///
  /// In tr, this message translates to:
  /// **' / {limit}'**
  String budgetOfLimit(String limit);

  /// No description provided for @budgetAddLimit.
  ///
  /// In tr, this message translates to:
  /// **'+ Yeni limit ekle'**
  String get budgetAddLimit;

  /// No description provided for @budgetLimitTitle.
  ///
  /// In tr, this message translates to:
  /// **'{name} limiti'**
  String budgetLimitTitle(String name);

  /// No description provided for @budgetNewLimit.
  ///
  /// In tr, this message translates to:
  /// **'Yeni limit'**
  String get budgetNewLimit;

  /// No description provided for @categoryNewShort.
  ///
  /// In tr, this message translates to:
  /// **'+ Yeni'**
  String get categoryNewShort;

  /// No description provided for @budgetNameOptional.
  ///
  /// In tr, this message translates to:
  /// **'Ad (isteğe bağlı)'**
  String get budgetNameOptional;

  /// No description provided for @budgetNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. Mutfak'**
  String get budgetNameHint;

  /// No description provided for @budgetDeleteLimit.
  ///
  /// In tr, this message translates to:
  /// **'Limiti sil'**
  String get budgetDeleteLimit;

  /// No description provided for @budgetCategoryInOther.
  ///
  /// In tr, this message translates to:
  /// **'{category} zaten \"{limit}\" limitinde'**
  String budgetCategoryInOther(String category, String limit);

  /// No description provided for @budgetEnable.
  ///
  /// In tr, this message translates to:
  /// **'Aç'**
  String get budgetEnable;

  /// No description provided for @categoryNameTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu isimde bir kategori zaten var.'**
  String get categoryNameTaken;

  /// No description provided for @categoryMine.
  ///
  /// In tr, this message translates to:
  /// **'Benim kategorilerim'**
  String get categoryMine;

  /// No description provided for @categoryNew.
  ///
  /// In tr, this message translates to:
  /// **'+ Yeni kategori'**
  String get categoryNew;

  /// No description provided for @categoryBuiltIn.
  ///
  /// In tr, this message translates to:
  /// **'Hazır kategoriler'**
  String get categoryBuiltIn;

  /// No description provided for @categoryCannotChange.
  ///
  /// In tr, this message translates to:
  /// **'Değiştirilemez'**
  String get categoryCannotChange;

  /// No description provided for @categoryNoneYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz kendi kategorin yok.'**
  String get categoryNoneYet;

  /// No description provided for @categoryDeleteQuestion.
  ///
  /// In tr, this message translates to:
  /// **'\"{name}\" silinsin mi?'**
  String categoryDeleteQuestion(String name);

  /// No description provided for @categoryNoExpenses.
  ///
  /// In tr, this message translates to:
  /// **'Bu kategoride gider yok.'**
  String get categoryNoExpenses;

  /// No description provided for @categoryMoveToOther.
  ///
  /// In tr, this message translates to:
  /// **'Bu kategorideki {count} gider \"Diğer\" kategorisine taşınacak.'**
  String categoryMoveToOther(int count);

  /// No description provided for @categoryDeleted.
  ///
  /// In tr, this message translates to:
  /// **'Kategori silindi'**
  String get categoryDeleted;

  /// No description provided for @categoryNameRequired.
  ///
  /// In tr, this message translates to:
  /// **'Bir ad yaz.'**
  String get categoryNameRequired;

  /// No description provided for @categoryNameTooLong.
  ///
  /// In tr, this message translates to:
  /// **'En fazla {max} karakter.'**
  String categoryNameTooLong(int max);

  /// No description provided for @categoryNewTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kategori'**
  String get categoryNewTitle;

  /// No description provided for @categoryEditTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kategoriyi düzenle'**
  String get categoryEditTitle;

  /// No description provided for @categoryNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. Kırtasiye'**
  String get categoryNameHint;

  /// No description provided for @categoryIcon.
  ///
  /// In tr, this message translates to:
  /// **'Simge'**
  String get categoryIcon;

  /// No description provided for @categoryColor.
  ///
  /// In tr, this message translates to:
  /// **'Renk'**
  String get categoryColor;

  /// No description provided for @groupPendingApprovals.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekleyen kayıtlar var. Önce onları tamamla.'**
  String get groupPendingApprovals;

  /// No description provided for @groupSettleBeforeLeaving.
  ///
  /// In tr, this message translates to:
  /// **'Önce hesaplaş: ayrılmak için bakiyen ₺0 olmalı.'**
  String get groupSettleBeforeLeaving;

  /// No description provided for @groupErrorInvalidCode.
  ///
  /// In tr, this message translates to:
  /// **'Bu kodla açık bir grup bulunamadı. Kodu kontrol et.'**
  String get groupErrorInvalidCode;

  /// No description provided for @groupErrorNameRequired.
  ///
  /// In tr, this message translates to:
  /// **'Grup adını yaz.'**
  String get groupErrorNameRequired;

  /// No description provided for @groupErrorSignedOut.
  ///
  /// In tr, this message translates to:
  /// **'Oturumun sona erdi. Tekrar giriş yap.'**
  String get groupErrorSignedOut;

  /// No description provided for @groupErrorNotMember.
  ///
  /// In tr, this message translates to:
  /// **'Bu kişi artık grubun üyesi değil.'**
  String get groupErrorNotMember;

  /// No description provided for @groupErrorOnlyOwnerRemoves.
  ///
  /// In tr, this message translates to:
  /// **'Üyeleri yalnızca grup kurucusu çıkarabilir.'**
  String get groupErrorOnlyOwnerRemoves;

  /// No description provided for @groupErrorOnlyPayerUndoes.
  ///
  /// In tr, this message translates to:
  /// **'Bu faturayı yalnızca ödeyen geri alabilir.'**
  String get groupErrorOnlyPayerUndoes;

  /// No description provided for @groupErrorNotCreditor.
  ///
  /// In tr, this message translates to:
  /// **'Bu satırı yalnızca alacaklı olan işaretleyebilir.'**
  String get groupErrorNotCreditor;

  /// No description provided for @groupErrorLinePaid.
  ///
  /// In tr, this message translates to:
  /// **'Ödenmiş satır değiştirilemez.'**
  String get groupErrorLinePaid;

  /// No description provided for @groupErrorNotEntryCreator.
  ///
  /// In tr, this message translates to:
  /// **'Bu satırı yalnızca ekleyen değiştirebilir.'**
  String get groupErrorNotEntryCreator;

  /// No description provided for @groupErrorLineNotApproved.
  ///
  /// In tr, this message translates to:
  /// **'Onaylanmamış satır ödendi işaretlenemez.'**
  String get groupErrorLineNotApproved;

  /// No description provided for @groupErrorNothingToApprove.
  ///
  /// In tr, this message translates to:
  /// **'Bu kayıt artık onay beklemiyor.'**
  String get groupErrorNothingToApprove;

  /// No description provided for @groupErrorNothingToResubmit.
  ///
  /// In tr, this message translates to:
  /// **'Bu kayıt zaten onay bekliyor.'**
  String get groupErrorNothingToResubmit;

  /// No description provided for @groupErrorEntryNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Bu kayıt artık yok.'**
  String get groupErrorEntryNotFound;

  /// No description provided for @groupErrorReasonTooLong.
  ///
  /// In tr, this message translates to:
  /// **'Neden en fazla 200 karakter olabilir.'**
  String get groupErrorReasonTooLong;

  /// No description provided for @groupErrorOnlyOwnerRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Ortak tekrarlanan gideri yalnızca grup kurucusu değiştirebilir; ödeyen de grupta olmalı.'**
  String get groupErrorOnlyOwnerRecurring;

  /// No description provided for @ledgerPayment.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme'**
  String get ledgerPayment;

  /// No description provided for @ledgerManualLine.
  ///
  /// In tr, this message translates to:
  /// **'Elle eklenen satır'**
  String get ledgerManualLine;

  /// No description provided for @ledgerSharedPart.
  ///
  /// In tr, this message translates to:
  /// **'{label} · ortak'**
  String ledgerSharedPart(String label);

  /// No description provided for @ledgerWithDetail.
  ///
  /// In tr, this message translates to:
  /// **'{label} ({detail})'**
  String ledgerWithDetail(String label, String detail);

  /// No description provided for @groupsSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Ev ve yurt arkadaşlarınla masrafları böl.'**
  String get groupsSubtitle;

  /// No description provided for @groupsEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz bir grubun yok'**
  String get groupsEmptyTitle;

  /// No description provided for @groupsEmptyMessage.
  ///
  /// In tr, this message translates to:
  /// **'Ev arkadaşlarınla bir grup kur ya da davet koduyla katıl.'**
  String get groupsEmptyMessage;

  /// No description provided for @groupsYours.
  ///
  /// In tr, this message translates to:
  /// **'Grupların'**
  String get groupsYours;

  /// No description provided for @groupCreate.
  ///
  /// In tr, this message translates to:
  /// **'Grup oluştur'**
  String get groupCreate;

  /// No description provided for @groupJoinWithCode.
  ///
  /// In tr, this message translates to:
  /// **'Kodla katıl'**
  String get groupJoinWithCode;

  /// No description provided for @groupJoined.
  ///
  /// In tr, this message translates to:
  /// **'{name} grubuna katıldın'**
  String groupJoined(String name);

  /// No description provided for @groupAlreadyIn.
  ///
  /// In tr, this message translates to:
  /// **'Zaten {name} grubundasın'**
  String groupAlreadyIn(String name);

  /// No description provided for @groupOwesYou.
  ///
  /// In tr, this message translates to:
  /// **'Sana borçlu'**
  String get groupOwesYou;

  /// No description provided for @groupYouOwe.
  ///
  /// In tr, this message translates to:
  /// **'Senin borcun'**
  String get groupYouOwe;

  /// No description provided for @groupNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Grup bulunamadı'**
  String get groupNotFound;

  /// No description provided for @groupNotMemberYou.
  ///
  /// In tr, this message translates to:
  /// **'Bu grubun üyesi değilsin.'**
  String get groupNotMemberYou;

  /// No description provided for @groupInvite.
  ///
  /// In tr, this message translates to:
  /// **'Üye davet et'**
  String get groupInvite;

  /// No description provided for @groupInviteInfo.
  ///
  /// In tr, this message translates to:
  /// **'Ev arkadaşların bu kodla \"Kodla katıl\" diyerek gruba girebilir.'**
  String get groupInviteInfo;

  /// No description provided for @groupAddSharedExpense.
  ///
  /// In tr, this message translates to:
  /// **'Ortak gider ekle'**
  String get groupAddSharedExpense;

  /// No description provided for @groupSettlement.
  ///
  /// In tr, this message translates to:
  /// **'Hesaplaşma'**
  String get groupSettlement;

  /// No description provided for @groupWhoPaidWhat.
  ///
  /// In tr, this message translates to:
  /// **'Kim ne kadar ödedi?'**
  String get groupWhoPaidWhat;

  /// No description provided for @groupMembers.
  ///
  /// In tr, this message translates to:
  /// **'Üyeler'**
  String get groupMembers;

  /// No description provided for @groupLeave.
  ///
  /// In tr, this message translates to:
  /// **'Gruptan ayrıl'**
  String get groupLeave;

  /// No description provided for @groupLeaveLastMember.
  ///
  /// In tr, this message translates to:
  /// **'Son üye sensin: grup kapanır ve kimse katılamaz.'**
  String get groupLeaveLastMember;

  /// No description provided for @groupLeaveOwnerPasses.
  ///
  /// In tr, this message translates to:
  /// **'Grup kuruculuğu {name} adlı üyeye geçer.'**
  String groupLeaveOwnerPasses(String name);

  /// No description provided for @groupLeaveNeedCode.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar katılmak için davet kodu gerekir.'**
  String get groupLeaveNeedCode;

  /// No description provided for @groupLeaveQuestion.
  ///
  /// In tr, this message translates to:
  /// **'{name} grubundan ayrılınsın mı?'**
  String groupLeaveQuestion(String name);

  /// No description provided for @groupLeaveAction.
  ///
  /// In tr, this message translates to:
  /// **'Ayrıl'**
  String get groupLeaveAction;

  /// No description provided for @groupLeft.
  ///
  /// In tr, this message translates to:
  /// **'{name} grubundan ayrıldın'**
  String groupLeft(String name);

  /// No description provided for @groupTotalOwedToYou.
  ///
  /// In tr, this message translates to:
  /// **'Toplamda sana borçlular'**
  String get groupTotalOwedToYou;

  /// No description provided for @groupTotalYouOwe.
  ///
  /// In tr, this message translates to:
  /// **'Toplamda borcun'**
  String get groupTotalYouOwe;

  /// No description provided for @groupAllSquare.
  ///
  /// In tr, this message translates to:
  /// **'Hesaplar denk'**
  String get groupAllSquare;

  /// No description provided for @groupMonthShared.
  ///
  /// In tr, this message translates to:
  /// **'{month} ortak harcama: {total} · senin payın {share}'**
  String groupMonthShared(String month, String total, String share);

  /// No description provided for @groupNoOtherMembers.
  ///
  /// In tr, this message translates to:
  /// **'Henüz başka üye yok.'**
  String get groupNoOtherMembers;

  /// No description provided for @memberYou.
  ///
  /// In tr, this message translates to:
  /// **'{name} (sen)'**
  String memberYou(String name);

  /// No description provided for @groupMemberMonthShare.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay payı {amount}'**
  String groupMemberMonthShare(String amount);

  /// No description provided for @groupOwner.
  ///
  /// In tr, this message translates to:
  /// **'Kurucu'**
  String get groupOwner;

  /// No description provided for @groupRemoveMember.
  ///
  /// In tr, this message translates to:
  /// **'{name} adlı üyeyi çıkar'**
  String groupRemoveMember(String name);

  /// No description provided for @groupRemoveQuestion.
  ///
  /// In tr, this message translates to:
  /// **'{name} gruptan çıkarılsın mı?'**
  String groupRemoveQuestion(String name);

  /// No description provided for @groupRemoveInfo.
  ///
  /// In tr, this message translates to:
  /// **'Bakiyesi grupta kalır ve hesaplaşmada görünmeye devam eder.'**
  String get groupRemoveInfo;

  /// No description provided for @groupRemoveAction.
  ///
  /// In tr, this message translates to:
  /// **'Çıkar'**
  String get groupRemoveAction;

  /// No description provided for @groupRemoved.
  ///
  /// In tr, this message translates to:
  /// **'{name} gruptan çıkarıldı'**
  String groupRemoved(String name);

  /// No description provided for @memberLeft.
  ///
  /// In tr, this message translates to:
  /// **'{name} (ayrıldı)'**
  String memberLeft(String name);

  /// No description provided for @memberFormer.
  ///
  /// In tr, this message translates to:
  /// **'Ayrılan üye'**
  String get memberFormer;

  /// No description provided for @ledgerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesap defteri'**
  String get ledgerTitle;

  /// No description provided for @ledgerWith.
  ///
  /// In tr, this message translates to:
  /// **'{name} ile hesap'**
  String ledgerWith(String name);

  /// No description provided for @ledgerAddLine.
  ///
  /// In tr, this message translates to:
  /// **'Satır ekle'**
  String get ledgerAddLine;

  /// No description provided for @ledgerEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz satır yok'**
  String get ledgerEmptyTitle;

  /// No description provided for @ledgerEmptyMessage.
  ///
  /// In tr, this message translates to:
  /// **'Ortak giderler ve eklediğin satırlar burada görünür.'**
  String get ledgerEmptyMessage;

  /// No description provided for @commonYou.
  ///
  /// In tr, this message translates to:
  /// **'Sen'**
  String get commonYou;

  /// No description provided for @ledgerPayer.
  ///
  /// In tr, this message translates to:
  /// **'Ödeyen'**
  String get ledgerPayer;

  /// No description provided for @ledgerStatus.
  ///
  /// In tr, this message translates to:
  /// **'Durum'**
  String get ledgerStatus;

  /// No description provided for @ledgerPaid.
  ///
  /// In tr, this message translates to:
  /// **'Ödendi'**
  String get ledgerPaid;

  /// No description provided for @ledgerYouPaid.
  ///
  /// In tr, this message translates to:
  /// **'Sen ödedin'**
  String get ledgerYouPaid;

  /// No description provided for @ledgerOtherPaid.
  ///
  /// In tr, this message translates to:
  /// **'{name} ödedi'**
  String ledgerOtherPaid(String name);

  /// No description provided for @approvalPending.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekliyor'**
  String get approvalPending;

  /// No description provided for @approvalRejected.
  ///
  /// In tr, this message translates to:
  /// **'Reddedildi'**
  String get approvalRejected;

  /// No description provided for @approvalRejectedReason.
  ///
  /// In tr, this message translates to:
  /// **'Reddedildi · {reason}'**
  String approvalRejectedReason(String reason);

  /// No description provided for @ledgerMarkAfterApproval.
  ///
  /// In tr, this message translates to:
  /// **'Onaydan sonra işaretlenebilir'**
  String get ledgerMarkAfterApproval;

  /// No description provided for @ledgerMarkUnpaid.
  ///
  /// In tr, this message translates to:
  /// **'Ödenmedi olarak işaretle'**
  String get ledgerMarkUnpaid;

  /// No description provided for @ledgerMarkPaid.
  ///
  /// In tr, this message translates to:
  /// **'Ödendi olarak işaretle'**
  String get ledgerMarkPaid;

  /// No description provided for @approvalsWaiting.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekleyenler'**
  String get approvalsWaiting;

  /// No description provided for @approvalsRejected.
  ///
  /// In tr, this message translates to:
  /// **'Reddedilenler'**
  String get approvalsRejected;

  /// No description provided for @approvalsSomeMember.
  ///
  /// In tr, this message translates to:
  /// **'Bir üye'**
  String get approvalsSomeMember;

  /// No description provided for @approvalNameAmount.
  ///
  /// In tr, this message translates to:
  /// **'{name}: {amount}'**
  String approvalNameAmount(String name, String amount);

  /// No description provided for @approvalYouPaid.
  ///
  /// In tr, this message translates to:
  /// **'Ödeyen sen · {amount}'**
  String approvalYouPaid(String amount);

  /// No description provided for @approvalYouOwe.
  ///
  /// In tr, this message translates to:
  /// **'Borcun {amount}'**
  String approvalYouOwe(String amount);

  /// No description provided for @approvalOwesYou.
  ///
  /// In tr, this message translates to:
  /// **'Sana borçlu {amount}'**
  String approvalOwesYou(String amount);

  /// No description provided for @approvalRejectedBy.
  ///
  /// In tr, this message translates to:
  /// **'{name} reddetti · {label}'**
  String approvalRejectedBy(String name, String label);

  /// No description provided for @approvalAddedBy.
  ///
  /// In tr, this message translates to:
  /// **'{name} ekledi · {label}'**
  String approvalAddedBy(String name, String label);

  /// No description provided for @approvalReason.
  ///
  /// In tr, this message translates to:
  /// **'Neden: {reason}'**
  String approvalReason(String reason);

  /// No description provided for @approvalReject.
  ///
  /// In tr, this message translates to:
  /// **'Reddet'**
  String get approvalReject;

  /// No description provided for @approvalApprove.
  ///
  /// In tr, this message translates to:
  /// **'Onayla'**
  String get approvalApprove;

  /// No description provided for @approvalEditInLedger.
  ///
  /// In tr, this message translates to:
  /// **'Defterde düzenle'**
  String get approvalEditInLedger;

  /// No description provided for @billUndoPayment.
  ///
  /// In tr, this message translates to:
  /// **'Ödemeyi geri al'**
  String get billUndoPayment;

  /// No description provided for @approvalResend.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar gönder'**
  String get approvalResend;

  /// No description provided for @approvalRejectInfo.
  ///
  /// In tr, this message translates to:
  /// **'Ekleyen kişi nedenini görür.'**
  String get approvalRejectInfo;

  /// No description provided for @approvalReasonLabel.
  ///
  /// In tr, this message translates to:
  /// **'Neden (isteğe bağlı)'**
  String get approvalReasonLabel;

  /// No description provided for @approvalReasonHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. tutar yanlış'**
  String get approvalReasonHint;

  /// No description provided for @groupCreateInfo.
  ///
  /// In tr, this message translates to:
  /// **'Ev veya yurt odası için bir grup kur, arkadaşlarını davet et.'**
  String get groupCreateInfo;

  /// No description provided for @groupNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Grup adı'**
  String get groupNameLabel;

  /// No description provided for @groupNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. Kuzeykent Evi'**
  String get groupNameHint;

  /// No description provided for @groupCreating.
  ///
  /// In tr, this message translates to:
  /// **'Oluşturuluyor…'**
  String get groupCreating;

  /// No description provided for @groupCreateAction.
  ///
  /// In tr, this message translates to:
  /// **'Oluştur'**
  String get groupCreateAction;

  /// No description provided for @groupReady.
  ///
  /// In tr, this message translates to:
  /// **'{name} hazır'**
  String groupReady(String name);

  /// No description provided for @commonOk.
  ///
  /// In tr, this message translates to:
  /// **'Tamam'**
  String get commonOk;

  /// No description provided for @groupCardLine.
  ///
  /// In tr, this message translates to:
  /// **'{count} kişi · {month}: {total}'**
  String groupCardLine(int count, String month, String total);

  /// No description provided for @groupSquare.
  ///
  /// In tr, this message translates to:
  /// **'Denk'**
  String get groupSquare;

  /// No description provided for @groupWhich.
  ///
  /// In tr, this message translates to:
  /// **'Hangi grup?'**
  String get groupWhich;

  /// No description provided for @inviteCopied.
  ///
  /// In tr, this message translates to:
  /// **'Kod kopyalandı'**
  String get inviteCopied;

  /// No description provided for @inviteCode.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodu'**
  String get inviteCode;

  /// No description provided for @inviteCopy.
  ///
  /// In tr, this message translates to:
  /// **'Kopyala'**
  String get inviteCopy;

  /// No description provided for @inviteShare.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş'**
  String get inviteShare;

  /// No description provided for @groupJoinInfo.
  ///
  /// In tr, this message translates to:
  /// **'Ev arkadaşından aldığın 6 haneli davet kodunu yaz.'**
  String get groupJoinInfo;

  /// No description provided for @groupJoining.
  ///
  /// In tr, this message translates to:
  /// **'Katılınıyor…'**
  String get groupJoining;

  /// No description provided for @groupJoinAction.
  ///
  /// In tr, this message translates to:
  /// **'Katıl'**
  String get groupJoinAction;

  /// No description provided for @ledgerTheyOweMe.
  ///
  /// In tr, this message translates to:
  /// **'O bana borçlu'**
  String get ledgerTheyOweMe;

  /// No description provided for @ledgerIOweThem.
  ///
  /// In tr, this message translates to:
  /// **'Ben ona borçluyum'**
  String get ledgerIOweThem;

  /// No description provided for @ledgerDeleteQuestion.
  ///
  /// In tr, this message translates to:
  /// **'Satır silinsin mi?'**
  String get ledgerDeleteQuestion;

  /// No description provided for @ledgerDeleteInfo.
  ///
  /// In tr, this message translates to:
  /// **'Bu satır iki tarafın defterinden de silinir.'**
  String get ledgerDeleteInfo;

  /// No description provided for @ledgerEditLine.
  ///
  /// In tr, this message translates to:
  /// **'Satırı düzenle'**
  String get ledgerEditLine;

  /// No description provided for @ledgerNoteHint.
  ///
  /// In tr, this message translates to:
  /// **'Ne için?'**
  String get ledgerNoteHint;

  /// No description provided for @commonChange.
  ///
  /// In tr, this message translates to:
  /// **'Değiştir'**
  String get commonChange;

  /// No description provided for @ledgerDeleteLine.
  ///
  /// In tr, this message translates to:
  /// **'Satırı sil'**
  String get ledgerDeleteLine;

  /// No description provided for @ledgerYouAreOwed.
  ///
  /// In tr, this message translates to:
  /// **'Alacağın {amount}'**
  String ledgerYouAreOwed(String amount);

  /// No description provided for @ledgerClosed.
  ///
  /// In tr, this message translates to:
  /// **'Hesap kapandı'**
  String get ledgerClosed;

  /// No description provided for @memberPickerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kimin için?'**
  String get memberPickerTitle;

  /// No description provided for @memberPickerInfo.
  ///
  /// In tr, this message translates to:
  /// **'Seçilenler arasında eşit bölünür.'**
  String get memberPickerInfo;

  /// No description provided for @payerWho.
  ///
  /// In tr, this message translates to:
  /// **'Kim ödüyor?'**
  String get payerWho;

  /// No description provided for @payerYou.
  ///
  /// In tr, this message translates to:
  /// **'Sen ödersin'**
  String get payerYou;

  /// No description provided for @payerName.
  ///
  /// In tr, this message translates to:
  /// **'{name} öder'**
  String payerName(String name);

  /// No description provided for @payerLeft.
  ///
  /// In tr, this message translates to:
  /// **'Ödeyen gruptan ayrıldı'**
  String get payerLeft;

  /// No description provided for @inviteShareText.
  ///
  /// In tr, this message translates to:
  /// **'Payım\'da {name} grubuna katıl. Davet kodu: {code}'**
  String inviteShareText(String name, String code);

  /// No description provided for @dueOverdue.
  ///
  /// In tr, this message translates to:
  /// **'Gecikti'**
  String get dueOverdue;

  /// No description provided for @dueToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün son gün'**
  String get dueToday;

  /// No description provided for @dueDaysLeft.
  ///
  /// In tr, this message translates to:
  /// **'{days} gün kaldı'**
  String dueDaysLeft(int days);

  /// No description provided for @recurringReminder.
  ///
  /// In tr, this message translates to:
  /// **'{title} yarın — {amount}'**
  String recurringReminder(String title, String amount);

  /// No description provided for @recurringReminderGroup.
  ///
  /// In tr, this message translates to:
  /// **'{text} ({group})'**
  String recurringReminderGroup(String text, String group);

  /// No description provided for @paidBillTitle.
  ///
  /// In tr, this message translates to:
  /// **'{type} faturası'**
  String paidBillTitle(String type);

  /// No description provided for @dayOfMonthLabel.
  ///
  /// In tr, this message translates to:
  /// **'Her ayın {day}'**
  String dayOfMonthLabel(String day);

  /// No description provided for @dayOfMonthQuestion.
  ///
  /// In tr, this message translates to:
  /// **'Her ayın kaçında?'**
  String get dayOfMonthQuestion;

  /// No description provided for @profileRecurringExpenses.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlanan giderler'**
  String get profileRecurringExpenses;

  /// No description provided for @billsNoRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlanan gider yok'**
  String get billsNoRecurring;

  /// No description provided for @billsNone.
  ///
  /// In tr, this message translates to:
  /// **'Henüz fatura yok'**
  String get billsNone;

  /// No description provided for @billsAdd.
  ///
  /// In tr, this message translates to:
  /// **'Fatura ekle'**
  String get billsAdd;

  /// No description provided for @billsRecurringOwnerLine.
  ///
  /// In tr, this message translates to:
  /// **'{day} · {owner}'**
  String billsRecurringOwnerLine(String day, String owner);

  /// No description provided for @billsDue.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme {date}'**
  String billsDue(String date);

  /// No description provided for @billsTitleCompany.
  ///
  /// In tr, this message translates to:
  /// **'{type} · {company}'**
  String billsTitleCompany(String type, String company);

  /// No description provided for @billsGroupLine.
  ///
  /// In tr, this message translates to:
  /// **'{due} · Ortak · {group}'**
  String billsGroupLine(String due, String group);

  /// No description provided for @billsForMe.
  ///
  /// In tr, this message translates to:
  /// **'Bana'**
  String get billsForMe;

  /// No description provided for @billsFixedThisMonth.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay sabit giderler'**
  String get billsFixedThisMonth;

  /// No description provided for @billsPending.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen'**
  String get billsPending;

  /// No description provided for @billOnlyOwnerRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Ortak tekrarlanan gideri yalnızca grup kurucusu ekleyebilir.'**
  String get billOnlyOwnerRecurring;

  /// No description provided for @billAddNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni ekle'**
  String get billAddNew;

  /// No description provided for @billRecurringExpense.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlanan gider'**
  String get billRecurringExpense;

  /// No description provided for @billTitleHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. Ev kirası'**
  String get billTitleHint;

  /// No description provided for @billDueDate.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme tarihi'**
  String get billDueDate;

  /// No description provided for @billSplitWhenPaid.
  ///
  /// In tr, this message translates to:
  /// **'{group} · {count} kişi · ödendiğinde eşit bölünür'**
  String billSplitWhenPaid(String group, int count);

  /// No description provided for @billSplitPayer.
  ///
  /// In tr, this message translates to:
  /// **'{group} · {count} kişi · {payer}, eşit bölünür'**
  String billSplitPayer(String group, int count, String payer);

  /// No description provided for @billType.
  ///
  /// In tr, this message translates to:
  /// **'Tür'**
  String get billType;

  /// No description provided for @billPaidSnack.
  ///
  /// In tr, this message translates to:
  /// **'{type} ödendi'**
  String billPaidSnack(String type);

  /// No description provided for @billSplitYourShare.
  ///
  /// In tr, this message translates to:
  /// **'{group} · {count} kişiye bölünür · payın {share}'**
  String billSplitYourShare(String group, int count, String share);

  /// No description provided for @billsDueOn.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme {date}'**
  String billsDueOn(String date);

  /// No description provided for @recurringOnlyOwner.
  ///
  /// In tr, this message translates to:
  /// **'Yalnızca grup kurucusu değiştirebilir.'**
  String get recurringOnlyOwner;

  /// No description provided for @recurringStopQuestion.
  ///
  /// In tr, this message translates to:
  /// **'{title} durdurulsun mu?'**
  String recurringStopQuestion(String title);

  /// No description provided for @recurringStopInfo.
  ///
  /// In tr, this message translates to:
  /// **'Artık her ay kaydedilmez. Bu ay kaydedilen gider kalır.'**
  String get recurringStopInfo;

  /// No description provided for @recurringStop.
  ///
  /// In tr, this message translates to:
  /// **'Durdur'**
  String get recurringStop;

  /// No description provided for @recurringDayGroup.
  ///
  /// In tr, this message translates to:
  /// **'{day} · {group}'**
  String recurringDayGroup(String day, String group);

  /// No description provided for @recurringPayerLeft.
  ///
  /// In tr, this message translates to:
  /// **'{label} · kurucu yeni bir ödeyen seçmeli'**
  String recurringPayerLeft(String label);

  /// No description provided for @recurringSplit.
  ///
  /// In tr, this message translates to:
  /// **'{payer} · {count} kişiye bölünür · payın {share}'**
  String recurringSplit(String payer, int count, String share);

  /// No description provided for @billUndoQuestion.
  ///
  /// In tr, this message translates to:
  /// **'Ödemeyi geri al?'**
  String get billUndoQuestion;

  /// No description provided for @billUndoInfo.
  ///
  /// In tr, this message translates to:
  /// **'Ortak gider silinir, fatura yeniden ödenmedi olarak görünür.'**
  String get billUndoInfo;

  /// No description provided for @billUndone.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme geri alındı'**
  String get billUndone;

  /// No description provided for @billNeedAmount.
  ///
  /// In tr, this message translates to:
  /// **'Ödenecek tutarı gir.'**
  String get billNeedAmount;

  /// No description provided for @billNeedDueDate.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme tarihini seç.'**
  String get billNeedDueDate;

  /// No description provided for @receiptNeedMerchant.
  ///
  /// In tr, this message translates to:
  /// **'Mağaza adını yaz.'**
  String get receiptNeedMerchant;

  /// No description provided for @receiptNeedItem.
  ///
  /// In tr, this message translates to:
  /// **'En az bir ürün olmalı.'**
  String get receiptNeedItem;

  /// No description provided for @receiptFixUnpriced.
  ///
  /// In tr, this message translates to:
  /// **'Fiyatı okunamayan ürünü düzelt ya da sil.'**
  String get receiptFixUnpriced;

  /// No description provided for @receiptZeroTotal.
  ///
  /// In tr, this message translates to:
  /// **'Toplam ₺0 olamaz.'**
  String get receiptZeroTotal;

  /// No description provided for @receiptItemsTotalDiscounted.
  ///
  /// In tr, this message translates to:
  /// **'Ürünlerin toplamı (indirimle) {amount}'**
  String receiptItemsTotalDiscounted(String amount);

  /// No description provided for @receiptItemsTotal.
  ///
  /// In tr, this message translates to:
  /// **'Ürünlerin toplamı {amount}'**
  String receiptItemsTotal(String amount);

  /// No description provided for @receiptMismatch.
  ///
  /// In tr, this message translates to:
  /// **'{read}, fişteki toplam {printed}. {difference} fark var. Eksik ya da yanlış okunan ürünü düzelt.'**
  String receiptMismatch(String read, String printed, String difference);

  /// No description provided for @scanErrorDailyLimit.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü tarama hakkın doldu. Yarın tekrar dene ya da gideri elle gir.'**
  String get scanErrorDailyLimit;

  /// No description provided for @scanErrorTooLarge.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf çok büyük (en fazla 5 MB).'**
  String get scanErrorTooLarge;

  /// No description provided for @scanErrorUnsupported.
  ///
  /// In tr, this message translates to:
  /// **'Bu fotoğraf biçimi desteklenmiyor. JPG ya da PNG seç.'**
  String get scanErrorUnsupported;

  /// No description provided for @scanErrorFailed.
  ///
  /// In tr, this message translates to:
  /// **'Fiş okunamadı, tekrar dene.'**
  String get scanErrorFailed;

  /// No description provided for @scanErrorSignedOut.
  ///
  /// In tr, this message translates to:
  /// **'Oturumun sona erdi. Tekrar giriş yap.'**
  String get scanErrorSignedOut;

  /// No description provided for @cameraNoPermission.
  ///
  /// In tr, this message translates to:
  /// **'Kamera izni yok. Ayarlar › Uygulamalar › Payım › İzinler\'den aç.'**
  String get cameraNoPermission;

  /// No description provided for @cameraNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Kamera bulunamadı. Galeriden fotoğraf seçebilirsin.'**
  String get cameraNotFound;

  /// No description provided for @cameraFailed.
  ///
  /// In tr, this message translates to:
  /// **'Kamera açılamadı. Galeriden fotoğraf seçebilirsin.'**
  String get cameraFailed;

  /// No description provided for @scanNotReceipt.
  ///
  /// In tr, this message translates to:
  /// **'Bu bir fiş ya da fatura gibi görünmüyor.'**
  String get scanNotReceipt;

  /// No description provided for @scanUnreadable.
  ///
  /// In tr, this message translates to:
  /// **'Okunamadı. Fişi ya da faturayı düz tut, ışığı artır ve tekrar çek.'**
  String get scanUnreadable;

  /// No description provided for @billPickGroup.
  ///
  /// In tr, this message translates to:
  /// **'Ortak fatura için bir grup seç.'**
  String get billPickGroup;

  /// No description provided for @scanUnsavedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Değişiklikler kaydedilmedi'**
  String get scanUnsavedTitle;

  /// No description provided for @scanUnsavedMessage.
  ///
  /// In tr, this message translates to:
  /// **'Çıkarsan yaptığın düzeltmeler silinir.'**
  String get scanUnsavedMessage;

  /// No description provided for @scanLeave.
  ///
  /// In tr, this message translates to:
  /// **'Çık'**
  String get scanLeave;

  /// No description provided for @billDuplicateTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu fatura zaten kayıtlı'**
  String get billDuplicateTitle;

  /// No description provided for @billDuplicateMessage.
  ///
  /// In tr, this message translates to:
  /// **'{summary} Faturalar\'da var. Yine de kaydedilsin mi?'**
  String billDuplicateMessage(String summary);

  /// No description provided for @billSaveAnyway.
  ///
  /// In tr, this message translates to:
  /// **'Yine de kaydet'**
  String get billSaveAnyway;

  /// No description provided for @billSavedSnack.
  ///
  /// In tr, this message translates to:
  /// **'Fatura kaydedildi · {type} · {amount}'**
  String billSavedSnack(String type, String amount);

  /// No description provided for @scanSwitchToReceipt.
  ///
  /// In tr, this message translates to:
  /// **'Fiş mi? Fiş olarak kontrol et'**
  String get scanSwitchToReceipt;

  /// No description provided for @billCompany.
  ///
  /// In tr, this message translates to:
  /// **'Şirket'**
  String get billCompany;

  /// No description provided for @billCompanyHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. CK Enerji'**
  String get billCompanyHint;

  /// No description provided for @billCheckTitle.
  ///
  /// In tr, this message translates to:
  /// **'Faturayı kontrol et'**
  String get billCheckTitle;

  /// No description provided for @billPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Faturanın fotoğrafı'**
  String get billPhoto;

  /// No description provided for @commonPickDate.
  ///
  /// In tr, this message translates to:
  /// **'Tarih seç'**
  String get commonPickDate;

  /// No description provided for @billPeriod.
  ///
  /// In tr, this message translates to:
  /// **'Dönem'**
  String get billPeriod;

  /// No description provided for @commonPrevMonth.
  ///
  /// In tr, this message translates to:
  /// **'Önceki ay'**
  String get commonPrevMonth;

  /// No description provided for @commonNotChosen.
  ///
  /// In tr, this message translates to:
  /// **'Seçilmedi'**
  String get commonNotChosen;

  /// No description provided for @commonNextMonth.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki ay'**
  String get commonNextMonth;

  /// No description provided for @billDueMissing.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme tarihi okunamadı. Kaydetmeden önce tarihi seç.'**
  String get billDueMissing;

  /// No description provided for @billAmountMissing.
  ///
  /// In tr, this message translates to:
  /// **'Ödenecek tutar okunamadı. Tutarı gir.'**
  String get billAmountMissing;

  /// No description provided for @billAiRead.
  ///
  /// In tr, this message translates to:
  /// **'AI faturayı okudu. Kontrol edip düzelt.'**
  String get billAiRead;

  /// No description provided for @receiptMe.
  ///
  /// In tr, this message translates to:
  /// **'Ben'**
  String get receiptMe;

  /// No description provided for @receiptGroupNeeded.
  ///
  /// In tr, this message translates to:
  /// **'Ortak ürünler için bir grup gerekli.'**
  String get receiptGroupNeeded;

  /// No description provided for @receiptPickGroup.
  ///
  /// In tr, this message translates to:
  /// **'Ortak ürünler için bir grup seç.'**
  String get receiptPickGroup;

  /// No description provided for @receiptGroupFirst.
  ///
  /// In tr, this message translates to:
  /// **'Önce grubu seç, sonra kişileri.'**
  String get receiptGroupFirst;

  /// No description provided for @groupsLoading.
  ///
  /// In tr, this message translates to:
  /// **'Gruplar yükleniyor…'**
  String get groupsLoading;

  /// No description provided for @receiptNotMember.
  ///
  /// In tr, this message translates to:
  /// **'Artık bu grubun üyesi değilsin.'**
  String get receiptNotMember;

  /// No description provided for @receiptPayerNotMember.
  ///
  /// In tr, this message translates to:
  /// **'Ödeyen artık bu grubun üyesi değil.'**
  String get receiptPayerNotMember;

  /// No description provided for @scanSwitchToBill.
  ///
  /// In tr, this message translates to:
  /// **'Fatura mı? Fatura olarak kontrol et'**
  String get scanSwitchToBill;

  /// No description provided for @receiptItemHeader.
  ///
  /// In tr, this message translates to:
  /// **'Ürün'**
  String get receiptItemHeader;

  /// No description provided for @receiptSaveAndSplit.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet ve böl'**
  String get receiptSaveAndSplit;

  /// No description provided for @receiptCheckTitle.
  ///
  /// In tr, this message translates to:
  /// **'Fişi kontrol et'**
  String get receiptCheckTitle;

  /// No description provided for @receiptPayerPaid.
  ///
  /// In tr, this message translates to:
  /// **'{name} (ödedi)'**
  String receiptPayerPaid(String name);

  /// No description provided for @receiptPeopleCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kişi'**
  String receiptPeopleCount(int count);

  /// No description provided for @receiptGroupTotalShare.
  ///
  /// In tr, this message translates to:
  /// **'{group} · {count} kişi · toplam payın {share}'**
  String receiptGroupTotalShare(String group, int count, String share);

  /// No description provided for @receiptSharedLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ortak kısım adı (isteğe bağlı)'**
  String get receiptSharedLabel;

  /// No description provided for @receiptSharedLabelHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. akşam yemeği'**
  String get receiptSharedLabelHint;

  /// No description provided for @receiptAddItem.
  ///
  /// In tr, this message translates to:
  /// **'Ürün ekle'**
  String get receiptAddItem;

  /// No description provided for @receiptItemCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} ürün'**
  String receiptItemCount(int count);

  /// No description provided for @receiptEditInfo.
  ///
  /// In tr, this message translates to:
  /// **'Mağaza ve tarihi düzenle'**
  String get receiptEditInfo;

  /// No description provided for @receiptDateMissingLine.
  ///
  /// In tr, this message translates to:
  /// **'Tarih okunamadı · bugün ({today}) kullanılacak · {count}'**
  String receiptDateMissingLine(String today, String count);

  /// No description provided for @receiptYearFixed.
  ///
  /// In tr, this message translates to:
  /// **'Yıl düzeltildi (fişte geçen yıl okunmuştu)'**
  String get receiptYearFixed;

  /// No description provided for @receiptTotalMissing.
  ///
  /// In tr, this message translates to:
  /// **'Fişteki toplam okunamadı. Ürünleri kontrol et.'**
  String get receiptTotalMissing;

  /// No description provided for @receiptAiRead.
  ///
  /// In tr, this message translates to:
  /// **'AI ürünleri okudu ve kategorilere ayırdı. Kontrol edip düzelt.'**
  String get receiptAiRead;

  /// No description provided for @receiptPriceMissing.
  ///
  /// In tr, this message translates to:
  /// **'Fiyat okunamadı'**
  String get receiptPriceMissing;

  /// No description provided for @receiptQuantityMismatch.
  ///
  /// In tr, this message translates to:
  /// **'Miktar ile fiyat tutmuyor'**
  String get receiptQuantityMismatch;

  /// No description provided for @receiptMyShare.
  ///
  /// In tr, this message translates to:
  /// **'Benim payım'**
  String get receiptMyShare;

  /// No description provided for @receiptMember.
  ///
  /// In tr, this message translates to:
  /// **'Üye'**
  String get receiptMember;

  /// No description provided for @receiptItems.
  ///
  /// In tr, this message translates to:
  /// **'Ürünler'**
  String get receiptItems;

  /// No description provided for @receiptDiscount.
  ///
  /// In tr, this message translates to:
  /// **'Fiş indirimi'**
  String get receiptDiscount;

  /// No description provided for @receiptPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fişin fotoğrafı'**
  String get receiptPhoto;

  /// No description provided for @receiptBudgetImpact.
  ///
  /// In tr, this message translates to:
  /// **'Bütçene etkisi'**
  String get receiptBudgetImpact;

  /// No description provided for @scanTakeFailed.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf çekilemedi. Tekrar dene.'**
  String get scanTakeFailed;

  /// No description provided for @scanPickFailed.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf seçilemedi. Tekrar dene.'**
  String get scanPickFailed;

  /// No description provided for @scanTitle.
  ///
  /// In tr, this message translates to:
  /// **'Fiş tara'**
  String get scanTitle;

  /// No description provided for @scanFlashOff.
  ///
  /// In tr, this message translates to:
  /// **'Flaşı kapat'**
  String get scanFlashOff;

  /// No description provided for @scanFlashOn.
  ///
  /// In tr, this message translates to:
  /// **'Flaşı aç'**
  String get scanFlashOn;

  /// No description provided for @scanReading.
  ///
  /// In tr, this message translates to:
  /// **'Fiş okunuyor…'**
  String get scanReading;

  /// No description provided for @scanHint.
  ///
  /// In tr, this message translates to:
  /// **'Fişi çerçevenin içine al. Tüm satırlar görünsün.'**
  String get scanHint;

  /// No description provided for @scanGallery.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden seç'**
  String get scanGallery;

  /// No description provided for @scanShutter.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf çek'**
  String get scanShutter;

  /// No description provided for @receiptPeoplePick.
  ///
  /// In tr, this message translates to:
  /// **'Kişi…'**
  String get receiptPeoplePick;

  /// No description provided for @receiptPayerPrefix.
  ///
  /// In tr, this message translates to:
  /// **'Ödeyen: '**
  String get receiptPayerPrefix;

  /// No description provided for @receiptPickPayer.
  ///
  /// In tr, this message translates to:
  /// **'Ödeyeni seç'**
  String get receiptPickPayer;

  /// No description provided for @receiptWhoPaid.
  ///
  /// In tr, this message translates to:
  /// **'Kim ödedi?'**
  String get receiptWhoPaid;

  /// No description provided for @receiptInfoTitle.
  ///
  /// In tr, this message translates to:
  /// **'Fiş bilgileri'**
  String get receiptInfoTitle;

  /// No description provided for @receiptShop.
  ///
  /// In tr, this message translates to:
  /// **'Mağaza'**
  String get receiptShop;

  /// No description provided for @receiptShopHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. ŞOK Market'**
  String get receiptShopHint;

  /// No description provided for @receiptNoDateHint.
  ///
  /// In tr, this message translates to:
  /// **'Fişte tarih yok: bugün kaydedilir'**
  String get receiptNoDateHint;

  /// No description provided for @receiptEditItem.
  ///
  /// In tr, this message translates to:
  /// **'Ürünü düzenle'**
  String get receiptEditItem;

  /// No description provided for @receiptItemName.
  ///
  /// In tr, this message translates to:
  /// **'Ürün adı'**
  String get receiptItemName;

  /// No description provided for @receiptItemNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. Süt 1L'**
  String get receiptItemNameHint;

  /// No description provided for @receiptOnPaper.
  ///
  /// In tr, this message translates to:
  /// **'Fişte: {name}'**
  String receiptOnPaper(String name);

  /// No description provided for @receiptDeleteItem.
  ///
  /// In tr, this message translates to:
  /// **'Ürünü sil'**
  String get receiptDeleteItem;

  /// No description provided for @receiptPinchHint.
  ///
  /// In tr, this message translates to:
  /// **'Yakınlaştırmak için iki parmakla aç'**
  String get receiptPinchHint;

  /// No description provided for @bankMerged.
  ///
  /// In tr, this message translates to:
  /// **'Birleştirildi · iki kez sayılmayacak'**
  String get bankMerged;

  /// No description provided for @bankSaved.
  ///
  /// In tr, this message translates to:
  /// **'Harcama kaydedildi · {category} · {amount}'**
  String bankSaved(String category, String amount);

  /// No description provided for @bankIgnored.
  ///
  /// In tr, this message translates to:
  /// **'Yok sayıldı'**
  String get bankIgnored;

  /// No description provided for @bankPasteSms.
  ///
  /// In tr, this message translates to:
  /// **'SMS yapıştır'**
  String get bankPasteSms;

  /// No description provided for @bankEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni banka harcaması yok'**
  String get bankEmptyTitle;

  /// No description provided for @bankEmptyMessage.
  ///
  /// In tr, this message translates to:
  /// **'Banka SMS\'lerindeki harcamalar burada görünür; kaydetmeden önce sen onaylarsın.'**
  String get bankEmptyMessage;

  /// No description provided for @bankTitle.
  ///
  /// In tr, this message translates to:
  /// **'Banka harcamaları'**
  String get bankTitle;

  /// No description provided for @bankSmsUnsupported.
  ///
  /// In tr, this message translates to:
  /// **'Bu telefonda SMS okunamıyor. Banka mesajını \"SMS yapıştır\" ile ekleyebilirsin.'**
  String get bankSmsUnsupported;

  /// No description provided for @bankReadingOff.
  ///
  /// In tr, this message translates to:
  /// **'Banka SMS\'lerini okuma kapalı. Profil\'den açabilir ya da SMS yapıştırabilirsin.'**
  String get bankReadingOff;

  /// No description provided for @bankNoSmsPermission.
  ///
  /// In tr, this message translates to:
  /// **'SMS izni yok. Profil\'den tekrar açabilir ya da SMS yapıştırabilirsin.'**
  String get bankNoSmsPermission;

  /// No description provided for @bankPendingCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} banka harcaması onay bekliyor'**
  String bankPendingCount(int count);

  /// No description provided for @bankSuggested.
  ///
  /// In tr, this message translates to:
  /// **'Önerilen: {category}'**
  String bankSuggested(String category);

  /// No description provided for @bankIgnore.
  ///
  /// In tr, this message translates to:
  /// **'Yok say'**
  String get bankIgnore;

  /// No description provided for @bankOnlineCode.
  ///
  /// In tr, this message translates to:
  /// **'Online ödeme (onay kodu)'**
  String get bankOnlineCode;

  /// No description provided for @bankOnlineCodeInfo.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme tamamlanmamış olabilir; kesinleştiyse kaydet.'**
  String get bankOnlineCodeInfo;

  /// No description provided for @bankExistingItems.
  ///
  /// In tr, this message translates to:
  /// **'{title} · {count} ürün'**
  String bankExistingItems(String title, int count);

  /// No description provided for @bankDuplicateTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu harcama zaten kayıtlı olabilir'**
  String get bankDuplicateTitle;

  /// No description provided for @bankDuplicateInfo.
  ///
  /// In tr, this message translates to:
  /// **'Banka mesajındaki tutar, aynı gün kaydettiğin bir harcamayla eşleşiyor. Aynı harcama mı? Tek kayıt olarak birleştirebilirsin.'**
  String get bankDuplicateInfo;

  /// No description provided for @bankLabel.
  ///
  /// In tr, this message translates to:
  /// **'Banka'**
  String get bankLabel;

  /// No description provided for @bankMatches.
  ///
  /// In tr, this message translates to:
  /// **'Tutar ve gün eşleşiyor'**
  String get bankMatches;

  /// No description provided for @bankMerge.
  ///
  /// In tr, this message translates to:
  /// **'Aynı harcama, birleştir'**
  String get bankMerge;

  /// No description provided for @bankSeparate.
  ///
  /// In tr, this message translates to:
  /// **'Farklı harcama, ayrı ekle'**
  String get bankSeparate;

  /// No description provided for @bankPasteInfo.
  ///
  /// In tr, this message translates to:
  /// **'Banka mesajını buraya yapıştır. Mesaj sadece telefonunda okunur ve saklanmaz; şifreler ve numaralar alınmaz.'**
  String get bankPasteInfo;

  /// No description provided for @bankPasteHint.
  ///
  /// In tr, this message translates to:
  /// **'Banka SMS metni'**
  String get bankPasteHint;

  /// No description provided for @bankReading.
  ///
  /// In tr, this message translates to:
  /// **'Okunuyor…'**
  String get bankReading;

  /// No description provided for @bankRead.
  ///
  /// In tr, this message translates to:
  /// **'Oku'**
  String get bankRead;

  /// No description provided for @bankPickGroup.
  ///
  /// In tr, this message translates to:
  /// **'Ortak harcama için bir grup seç.'**
  String get bankPickGroup;

  /// No description provided for @bankSplitEqual.
  ///
  /// In tr, this message translates to:
  /// **'{group} · {count} kişi · eşit bölünür'**
  String bankSplitEqual(String group, int count);

  /// No description provided for @bankPasteAdded.
  ///
  /// In tr, this message translates to:
  /// **'Harcama bulundu ve listeye eklendi'**
  String get bankPasteAdded;

  /// No description provided for @bankPasteKnown.
  ///
  /// In tr, this message translates to:
  /// **'Bu mesaj zaten işlendi.'**
  String get bankPasteKnown;

  /// No description provided for @bankPasteTransfer.
  ///
  /// In tr, this message translates to:
  /// **'Havale/EFT ve gelen para mesajları şimdilik eklenmiyor.'**
  String get bankPasteTransfer;

  /// No description provided for @bankPasteNoPurchase.
  ///
  /// In tr, this message translates to:
  /// **'Bu mesajda bir harcama bulunamadı.'**
  String get bankPasteNoPurchase;

  /// No description provided for @reportErrorDailyLimit.
  ///
  /// In tr, this message translates to:
  /// **'Bugün en fazla 3 rapor oluşturabilirsin. Yarın tekrar dene.'**
  String get reportErrorDailyLimit;

  /// No description provided for @reportErrorNoData.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay harcama olmadığı için rapor oluşturulamaz.'**
  String get reportErrorNoData;

  /// No description provided for @reportErrorFailed.
  ///
  /// In tr, this message translates to:
  /// **'Rapor oluşturulamadı. Biraz sonra tekrar dene.'**
  String get reportErrorFailed;

  /// No description provided for @reportChangeUp.
  ///
  /// In tr, this message translates to:
  /// **'↑ %{percent}'**
  String reportChangeUp(String percent);

  /// No description provided for @reportChangeDown.
  ///
  /// In tr, this message translates to:
  /// **'↓ %{percent}'**
  String reportChangeDown(String percent);

  /// No description provided for @reportNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni'**
  String get reportNew;

  /// No description provided for @reportSame.
  ///
  /// In tr, this message translates to:
  /// **'Aynı'**
  String get reportSame;

  /// No description provided for @reportEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay gider yok'**
  String get reportEmptyTitle;

  /// No description provided for @reportEmptyMessage.
  ///
  /// In tr, this message translates to:
  /// **'Gider ekledikçe raporun burada oluşur.'**
  String get reportEmptyMessage;

  /// No description provided for @reportAiTitle.
  ///
  /// In tr, this message translates to:
  /// **'AI yorumları'**
  String get reportAiTitle;

  /// No description provided for @reportPreparing.
  ///
  /// In tr, this message translates to:
  /// **'Rapor hazırlanıyor…'**
  String get reportPreparing;

  /// No description provided for @reportCreate.
  ///
  /// In tr, this message translates to:
  /// **'AI raporu oluştur'**
  String get reportCreate;

  /// No description provided for @reportCreatedAt.
  ///
  /// In tr, this message translates to:
  /// **'Oluşturuldu: {at}'**
  String reportCreatedAt(String at);

  /// No description provided for @reportRefresh.
  ///
  /// In tr, this message translates to:
  /// **'Yenile'**
  String get reportRefresh;

  /// No description provided for @reportLoadFailed.
  ///
  /// In tr, this message translates to:
  /// **'AI raporu yüklenemedi.'**
  String get reportLoadFailed;

  /// No description provided for @reportPercentThisMonth.
  ///
  /// In tr, this message translates to:
  /// **'%{percent} · bu ay'**
  String reportPercentThisMonth(String percent);

  /// No description provided for @reportLastSixMonths.
  ///
  /// In tr, this message translates to:
  /// **'Son 6 ay'**
  String get reportLastSixMonths;

  /// No description provided for @reportTotalSpent.
  ///
  /// In tr, this message translates to:
  /// **'Toplam harcama'**
  String get reportTotalSpent;

  /// No description provided for @reportVsLastDown.
  ///
  /// In tr, this message translates to:
  /// **'Geçen aya göre −%{percent}'**
  String reportVsLastDown(String percent);

  /// No description provided for @reportVsLastUp.
  ///
  /// In tr, this message translates to:
  /// **'Geçen aya göre +%{percent}'**
  String reportVsLastUp(String percent);

  /// No description provided for @reportSameAsLast.
  ///
  /// In tr, this message translates to:
  /// **'Geçen ayla aynı'**
  String get reportSameAsLast;

  /// No description provided for @notifBillLate.
  ///
  /// In tr, this message translates to:
  /// **'{title} gecikti'**
  String notifBillLate(String title);

  /// No description provided for @notifBillToday.
  ///
  /// In tr, this message translates to:
  /// **'{title} bugün son gün'**
  String notifBillToday(String title);

  /// No description provided for @notifBillInDays.
  ///
  /// In tr, this message translates to:
  /// **'{title} {days} gün sonra'**
  String notifBillInDays(String title, int days);

  /// No description provided for @notifRecurringTomorrow.
  ///
  /// In tr, this message translates to:
  /// **'{title} yarın'**
  String notifRecurringTomorrow(String title);

  /// No description provided for @notifBankPending.
  ///
  /// In tr, this message translates to:
  /// **'{count} banka harcaması bekliyor'**
  String notifBankPending(int count);

  /// No description provided for @notifLimitExceeded.
  ///
  /// In tr, this message translates to:
  /// **'{name} limiti aşıldı'**
  String notifLimitExceeded(String name);

  /// No description provided for @notifLimitFull.
  ///
  /// In tr, this message translates to:
  /// **'{name} limiti doldu'**
  String notifLimitFull(String name);

  /// No description provided for @notifAwaitsApproval.
  ///
  /// In tr, this message translates to:
  /// **'{name} onayını bekliyor: {label}'**
  String notifAwaitsApproval(String name, String label);

  /// No description provided for @notifApproved.
  ///
  /// In tr, this message translates to:
  /// **'{name} onayladı: {label}'**
  String notifApproved(String name, String label);

  /// No description provided for @notifRejected.
  ///
  /// In tr, this message translates to:
  /// **'{name} reddetti: {label}'**
  String notifRejected(String name, String label);

  /// No description provided for @notifMarkedPaid.
  ///
  /// In tr, this message translates to:
  /// **'{name} ödendi olarak işaretledi: {label}'**
  String notifMarkedPaid(String name, String label);

  /// No description provided for @notifJoined.
  ///
  /// In tr, this message translates to:
  /// **'{name} {group} grubuna katıldı'**
  String notifJoined(String name, String group);

  /// No description provided for @notifLeft.
  ///
  /// In tr, this message translates to:
  /// **'{name} {group} grubundan ayrıldı'**
  String notifLeft(String name, String group);

  /// No description provided for @notifLastWeek.
  ///
  /// In tr, this message translates to:
  /// **'Son 7 gün'**
  String get notifLastWeek;

  /// No description provided for @notifOlder.
  ///
  /// In tr, this message translates to:
  /// **'Daha eski'**
  String get notifOlder;

  /// No description provided for @notifJustNow.
  ///
  /// In tr, this message translates to:
  /// **'Az önce'**
  String get notifJustNow;

  /// No description provided for @notifMinutesAgo.
  ///
  /// In tr, this message translates to:
  /// **'{minutes} dk önce'**
  String notifMinutesAgo(int minutes);

  /// No description provided for @notifHoursAgo.
  ///
  /// In tr, this message translates to:
  /// **'{hours} saat önce'**
  String notifHoursAgo(int hours);

  /// No description provided for @notifDaysAgo.
  ///
  /// In tr, this message translates to:
  /// **'{days} gün önce'**
  String notifDaysAgo(int days);

  /// No description provided for @reminderErrorDays.
  ///
  /// In tr, this message translates to:
  /// **'Gün sayısı 1 ile 14 arasında olmalı.'**
  String get reminderErrorDays;

  /// No description provided for @reminderErrorEvery.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatma sıklığı, başlangıç gününden büyük olamaz.'**
  String get reminderErrorEvery;

  /// No description provided for @reminderErrorTimes.
  ///
  /// In tr, this message translates to:
  /// **'En az 1, en çok 3 saat seçilebilir.'**
  String get reminderErrorTimes;

  /// No description provided for @reminderErrorBadTime.
  ///
  /// In tr, this message translates to:
  /// **'Geçersiz saat.'**
  String get reminderErrorBadTime;

  /// No description provided for @reminderErrorSameTime.
  ///
  /// In tr, this message translates to:
  /// **'Aynı saat iki kez seçilemez.'**
  String get reminderErrorSameTime;

  /// No description provided for @reminderSummary.
  ///
  /// In tr, this message translates to:
  /// **'{before} gün önce · {every} günde bir · {times}'**
  String reminderSummary(int before, int every, String times);

  /// No description provided for @reminderPreview.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme {due} ise: {days} · {times}'**
  String reminderPreview(String due, String days, String times);

  /// No description provided for @commonListAnd.
  ///
  /// In tr, this message translates to:
  /// **'{head} ve {last}'**
  String commonListAnd(String head, String last);

  /// No description provided for @notifPermissionExplanation.
  ///
  /// In tr, this message translates to:
  /// **'Payım, faturaların son ödeme gününden önce ve kira gibi tekrarlanan giderlerden bir gün önce telefonuna bildirim gönderir. Banka SMS\'lerini okuma açıksa, uygulama kapalıyken gelen banka harcamalarını da haber verir.'**
  String get notifPermissionExplanation;

  /// No description provided for @notifRemindersDenied.
  ///
  /// In tr, this message translates to:
  /// **'Bildirim izni verilmedi. Hatırlatmalar uygulama içinde görünmeye devam eder.'**
  String get notifRemindersDenied;

  /// No description provided for @notifBankDenied.
  ///
  /// In tr, this message translates to:
  /// **'Bildirim izni verilmedi; yeni banka harcamalarını uygulamayı açınca görürsün.'**
  String get notifBankDenied;

  /// No description provided for @notifBackgroundTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimlerin zamanında gelmesi için arka planda çalışmaya izin ver'**
  String get notifBackgroundTitle;

  /// No description provided for @notifPermissionOffTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bildirim izni kapalı'**
  String get notifPermissionOffTitle;

  /// No description provided for @notifPermissionOffMessage.
  ///
  /// In tr, this message translates to:
  /// **'Android bu izni artık sormuyor. Ayarlar › Bildirimler bölümünden Payım için açabilirsin.'**
  String get notifPermissionOffMessage;

  /// No description provided for @notifOpenSettings.
  ///
  /// In tr, this message translates to:
  /// **'Ayarları aç'**
  String get notifOpenSettings;

  /// No description provided for @notifAllowTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimlere izin ver'**
  String get notifAllowTitle;

  /// No description provided for @notifAllow.
  ///
  /// In tr, this message translates to:
  /// **'İzin ver'**
  String get notifAllow;

  /// No description provided for @notifTurnOn.
  ///
  /// In tr, this message translates to:
  /// **'Aç'**
  String get notifTurnOn;

  /// No description provided for @notifNotNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi değil'**
  String get notifNotNow;

  /// No description provided for @notifEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni bildirim yok'**
  String get notifEmptyTitle;

  /// No description provided for @notifEmptyMessage.
  ///
  /// In tr, this message translates to:
  /// **'Onaylar, faturalar, bütçe ve banka harcamaları burada görünür.'**
  String get notifEmptyMessage;

  /// No description provided for @notifTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get notifTitle;

  /// No description provided for @reminderSettingsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatma ayarları'**
  String get reminderSettingsTitle;

  /// No description provided for @reminderDaysBefore.
  ///
  /// In tr, this message translates to:
  /// **'Kaç gün önce'**
  String get reminderDaysBefore;

  /// No description provided for @reminderEvery.
  ///
  /// In tr, this message translates to:
  /// **'Kaç günde bir'**
  String get reminderEvery;

  /// No description provided for @reminderTimes.
  ///
  /// In tr, this message translates to:
  /// **'Saatler'**
  String get reminderTimes;

  /// No description provided for @reminderAddTime.
  ///
  /// In tr, this message translates to:
  /// **'Saat ekle'**
  String get reminderAddTime;

  /// No description provided for @reminderRemoveTime.
  ///
  /// In tr, this message translates to:
  /// **'Saati kaldır'**
  String get reminderRemoveTime;

  /// No description provided for @splashTagline.
  ///
  /// In tr, this message translates to:
  /// **'Her fişte herkesin payı belli.'**
  String get splashTagline;

  /// No description provided for @receiptSaved.
  ///
  /// In tr, this message translates to:
  /// **'Fiş kaydedildi · {count} ürün · {amount}'**
  String receiptSaved(int count, String amount);

  /// No description provided for @receiptYourShare.
  ///
  /// In tr, this message translates to:
  /// **'payın {amount}'**
  String receiptYourShare(String amount);

  /// No description provided for @reminderBillTitle.
  ///
  /// In tr, this message translates to:
  /// **'Fatura hatırlatması'**
  String get reminderBillTitle;

  /// No description provided for @reminderRecurringTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme hatırlatması'**
  String get reminderRecurringTitle;

  /// No description provided for @reminderBillToday.
  ///
  /// In tr, this message translates to:
  /// **'{title} bugün son gün — {amount}'**
  String reminderBillToday(String title, String amount);

  /// No description provided for @reminderBillInDays.
  ///
  /// In tr, this message translates to:
  /// **'{title} {days} gün sonra — {amount}'**
  String reminderBillInDays(String title, int days, String amount);

  /// No description provided for @channelReminders.
  ///
  /// In tr, this message translates to:
  /// **'Fatura hatırlatmaları'**
  String get channelReminders;

  /// No description provided for @channelRemindersInfo.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme günü ve kira hatırlatmaları'**
  String get channelRemindersInfo;

  /// No description provided for @channelBankInfo.
  ///
  /// In tr, this message translates to:
  /// **'Uygulama kapalıyken gelen banka harcamaları'**
  String get channelBankInfo;

  /// No description provided for @channelApprovals.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekleyenler'**
  String get channelApprovals;

  /// No description provided for @channelApprovalsInfo.
  ///
  /// In tr, this message translates to:
  /// **'Ev arkadaşlarının senin için eklediği kayıtlar'**
  String get channelApprovalsInfo;

  /// No description provided for @approvalsNotifyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekleyen {count} kayıt var'**
  String approvalsNotifyTitle(int count);

  /// No description provided for @approvalsNotifyBody.
  ///
  /// In tr, this message translates to:
  /// **'Ortak Ev\'de onayla ya da reddet.'**
  String get approvalsNotifyBody;

  /// No description provided for @bankNotifyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni banka harcaması'**
  String get bankNotifyTitle;

  /// No description provided for @bankNotifyBody.
  ///
  /// In tr, this message translates to:
  /// **'{merchant} {amount}'**
  String bankNotifyBody(String merchant, String amount);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
