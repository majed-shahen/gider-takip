// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get commonCancel => 'Vazgeç';

  @override
  String get commonSave => 'Kaydet';

  @override
  String get commonSaving => 'Kaydediliyor…';

  @override
  String get commonRetry => 'Tekrar dene';

  @override
  String get commonBack => 'Geri';

  @override
  String get commonEdit => 'Düzenle';

  @override
  String get commonAllow => 'İzin ver';

  @override
  String get commonOpenSettings => 'Ayarları aç';

  @override
  String get commonAmount => 'Tutar';

  @override
  String get commonOnlyMe => 'Sadece bana';

  @override
  String get commonSharedHouse => 'Ortak Ev';

  @override
  String get commonEmail => 'E-posta';

  @override
  String get commonEmailHint => 'ornek@mail.com';

  @override
  String get commonName => 'Ad';

  @override
  String get commonPassword => 'Şifre';

  @override
  String get commonShowPassword => 'Şifreyi göster';

  @override
  String get commonHidePassword => 'Şifreyi gizle';

  @override
  String get commonComingSoon => 'Yakında';

  @override
  String get errorNetwork =>
      'İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene.';

  @override
  String get errorLoad => 'Veriler yüklenemedi. Tekrar dene.';

  @override
  String get errorSave => 'Kaydedilemedi. Tekrar dene.';

  @override
  String get navHome => 'Ana Sayfa';

  @override
  String get navHistory => 'Geçmiş';

  @override
  String get navGroups => 'Ortak Ev';

  @override
  String get navReport => 'Rapor';

  @override
  String get navAddExpense => 'Gider ekle';

  @override
  String navPendingApprovals(int count) {
    return '$count onay bekliyor';
  }

  @override
  String sharedTotalLabel(String amount) {
    return 'Ortak · toplam $amount';
  }

  @override
  String get largeAmountTitle => 'Tutarı kontrol et';

  @override
  String largeAmountMessage(String amount) {
    return '$amount girdin. Doğru mu?';
  }

  @override
  String get largeAmountFix => 'Düzelt';

  @override
  String get ownerToggleNoGroup =>
      'Ortak gider için önce Ortak Ev sekmesinden bir gruba katıl.';

  @override
  String get homeScanReceipt => 'Fiş tara';

  @override
  String get homeBills => 'Faturalar';

  @override
  String get homeSharedHouse => 'Ortak Ev';

  @override
  String get homeRecentExpenses => 'Son harcamalar';

  @override
  String get homeSeeAll => 'Tümü';

  @override
  String get homeNoExpensesTitle => 'Henüz gider yok';

  @override
  String get homeNoExpensesMessage => '+ butonuyla ilk giderini ekle.';

  @override
  String get homeLeftThisMonth => 'Bu ay kalan';

  @override
  String get homeIncome => 'Gelir';

  @override
  String get homeExpense => 'Gider';

  @override
  String homeGreeting(String name) {
    return 'Merhaba, $name';
  }

  @override
  String get homeProfile => 'Profil';

  @override
  String get onboardingLogo => 'Payım logosu';

  @override
  String get onboardingStart => 'Başlayalım';

  @override
  String get onboardingHaveAccount => 'Zaten hesabım var';

  @override
  String onboardingPage(int page, int count) {
    return 'Sayfa $page / $count';
  }

  @override
  String get onboardingSlide1Title => 'Fişini çek, gerisini biz halledelim';

  @override
  String get onboardingSlide1Text =>
      'Harcamalarını otomatik takip et, ev arkadaşlarınla ortak bütçeyi kolayca böl.';

  @override
  String get onboardingSlide2Title => 'Maaşını gir, ne kadar kaldığını gör';

  @override
  String get onboardingSlide2Text =>
      'Aylık gelirini ve limitlerini belirle, sınırı aşmadan uyarı al.';

  @override
  String get onboardingSlide3Title => 'Ev arkadaşlarınla masrafları adil böl';

  @override
  String get onboardingSlide3Text =>
      'Faturaları ve ortak alışverişi ekle, kimin kime ne kadar borcu olduğunu anında gör.';

  @override
  String get onboardingReceiptCard => 'ŞOK Market fişi';

  @override
  String get onboardingAiRead => 'AI okudu';

  @override
  String get onboardingBread => 'Ekmek';

  @override
  String get onboardingMilk => 'Süt 1L';

  @override
  String get onboardingDetergent => 'Deterjan';

  @override
  String get onboardingTotal => 'Toplam';

  @override
  String onboardingBudgetCard(String month) {
    return '$month bütçen';
  }

  @override
  String get onboardingLeft => 'Kalan';

  @override
  String get onboardingSalary => 'Maaş';

  @override
  String get onboardingSpent => 'Harcanan';

  @override
  String get onboardingHouseCard => 'Ev · 3 kişi';

  @override
  String get onboardingSplitFairly => 'Adil bölündü';

  @override
  String get onboardingYou => 'Sen';

  @override
  String get onboardingElectricity => 'Elektrik faturası';

  @override
  String get authLoginTitle => 'Tekrar hoş geldin';

  @override
  String get authLoginSubtitle =>
      'Hesabına giriş yap ve harcamalarını takip etmeye devam et.';

  @override
  String get authForgotPassword => 'Şifremi unuttum';

  @override
  String get authSignIn => 'Giriş yap';

  @override
  String get authNoAccount => 'Hesabın yok mu?';

  @override
  String get authSignUp => 'Kayıt ol';

  @override
  String get authOr => 'veya';

  @override
  String get authGoogle => 'Google ile devam et';

  @override
  String get authRegisterTitle => 'Hesap oluştur';

  @override
  String get authRegisterSubtitle =>
      'Harcamalarını takip etmeye birkaç adımda başla.';

  @override
  String get authNameHint => 'Adın';

  @override
  String authPasswordHint(int min) {
    return 'En az $min karakter';
  }

  @override
  String get authPasswordAgain => 'Şifre (tekrar)';

  @override
  String get authHaveAccount => 'Zaten hesabın var mı?';

  @override
  String get authVerifyTitle => 'E-postanı doğrula';

  @override
  String authVerifySubtitle(String email) {
    return '$email adresine 6 haneli bir kod gönderdik. Gelmediyse spam klasörüne de bak.';
  }

  @override
  String get authVerify => 'Doğrula';

  @override
  String get authDifferentEmail => 'Farklı bir e-posta mı?';

  @override
  String get authGoBack => 'Geri dön';

  @override
  String get authNewCodeSent => 'Yeni kod gönderildi.';

  @override
  String get authCodeLabel => 'Doğrulama kodu';

  @override
  String authCodeHint(int length) {
    return '$length haneli kod';
  }

  @override
  String authResendIn(String time) {
    return 'Tekrar gönder ($time)';
  }

  @override
  String get authResendCode => 'Kodu tekrar gönder';

  @override
  String get authResetTitle => 'Şifreni sıfırla';

  @override
  String get authResetSubtitle =>
      'Hesabının e-postasını gir, sana 6 haneli bir kod gönderelim.';

  @override
  String get authSendCode => 'Kod gönder';

  @override
  String get authEnterCodeTitle => 'Kodu gir';

  @override
  String authEnterCodeSubtitle(String email) {
    return '$email kayıtlıysa 6 haneli bir kod gönderdik. Gelmediyse spam klasörüne de bak.';
  }

  @override
  String get authContinue => 'Devam et';

  @override
  String get authNewPasswordTitle => 'Yeni şifre';

  @override
  String get authNewPasswordSubtitle => 'Hesabın için yeni bir şifre belirle.';

  @override
  String get authUpdatePassword => 'Şifreyi güncelle';

  @override
  String get authNewPasswordAgain => 'Yeni şifre (tekrar)';

  @override
  String get authRememberPassword => 'Şifreni hatırladın mı?';

  @override
  String get authPasswordUpdated => 'Şifren güncellendi.';

  @override
  String get authErrorInvalidCredentials => 'E-posta veya şifre hatalı.';

  @override
  String get authErrorEmailInUse =>
      'Bu e-posta zaten kayıtlı. Giriş yapmayı dene.';

  @override
  String get authErrorWeakPassword =>
      'Şifre çok zayıf. Daha uzun ve tahmin edilmesi zor bir şifre seç.';

  @override
  String get authErrorEmailNotConfirmed => 'E-postanı henüz doğrulamadın.';

  @override
  String get authErrorInvalidCode =>
      'Kod hatalı ya da süresi dolmuş. Kontrol et veya yeni kod iste.';

  @override
  String get authErrorSamePassword => 'Yeni şifren eskisiyle aynı olamaz.';

  @override
  String get authErrorEmailNotAuthorized =>
      'Doğrulama e-postası gönderilemedi. Daha sonra tekrar dene.';

  @override
  String get authErrorTooManyRequests =>
      'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.';

  @override
  String get authErrorUnknown => 'Bir şeyler ters gitti. Tekrar dene.';

  @override
  String get validatorNameRequired => 'Ad gerekli';

  @override
  String get validatorEmailRequired => 'E-posta gerekli';

  @override
  String get validatorEmailInvalid => 'Geçerli bir e-posta adresi gir';

  @override
  String get validatorPasswordRequired => 'Şifre gerekli';

  @override
  String validatorPasswordTooShort(int min) {
    return 'Şifre en az $min karakter olmalı';
  }

  @override
  String get validatorCodeRequired => 'Kod gerekli';

  @override
  String validatorCodeInvalid(int length) {
    return '$length haneli kodu gir';
  }

  @override
  String get validatorPasswordAgain => 'Şifreyi tekrar gir';

  @override
  String get validatorPasswordsDontMatch => 'Şifreler eşleşmiyor';

  @override
  String get profileTitle => 'Profil';

  @override
  String get profileMoney => 'Para';

  @override
  String get profileAutoTracking => 'Otomatik takip';

  @override
  String get profileNotifications => 'Bildirimler';

  @override
  String get profileLanguage => 'Dil';

  @override
  String get profileData => 'Veriler';

  @override
  String get profileIncome => 'Aylık gelir (maaş)';

  @override
  String get profileBudgetLimits => 'Bütçe limitleri';

  @override
  String get profileNoLimits => 'Henüz yok';

  @override
  String profileLimitCount(int count) {
    return '$count limit';
  }

  @override
  String get profileCategories => 'Kategoriler';

  @override
  String get profileRecurringAndBills => 'Tekrarlanan giderler ve faturalar';

  @override
  String get profileBankSmsAndroidOnly =>
      'Banka SMS\'leri yalnızca Android\'de okunabilir. Banka harcamalarında \"SMS yapıştır\" her telefonda çalışır.';

  @override
  String get profileSmsPermissionOffTitle => 'SMS izni kapalı';

  @override
  String get profileSmsPermissionOffMessage =>
      'Android bu izni artık sormuyor. Ayarlar › İzinler › SMS bölümünden açabilirsin.';

  @override
  String get profileReadBankSms => 'Banka SMS\'lerini oku';

  @override
  String get profileBankPermissionExplanation =>
      'Payım banka SMS\'lerini sadece telefonunda okur. Mesajın kendisi, şifreler, kart ve hesap numaraları asla kaydedilmez; sadece tutar, iş yeri, tarih ve banka adı saklanır. Hiçbir şey sen onaylamadan harcama olarak eklenmez.';

  @override
  String get profileBankPermissionDenied =>
      'SMS izni verilmedi. Banka harcamalarında \"SMS yapıştır\" ile yine ekleyebilirsin.';

  @override
  String get profileBankReadingInfo =>
      'Sadece banka SMS\'leri okunur ve telefonunda işlenir; mesajlar sunucuya gönderilmez. Harcamalar sen onaylayınca eklenir. Yalnızca Android.';

  @override
  String get profileBankExpenses => 'Banka harcamaları';

  @override
  String profileBankPending(int count) {
    return '$count bekliyor';
  }

  @override
  String get profileBillReminders => 'Son ödeme günü hatırlat';

  @override
  String get profileBillRemindersInfo => 'Faturalardan önce bildirim al.';

  @override
  String get profilePhoneNotificationsOff => 'Telefon bildirimleri kapalı.';

  @override
  String get profileReminderSettings => 'Hatırlatma ayarları';

  @override
  String get profileSignOutQuestion => 'Çıkış yapılsın mı?';

  @override
  String get profileSignOutMessage => 'Tekrar giriş yaparak devam edebilirsin.';

  @override
  String get profileSignOut => 'Çıkış yap';

  @override
  String get profileLanguageSaveFailed =>
      'Dil profiline kaydedilemedi; bu telefonda yine de kullanılıyor.';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';

  @override
  String get profileIncomeSheetTitle => 'Aylık gelir';

  @override
  String get profileIncomeSheetInfo =>
      'Ana sayfadaki \"Bu ay kalan\" bu tutara göre hesaplanır.';

  @override
  String get profileEditNameTitle => 'Adını düzenle';

  @override
  String get resetConfirmWord => 'SIFIRLA';

  @override
  String get resetDone => 'Verilerin sıfırlandı';

  @override
  String get resetPersonalExplanation =>
      'Silinecek: kişisel harcamaların, faturaların, tekrarlanan giderlerin, bütçe limitlerin, aylık gelirin ve fişlerin (fotoğraflarıyla).\n\nKalacak: hesabın, adın, grupların ve ortak harcamalar. Ortak ürünlü fişlerin yalnızca ortak kısmı kalır.';

  @override
  String get resetAreYouSure => 'Emin misin?';

  @override
  String get resetAction => 'Sıfırla';

  @override
  String get resetResetting => 'Sıfırlanıyor…';

  @override
  String get resetPersonal => 'Harcamalarımı sıfırla';

  @override
  String get resetEverything => 'Her şeyi sıfırla';

  @override
  String get resetEverythingExplanation =>
      'Bu geri alınamaz. Kişisel harcamaların, faturaların, tekrarlanan giderlerin, bütçe limitlerin, aylık gelirin ve fişlerin silinir; ayrıca tüm gruplarından ayrılırsın.\n\nGrup kurucusuysan kuruculuk en eski üyeye geçer; son üyeysen grup kapanır. Geçmiş ortak harcamalar diğer üyelerde kalır, adın \"ayrıldı\" olarak görünür.\n\nHesabın ve adın kalır.';

  @override
  String resetTypeToConfirm(String word) {
    return 'Onaylamak için $word yaz';
  }

  @override
  String resetSettleFirst(String group) {
    return 'Önce $group grubunda hesaplaş';
  }

  @override
  String resetPendingApprovalsFirst(String group) {
    return '$group grubunda onay bekleyen kayıtlar var. Önce onları tamamla.';
  }
}
