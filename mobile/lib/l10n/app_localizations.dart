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
