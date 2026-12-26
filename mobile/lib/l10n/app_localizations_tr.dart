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

  @override
  String get categoryMarket => 'Market';

  @override
  String get categoryYemeIcme => 'Yeme İçme';

  @override
  String get categoryUlasim => 'Ulaşım';

  @override
  String get categoryTemizlik => 'Temizlik';

  @override
  String get categoryEglence => 'Eğlence';

  @override
  String get categoryFatura => 'Fatura';

  @override
  String get categoryKira => 'Kira';

  @override
  String get categoryKisiselBakim => 'Kişisel bakım';

  @override
  String get categorySebzeMeyve => 'Sebze Meyve';

  @override
  String get categoryDiger => 'Diğer';

  @override
  String get billTypeElektrik => 'Elektrik';

  @override
  String get billTypeSu => 'Su';

  @override
  String get billTypeDogalgaz => 'Doğal gaz';

  @override
  String get billTypeInternet => 'İnternet';

  @override
  String get billTypeTelefon => 'Telefon';

  @override
  String get billTypeDiger => 'Diğer';

  @override
  String get sourceReceipt => 'Fişten okundu';

  @override
  String get sourceBank => 'Banka SMS\'i';

  @override
  String get sourceManual => 'Elle eklendi';

  @override
  String get sourceReceiptShort => 'Fiş';

  @override
  String get sourceBankShort => 'Banka';

  @override
  String get sourceManualShort => 'Elle';

  @override
  String pastMonthTitle(String noun, String day) {
    return 'Bu $noun $day tarihli.';
  }

  @override
  String get pastMonthOtherYear => 'O tarihe kaydet';

  @override
  String pastMonthSaveTo(String month, String suffix) {
    return '$month\'$suffix kaydet';
  }

  @override
  String get pastMonthChangeDate => 'Tarihi değiştir';

  @override
  String get pastMonthThisMonth => 'Bu aya kaydet';

  @override
  String get pastMonthNounReceipt => 'fiş';

  @override
  String get pastMonthNounExpense => 'harcama';

  @override
  String get expenseBillInfo =>
      'Faturalar\'dan \"Geri al\" ile geri alabilirsin.';

  @override
  String get expenseRecurringInfo =>
      'Tekrarlanan gider. Durdurmak için Faturalar › Tekrarlanan giderler.';

  @override
  String get historyFilterAll => 'Tümü';

  @override
  String get historyFilterShared => 'Ortak';

  @override
  String get dayToday => 'Bugün';

  @override
  String get dayYesterday => 'Dün';

  @override
  String get groupNotMember => 'Artık bu grubun üyesi değilsin.';

  @override
  String get expenseUpdated => 'Gider güncellendi';

  @override
  String get expenseNotFound => 'Bu gider bulunamadı.';

  @override
  String get commonClose => 'Kapat';

  @override
  String get expenseEditTitle => 'Gideri düzenle';

  @override
  String get commonCategory => 'Kategori';

  @override
  String get commonDate => 'Tarih';

  @override
  String get expenseTitleLabel => 'Başlık';

  @override
  String get commonNote => 'Not';

  @override
  String get commonOptional => 'İsteğe bağlı';

  @override
  String get commonWhoseIsIt => 'Kime ait?';

  @override
  String get groupsLoadFailed => 'Gruplar yüklenemedi.';

  @override
  String get splitEqual => 'Eşit böl';

  @override
  String get splitCustom => 'Kişiye özel';

  @override
  String get splitPickPeople => 'Kimler için olduğunu seç.';

  @override
  String get splitOnlyYou => 'Sadece sen seçildin: bu senin giderin.';

  @override
  String splitHead(String group, int count) {
    return '$group · $count kişi';
  }

  @override
  String splitEqualPreview(String head) {
    return '$head · eşit bölünür';
  }

  @override
  String splitHeadYourShare(String head, String amount) {
    return '$head · senin payın $amount';
  }

  @override
  String splitPerPerson(String head, String amount) {
    return '$head · kişi başı $amount';
  }

  @override
  String splitYouAndOthers(String head, String mine, String others) {
    return '$head · senin payın $mine, diğerleri $others';
  }

  @override
  String get deleteSharedTitle => 'Ortak gider silinsin mi?';

  @override
  String get deleteSharedMessage => 'Grup bakiyeleri değişecek.';

  @override
  String get deleteExpenseTitle => 'Gider silinsin mi?';

  @override
  String get deleteOwnSideMessage =>
      'Sadece senin kısmın silinir; ortak kısım grupta kalır.';

  @override
  String get deleteReceiptTitle => 'Fiş silinsin mi?';

  @override
  String get deleteReceiptMessage => 'Fiş, ürünleri ve fotoğrafı silinir.';

  @override
  String deleteNamedMessage(String title) {
    return '\"$title\" silinecek.';
  }

  @override
  String get deleteOnlyPayer => 'Sadece ödeyen silebilir.';

  @override
  String get deleteGone => 'Bu gider artık yok.';

  @override
  String get deleteFailed => 'Silinemedi. Tekrar dene.';

  @override
  String get commonDelete => 'Sil';

  @override
  String get deleted => 'Silindi';

  @override
  String get commonUndo => 'Geri al';

  @override
  String historyMonthLabel(String month) {
    return '$month: ';
  }

  @override
  String get historySearchHint => 'Mağaza veya ürün ara';

  @override
  String get historySharedSuffix => ' · Ortak';

  @override
  String get historyNoResults => 'Sonuç bulunamadı';

  @override
  String get historyNoResultsHint => 'Farklı bir arama veya filtre dene.';

  @override
  String get entryManual => 'Elle gir';

  @override
  String get entryBill => 'Fatura';

  @override
  String expenseYourShare(String amount) {
    return 'Payın $amount';
  }

  @override
  String get expenseSourceLabel => 'Kaynak';

  @override
  String get commonGroup => 'Grup';

  @override
  String budgetLeft(String amount) {
    return '$amount kaldı';
  }

  @override
  String budgetLeftCareful(String amount) {
    return '$amount kaldı · dikkat';
  }

  @override
  String budgetOver(String amount) {
    return '$amount aşıldı';
  }

  @override
  String get budgetLastDay => 'Bugün ayın son günü.';

  @override
  String budgetDaysLeft(int days) {
    return 'Ay bitimine $days gün var.';
  }

  @override
  String budgetAlertMessage(int percent, String suffixed, String days) {
    return ' limitinin %$suffixed kullandın. $days';
  }

  @override
  String budgetLimitOver(String name, String amount) {
    return '$name limiti $amount aşıldı';
  }

  @override
  String budgetLimitUsed(String name, int percent, String suffixed) {
    return '$name limitinin %$suffixed kullanıldı';
  }

  @override
  String get budgetCategoryTaken => 'Bir kategori zaten başka bir limitte.';

  @override
  String get budgetEmptyTitle => 'Henüz limit yok';

  @override
  String get budgetEmptyMessage =>
      'Bir kategori için aylık limit belirle, yaklaştığında seni uyaralım.';

  @override
  String budgetOfLimit(String limit) {
    return ' / $limit';
  }

  @override
  String get budgetAddLimit => '+ Yeni limit ekle';

  @override
  String budgetLimitTitle(String name) {
    return '$name limiti';
  }

  @override
  String get budgetNewLimit => 'Yeni limit';

  @override
  String get categoryNewShort => '+ Yeni';

  @override
  String get budgetNameOptional => 'Ad (isteğe bağlı)';

  @override
  String get budgetNameHint => 'Örn. Mutfak';

  @override
  String get budgetDeleteLimit => 'Limiti sil';

  @override
  String budgetCategoryInOther(String category, String limit) {
    return '$category zaten \"$limit\" limitinde';
  }

  @override
  String get budgetEnable => 'Aç';

  @override
  String get categoryNameTaken => 'Bu isimde bir kategori zaten var.';

  @override
  String get categoryMine => 'Benim kategorilerim';

  @override
  String get categoryNew => '+ Yeni kategori';

  @override
  String get categoryBuiltIn => 'Hazır kategoriler';

  @override
  String get categoryCannotChange => 'Değiştirilemez';

  @override
  String get categoryNoneYet => 'Henüz kendi kategorin yok.';

  @override
  String categoryDeleteQuestion(String name) {
    return '\"$name\" silinsin mi?';
  }

  @override
  String get categoryNoExpenses => 'Bu kategoride gider yok.';

  @override
  String categoryMoveToOther(int count) {
    return 'Bu kategorideki $count gider \"Diğer\" kategorisine taşınacak.';
  }

  @override
  String get categoryDeleted => 'Kategori silindi';

  @override
  String get categoryNameRequired => 'Bir ad yaz.';

  @override
  String categoryNameTooLong(int max) {
    return 'En fazla $max karakter.';
  }

  @override
  String get categoryNewTitle => 'Yeni kategori';

  @override
  String get categoryEditTitle => 'Kategoriyi düzenle';

  @override
  String get categoryNameHint => 'Örn. Kırtasiye';

  @override
  String get categoryIcon => 'Simge';

  @override
  String get categoryColor => 'Renk';

  @override
  String get groupPendingApprovals =>
      'Onay bekleyen kayıtlar var. Önce onları tamamla.';

  @override
  String get groupSettleBeforeLeaving =>
      'Önce hesaplaş: ayrılmak için bakiyen ₺0 olmalı.';

  @override
  String get groupErrorInvalidCode =>
      'Bu kodla açık bir grup bulunamadı. Kodu kontrol et.';

  @override
  String get groupErrorNameRequired => 'Grup adını yaz.';

  @override
  String get groupErrorSignedOut => 'Oturumun sona erdi. Tekrar giriş yap.';

  @override
  String get groupErrorNotMember => 'Bu kişi artık grubun üyesi değil.';

  @override
  String get groupErrorOnlyOwnerRemoves =>
      'Üyeleri yalnızca grup kurucusu çıkarabilir.';

  @override
  String get groupErrorOnlyPayerUndoes =>
      'Bu faturayı yalnızca ödeyen geri alabilir.';

  @override
  String get groupErrorNotCreditor =>
      'Bu satırı yalnızca alacaklı olan işaretleyebilir.';

  @override
  String get groupErrorLinePaid => 'Ödenmiş satır değiştirilemez.';

  @override
  String get groupErrorNotEntryCreator =>
      'Bu satırı yalnızca ekleyen değiştirebilir.';

  @override
  String get groupErrorLineNotApproved =>
      'Onaylanmamış satır ödendi işaretlenemez.';

  @override
  String get groupErrorNothingToApprove => 'Bu kayıt artık onay beklemiyor.';

  @override
  String get groupErrorNothingToResubmit => 'Bu kayıt zaten onay bekliyor.';

  @override
  String get groupErrorEntryNotFound => 'Bu kayıt artık yok.';

  @override
  String get groupErrorReasonTooLong => 'Neden en fazla 200 karakter olabilir.';

  @override
  String get groupErrorOnlyOwnerRecurring =>
      'Ortak tekrarlanan gideri yalnızca grup kurucusu değiştirebilir; ödeyen de grupta olmalı.';

  @override
  String get ledgerPayment => 'Ödeme';

  @override
  String get ledgerManualLine => 'Elle eklenen satır';

  @override
  String ledgerSharedPart(String label) {
    return '$label · ortak';
  }

  @override
  String ledgerWithDetail(String label, String detail) {
    return '$label ($detail)';
  }

  @override
  String get groupsSubtitle => 'Ev ve yurt arkadaşlarınla masrafları böl.';

  @override
  String get groupsEmptyTitle => 'Henüz bir grubun yok';

  @override
  String get groupsEmptyMessage =>
      'Ev arkadaşlarınla bir grup kur ya da davet koduyla katıl.';

  @override
  String get groupsYours => 'Grupların';

  @override
  String get groupCreate => 'Grup oluştur';

  @override
  String get groupJoinWithCode => 'Kodla katıl';

  @override
  String groupJoined(String name) {
    return '$name grubuna katıldın';
  }

  @override
  String groupAlreadyIn(String name) {
    return 'Zaten $name grubundasın';
  }

  @override
  String get groupOwesYou => 'Sana borçlu';

  @override
  String get groupYouOwe => 'Senin borcun';

  @override
  String get groupNotFound => 'Grup bulunamadı';

  @override
  String get groupNotMemberYou => 'Bu grubun üyesi değilsin.';

  @override
  String get groupInvite => 'Üye davet et';

  @override
  String get groupInviteInfo =>
      'Ev arkadaşların bu kodla \"Kodla katıl\" diyerek gruba girebilir.';

  @override
  String get groupAddSharedExpense => 'Ortak gider ekle';

  @override
  String get groupSettlement => 'Hesaplaşma';

  @override
  String get groupWhoPaidWhat => 'Kim ne kadar ödedi?';

  @override
  String get groupMembers => 'Üyeler';

  @override
  String get groupLeave => 'Gruptan ayrıl';

  @override
  String get groupLeaveLastMember =>
      'Son üye sensin: grup kapanır ve kimse katılamaz.';

  @override
  String groupLeaveOwnerPasses(String name) {
    return 'Grup kuruculuğu $name adlı üyeye geçer.';
  }

  @override
  String get groupLeaveNeedCode => 'Tekrar katılmak için davet kodu gerekir.';

  @override
  String groupLeaveQuestion(String name) {
    return '$name grubundan ayrılınsın mı?';
  }

  @override
  String get groupLeaveAction => 'Ayrıl';

  @override
  String groupLeft(String name) {
    return '$name grubundan ayrıldın';
  }

  @override
  String get groupTotalOwedToYou => 'Toplamda sana borçlular';

  @override
  String get groupTotalYouOwe => 'Toplamda borcun';

  @override
  String get groupAllSquare => 'Hesaplar denk';

  @override
  String groupMonthShared(String month, String total, String share) {
    return '$month ortak harcama: $total · senin payın $share';
  }

  @override
  String get groupNoOtherMembers => 'Henüz başka üye yok.';

  @override
  String memberYou(String name) {
    return '$name (sen)';
  }

  @override
  String groupMemberMonthShare(String amount) {
    return 'Bu ay payı $amount';
  }

  @override
  String get groupOwner => 'Kurucu';

  @override
  String groupRemoveMember(String name) {
    return '$name adlı üyeyi çıkar';
  }

  @override
  String groupRemoveQuestion(String name) {
    return '$name gruptan çıkarılsın mı?';
  }

  @override
  String get groupRemoveInfo =>
      'Bakiyesi grupta kalır ve hesaplaşmada görünmeye devam eder.';

  @override
  String get groupRemoveAction => 'Çıkar';

  @override
  String groupRemoved(String name) {
    return '$name gruptan çıkarıldı';
  }

  @override
  String memberLeft(String name) {
    return '$name (ayrıldı)';
  }

  @override
  String get memberFormer => 'Ayrılan üye';

  @override
  String get ledgerTitle => 'Hesap defteri';

  @override
  String ledgerWith(String name) {
    return '$name ile hesap';
  }

  @override
  String get ledgerAddLine => 'Satır ekle';

  @override
  String get ledgerEmptyTitle => 'Henüz satır yok';

  @override
  String get ledgerEmptyMessage =>
      'Ortak giderler ve eklediğin satırlar burada görünür.';

  @override
  String get commonYou => 'Sen';

  @override
  String get ledgerPayer => 'Ödeyen';

  @override
  String get ledgerStatus => 'Durum';

  @override
  String get ledgerPaid => 'Ödendi';

  @override
  String get ledgerYouPaid => 'Sen ödedin';

  @override
  String ledgerOtherPaid(String name) {
    return '$name ödedi';
  }

  @override
  String get approvalPending => 'Onay bekliyor';

  @override
  String get approvalRejected => 'Reddedildi';

  @override
  String approvalRejectedReason(String reason) {
    return 'Reddedildi · $reason';
  }

  @override
  String get ledgerMarkAfterApproval => 'Onaydan sonra işaretlenebilir';

  @override
  String get ledgerMarkUnpaid => 'Ödenmedi olarak işaretle';

  @override
  String get ledgerMarkPaid => 'Ödendi olarak işaretle';

  @override
  String get approvalsWaiting => 'Onay bekleyenler';

  @override
  String get approvalsRejected => 'Reddedilenler';

  @override
  String get approvalsSomeMember => 'Bir üye';

  @override
  String approvalNameAmount(String name, String amount) {
    return '$name: $amount';
  }

  @override
  String approvalYouPaid(String amount) {
    return 'Ödeyen sen · $amount';
  }

  @override
  String approvalYouOwe(String amount) {
    return 'Borcun $amount';
  }

  @override
  String approvalOwesYou(String amount) {
    return 'Sana borçlu $amount';
  }

  @override
  String approvalRejectedBy(String name, String label) {
    return '$name reddetti · $label';
  }

  @override
  String approvalAddedBy(String name, String label) {
    return '$name ekledi · $label';
  }

  @override
  String approvalReason(String reason) {
    return 'Neden: $reason';
  }

  @override
  String get approvalReject => 'Reddet';

  @override
  String get approvalApprove => 'Onayla';

  @override
  String get approvalEditInLedger => 'Defterde düzenle';

  @override
  String get billUndoPayment => 'Ödemeyi geri al';

  @override
  String get approvalResend => 'Tekrar gönder';

  @override
  String get approvalRejectInfo => 'Ekleyen kişi nedenini görür.';

  @override
  String get approvalReasonLabel => 'Neden (isteğe bağlı)';

  @override
  String get approvalReasonHint => 'Örn. tutar yanlış';

  @override
  String get groupCreateInfo =>
      'Ev veya yurt odası için bir grup kur, arkadaşlarını davet et.';

  @override
  String get groupNameLabel => 'Grup adı';

  @override
  String get groupNameHint => 'Örn. Kuzeykent Evi';

  @override
  String get groupCreating => 'Oluşturuluyor…';

  @override
  String get groupCreateAction => 'Oluştur';

  @override
  String groupReady(String name) {
    return '$name hazır';
  }

  @override
  String get commonOk => 'Tamam';

  @override
  String groupCardLine(int count, String month, String total) {
    return '$count kişi · $month: $total';
  }

  @override
  String get groupSquare => 'Denk';

  @override
  String get groupWhich => 'Hangi grup?';

  @override
  String get inviteCopied => 'Kod kopyalandı';

  @override
  String get inviteCode => 'Davet kodu';

  @override
  String get inviteCopy => 'Kopyala';

  @override
  String get inviteShare => 'Paylaş';

  @override
  String get groupJoinInfo =>
      'Ev arkadaşından aldığın 6 haneli davet kodunu yaz.';

  @override
  String get groupJoining => 'Katılınıyor…';

  @override
  String get groupJoinAction => 'Katıl';

  @override
  String get ledgerTheyOweMe => 'O bana borçlu';

  @override
  String get ledgerIOweThem => 'Ben ona borçluyum';

  @override
  String get ledgerDeleteQuestion => 'Satır silinsin mi?';

  @override
  String get ledgerDeleteInfo => 'Bu satır iki tarafın defterinden de silinir.';

  @override
  String get ledgerEditLine => 'Satırı düzenle';

  @override
  String get ledgerNoteHint => 'Ne için?';

  @override
  String get commonChange => 'Değiştir';

  @override
  String get ledgerDeleteLine => 'Satırı sil';

  @override
  String ledgerYouAreOwed(String amount) {
    return 'Alacağın $amount';
  }

  @override
  String get ledgerClosed => 'Hesap kapandı';

  @override
  String get memberPickerTitle => 'Kimin için?';

  @override
  String get memberPickerInfo => 'Seçilenler arasında eşit bölünür.';

  @override
  String get payerWho => 'Kim ödüyor?';

  @override
  String get payerYou => 'Sen ödersin';

  @override
  String payerName(String name) {
    return '$name öder';
  }

  @override
  String get payerLeft => 'Ödeyen gruptan ayrıldı';

  @override
  String inviteShareText(String name, String code) {
    return 'Payım\'da $name grubuna katıl. Davet kodu: $code';
  }

  @override
  String get dueOverdue => 'Gecikti';

  @override
  String get dueToday => 'Bugün son gün';

  @override
  String dueDaysLeft(int days) {
    return '$days gün kaldı';
  }

  @override
  String recurringReminder(String title, String amount) {
    return '$title yarın — $amount';
  }

  @override
  String recurringReminderGroup(String text, String group) {
    return '$text ($group)';
  }

  @override
  String paidBillTitle(String type) {
    return '$type faturası';
  }

  @override
  String dayOfMonthLabel(String day) {
    return 'Her ayın $day';
  }

  @override
  String get dayOfMonthQuestion => 'Her ayın kaçında?';

  @override
  String get profileRecurringExpenses => 'Tekrarlanan giderler';

  @override
  String get billsNoRecurring => 'Tekrarlanan gider yok';

  @override
  String get billsNone => 'Henüz fatura yok';

  @override
  String get billsAdd => 'Fatura ekle';

  @override
  String billsRecurringOwnerLine(String day, String owner) {
    return '$day · $owner';
  }

  @override
  String billsDue(String date) {
    return 'Son ödeme $date';
  }

  @override
  String billsTitleCompany(String type, String company) {
    return '$type · $company';
  }

  @override
  String billsGroupLine(String due, String group) {
    return '$due · Ortak · $group';
  }

  @override
  String get billsForMe => 'Bana';

  @override
  String get billsFixedThisMonth => 'Bu ay sabit giderler';

  @override
  String get billsPending => 'Bekleyen';

  @override
  String get billOnlyOwnerRecurring =>
      'Ortak tekrarlanan gideri yalnızca grup kurucusu ekleyebilir.';

  @override
  String get billAddNew => 'Yeni ekle';

  @override
  String get billRecurringExpense => 'Tekrarlanan gider';

  @override
  String get billTitleHint => 'Örn. Ev kirası';

  @override
  String get billDueDate => 'Son ödeme tarihi';

  @override
  String billSplitWhenPaid(String group, int count) {
    return '$group · $count kişi · ödendiğinde eşit bölünür';
  }

  @override
  String billSplitPayer(String group, int count, String payer) {
    return '$group · $count kişi · $payer, eşit bölünür';
  }

  @override
  String get billType => 'Tür';

  @override
  String billPaidSnack(String type) {
    return '$type ödendi';
  }

  @override
  String billSplitYourShare(String group, int count, String share) {
    return '$group · $count kişiye bölünür · payın $share';
  }

  @override
  String billsDueOn(String date) {
    return 'Son ödeme $date';
  }

  @override
  String get recurringOnlyOwner => 'Yalnızca grup kurucusu değiştirebilir.';

  @override
  String recurringStopQuestion(String title) {
    return '$title durdurulsun mu?';
  }

  @override
  String get recurringStopInfo =>
      'Artık her ay kaydedilmez. Bu ay kaydedilen gider kalır.';

  @override
  String get recurringStop => 'Durdur';

  @override
  String recurringDayGroup(String day, String group) {
    return '$day · $group';
  }

  @override
  String recurringPayerLeft(String label) {
    return '$label · kurucu yeni bir ödeyen seçmeli';
  }

  @override
  String recurringSplit(String payer, int count, String share) {
    return '$payer · $count kişiye bölünür · payın $share';
  }

  @override
  String get billUndoQuestion => 'Ödemeyi geri al?';

  @override
  String get billUndoInfo =>
      'Ortak gider silinir, fatura yeniden ödenmedi olarak görünür.';

  @override
  String get billUndone => 'Ödeme geri alındı';

  @override
  String get billNeedAmount => 'Ödenecek tutarı gir.';

  @override
  String get billNeedDueDate => 'Son ödeme tarihini seç.';

  @override
  String get receiptNeedMerchant => 'Mağaza adını yaz.';

  @override
  String get receiptNeedItem => 'En az bir ürün olmalı.';

  @override
  String get receiptFixUnpriced => 'Fiyatı okunamayan ürünü düzelt ya da sil.';

  @override
  String get receiptZeroTotal => 'Toplam ₺0 olamaz.';

  @override
  String receiptItemsTotalDiscounted(String amount) {
    return 'Ürünlerin toplamı (indirimle) $amount';
  }

  @override
  String receiptItemsTotal(String amount) {
    return 'Ürünlerin toplamı $amount';
  }

  @override
  String receiptMismatch(String read, String printed, String difference) {
    return '$read, fişteki toplam $printed. $difference fark var. Eksik ya da yanlış okunan ürünü düzelt.';
  }

  @override
  String get scanErrorDailyLimit =>
      'Bugünkü tarama hakkın doldu. Yarın tekrar dene ya da gideri elle gir.';

  @override
  String get scanErrorTooLarge => 'Fotoğraf çok büyük (en fazla 5 MB).';

  @override
  String get scanErrorUnsupported =>
      'Bu fotoğraf biçimi desteklenmiyor. JPG ya da PNG seç.';

  @override
  String get scanErrorFailed => 'Fiş okunamadı, tekrar dene.';

  @override
  String get scanErrorSignedOut => 'Oturumun sona erdi. Tekrar giriş yap.';

  @override
  String get cameraNoPermission =>
      'Kamera izni yok. Ayarlar › Uygulamalar › Payım › İzinler\'den aç.';

  @override
  String get cameraNotFound =>
      'Kamera bulunamadı. Galeriden fotoğraf seçebilirsin.';

  @override
  String get cameraFailed =>
      'Kamera açılamadı. Galeriden fotoğraf seçebilirsin.';

  @override
  String get scanNotReceipt => 'Bu bir fiş ya da fatura gibi görünmüyor.';

  @override
  String get scanUnreadable =>
      'Okunamadı. Fişi ya da faturayı düz tut, ışığı artır ve tekrar çek.';

  @override
  String get billPickGroup => 'Ortak fatura için bir grup seç.';

  @override
  String get scanUnsavedTitle => 'Değişiklikler kaydedilmedi';

  @override
  String get scanUnsavedMessage => 'Çıkarsan yaptığın düzeltmeler silinir.';

  @override
  String get scanLeave => 'Çık';

  @override
  String get billDuplicateTitle => 'Bu fatura zaten kayıtlı';

  @override
  String billDuplicateMessage(String summary) {
    return '$summary Faturalar\'da var. Yine de kaydedilsin mi?';
  }

  @override
  String get billSaveAnyway => 'Yine de kaydet';

  @override
  String billSavedSnack(String type, String amount) {
    return 'Fatura kaydedildi · $type · $amount';
  }

  @override
  String get scanSwitchToReceipt => 'Fiş mi? Fiş olarak kontrol et';

  @override
  String get billCompany => 'Şirket';

  @override
  String get billCompanyHint => 'Örn. CK Enerji';

  @override
  String get billCheckTitle => 'Faturayı kontrol et';

  @override
  String get billPhoto => 'Faturanın fotoğrafı';

  @override
  String get commonPickDate => 'Tarih seç';

  @override
  String get billPeriod => 'Dönem';

  @override
  String get commonPrevMonth => 'Önceki ay';

  @override
  String get commonNotChosen => 'Seçilmedi';

  @override
  String get commonNextMonth => 'Sonraki ay';

  @override
  String get billDueMissing =>
      'Son ödeme tarihi okunamadı. Kaydetmeden önce tarihi seç.';

  @override
  String get billAmountMissing => 'Ödenecek tutar okunamadı. Tutarı gir.';

  @override
  String get billAiRead => 'AI faturayı okudu. Kontrol edip düzelt.';

  @override
  String get receiptMe => 'Ben';

  @override
  String get receiptGroupNeeded => 'Ortak ürünler için bir grup gerekli.';

  @override
  String get receiptPickGroup => 'Ortak ürünler için bir grup seç.';

  @override
  String get receiptGroupFirst => 'Önce grubu seç, sonra kişileri.';

  @override
  String get groupsLoading => 'Gruplar yükleniyor…';

  @override
  String get receiptNotMember => 'Artık bu grubun üyesi değilsin.';

  @override
  String get receiptPayerNotMember => 'Ödeyen artık bu grubun üyesi değil.';

  @override
  String get scanSwitchToBill => 'Fatura mı? Fatura olarak kontrol et';

  @override
  String get receiptItemHeader => 'Ürün';

  @override
  String get receiptSaveAndSplit => 'Kaydet ve böl';

  @override
  String get receiptCheckTitle => 'Fişi kontrol et';

  @override
  String receiptPayerPaid(String name) {
    return '$name (ödedi)';
  }

  @override
  String receiptPeopleCount(int count) {
    return '$count kişi';
  }

  @override
  String receiptGroupTotalShare(String group, int count, String share) {
    return '$group · $count kişi · toplam payın $share';
  }

  @override
  String get receiptSharedLabel => 'Ortak kısım adı (isteğe bağlı)';

  @override
  String get receiptSharedLabelHint => 'Örn. akşam yemeği';

  @override
  String get receiptAddItem => 'Ürün ekle';

  @override
  String receiptItemCount(int count) {
    return '$count ürün';
  }

  @override
  String get receiptEditInfo => 'Mağaza ve tarihi düzenle';

  @override
  String receiptDateMissingLine(String today, String count) {
    return 'Tarih okunamadı · bugün ($today) kullanılacak · $count';
  }

  @override
  String get receiptYearFixed => 'Yıl düzeltildi (fişte geçen yıl okunmuştu)';

  @override
  String get receiptTotalMissing =>
      'Fişteki toplam okunamadı. Ürünleri kontrol et.';

  @override
  String get receiptAiRead =>
      'AI ürünleri okudu ve kategorilere ayırdı. Kontrol edip düzelt.';

  @override
  String get receiptPriceMissing => 'Fiyat okunamadı';

  @override
  String get receiptQuantityMismatch => 'Miktar ile fiyat tutmuyor';

  @override
  String get receiptMyShare => 'Benim payım';

  @override
  String get receiptMember => 'Üye';

  @override
  String get receiptItems => 'Ürünler';

  @override
  String get receiptDiscount => 'Fiş indirimi';

  @override
  String get receiptPhoto => 'Fişin fotoğrafı';

  @override
  String get receiptBudgetImpact => 'Bütçene etkisi';

  @override
  String get scanTakeFailed => 'Fotoğraf çekilemedi. Tekrar dene.';

  @override
  String get scanPickFailed => 'Fotoğraf seçilemedi. Tekrar dene.';

  @override
  String get scanTitle => 'Fiş tara';

  @override
  String get scanFlashOff => 'Flaşı kapat';

  @override
  String get scanFlashOn => 'Flaşı aç';

  @override
  String get scanReading => 'Fiş okunuyor…';

  @override
  String get scanHint => 'Fişi çerçevenin içine al. Tüm satırlar görünsün.';

  @override
  String get scanGallery => 'Galeriden seç';

  @override
  String get scanShutter => 'Fotoğraf çek';

  @override
  String get receiptPeoplePick => 'Kişi…';

  @override
  String get receiptPayerPrefix => 'Ödeyen: ';

  @override
  String get receiptPickPayer => 'Ödeyeni seç';

  @override
  String get receiptWhoPaid => 'Kim ödedi?';

  @override
  String get receiptInfoTitle => 'Fiş bilgileri';

  @override
  String get receiptShop => 'Mağaza';

  @override
  String get receiptShopHint => 'Örn. ŞOK Market';

  @override
  String get receiptNoDateHint => 'Fişte tarih yok: bugün kaydedilir';

  @override
  String get receiptEditItem => 'Ürünü düzenle';

  @override
  String get receiptItemName => 'Ürün adı';

  @override
  String get receiptItemNameHint => 'Örn. Süt 1L';

  @override
  String receiptOnPaper(String name) {
    return 'Fişte: $name';
  }

  @override
  String get receiptDeleteItem => 'Ürünü sil';

  @override
  String get receiptPinchHint => 'Yakınlaştırmak için iki parmakla aç';

  @override
  String get bankMerged => 'Birleştirildi · iki kez sayılmayacak';

  @override
  String bankSaved(String category, String amount) {
    return 'Harcama kaydedildi · $category · $amount';
  }

  @override
  String get bankIgnored => 'Yok sayıldı';

  @override
  String get bankPasteSms => 'SMS yapıştır';

  @override
  String get bankEmptyTitle => 'Yeni banka harcaması yok';

  @override
  String get bankEmptyMessage =>
      'Banka SMS\'lerindeki harcamalar burada görünür; kaydetmeden önce sen onaylarsın.';

  @override
  String get bankTitle => 'Banka harcamaları';

  @override
  String get bankSmsUnsupported =>
      'Bu telefonda SMS okunamıyor. Banka mesajını \"SMS yapıştır\" ile ekleyebilirsin.';

  @override
  String get bankReadingOff =>
      'Banka SMS\'lerini okuma kapalı. Profil\'den açabilir ya da SMS yapıştırabilirsin.';

  @override
  String get bankNoSmsPermission =>
      'SMS izni yok. Profil\'den tekrar açabilir ya da SMS yapıştırabilirsin.';

  @override
  String bankPendingCount(int count) {
    return '$count banka harcaması onay bekliyor';
  }

  @override
  String bankSuggested(String category) {
    return 'Önerilen: $category';
  }

  @override
  String get bankIgnore => 'Yok say';

  @override
  String get bankOnlineCode => 'Online ödeme (onay kodu)';

  @override
  String get bankOnlineCodeInfo =>
      'Ödeme tamamlanmamış olabilir; kesinleştiyse kaydet.';

  @override
  String bankExistingItems(String title, int count) {
    return '$title · $count ürün';
  }

  @override
  String get bankDuplicateTitle => 'Bu harcama zaten kayıtlı olabilir';

  @override
  String get bankDuplicateInfo =>
      'Banka mesajındaki tutar, aynı gün kaydettiğin bir harcamayla eşleşiyor. Aynı harcama mı? Tek kayıt olarak birleştirebilirsin.';

  @override
  String get bankLabel => 'Banka';

  @override
  String get bankMatches => 'Tutar ve gün eşleşiyor';

  @override
  String get bankMerge => 'Aynı harcama, birleştir';

  @override
  String get bankSeparate => 'Farklı harcama, ayrı ekle';

  @override
  String get bankPasteInfo =>
      'Banka mesajını buraya yapıştır. Mesaj sadece telefonunda okunur ve saklanmaz; şifreler ve numaralar alınmaz.';

  @override
  String get bankPasteHint => 'Banka SMS metni';

  @override
  String get bankReading => 'Okunuyor…';

  @override
  String get bankRead => 'Oku';

  @override
  String get bankPickGroup => 'Ortak harcama için bir grup seç.';

  @override
  String bankSplitEqual(String group, int count) {
    return '$group · $count kişi · eşit bölünür';
  }

  @override
  String get bankPasteAdded => 'Harcama bulundu ve listeye eklendi';

  @override
  String get bankPasteKnown => 'Bu mesaj zaten işlendi.';

  @override
  String get bankPasteTransfer =>
      'Havale/EFT ve gelen para mesajları şimdilik eklenmiyor.';

  @override
  String get bankPasteNoPurchase => 'Bu mesajda bir harcama bulunamadı.';

  @override
  String get reportErrorDailyLimit =>
      'Bugün en fazla 3 rapor oluşturabilirsin. Yarın tekrar dene.';

  @override
  String get reportErrorNoData =>
      'Bu ay harcama olmadığı için rapor oluşturulamaz.';

  @override
  String get reportErrorFailed =>
      'Rapor oluşturulamadı. Biraz sonra tekrar dene.';

  @override
  String reportChangeUp(String percent) {
    return '↑ %$percent';
  }

  @override
  String reportChangeDown(String percent) {
    return '↓ %$percent';
  }

  @override
  String get reportNew => 'Yeni';

  @override
  String get reportSame => 'Aynı';

  @override
  String get reportEmptyTitle => 'Bu ay gider yok';

  @override
  String get reportEmptyMessage => 'Gider ekledikçe raporun burada oluşur.';

  @override
  String get reportAiTitle => 'AI yorumları';

  @override
  String get reportPreparing => 'Rapor hazırlanıyor…';

  @override
  String get reportCreate => 'AI raporu oluştur';

  @override
  String reportCreatedAt(String at) {
    return 'Oluşturuldu: $at';
  }

  @override
  String get reportRefresh => 'Yenile';

  @override
  String get reportLoadFailed => 'AI raporu yüklenemedi.';

  @override
  String reportPercentThisMonth(String percent) {
    return '%$percent · bu ay';
  }

  @override
  String get reportLastSixMonths => 'Son 6 ay';

  @override
  String get reportTotalSpent => 'Toplam harcama';

  @override
  String reportVsLastDown(String percent) {
    return 'Geçen aya göre −%$percent';
  }

  @override
  String reportVsLastUp(String percent) {
    return 'Geçen aya göre +%$percent';
  }

  @override
  String get reportSameAsLast => 'Geçen ayla aynı';

  @override
  String notifBillLate(String title) {
    return '$title gecikti';
  }

  @override
  String notifBillToday(String title) {
    return '$title bugün son gün';
  }

  @override
  String notifBillInDays(String title, int days) {
    return '$title $days gün sonra';
  }

  @override
  String notifRecurringTomorrow(String title) {
    return '$title yarın';
  }

  @override
  String notifBankPending(int count) {
    return '$count banka harcaması bekliyor';
  }

  @override
  String notifLimitExceeded(String name) {
    return '$name limiti aşıldı';
  }

  @override
  String notifLimitFull(String name) {
    return '$name limiti doldu';
  }

  @override
  String notifAwaitsApproval(String name, String label) {
    return '$name onayını bekliyor: $label';
  }

  @override
  String notifApproved(String name, String label) {
    return '$name onayladı: $label';
  }

  @override
  String notifRejected(String name, String label) {
    return '$name reddetti: $label';
  }

  @override
  String notifMarkedPaid(String name, String label) {
    return '$name ödendi olarak işaretledi: $label';
  }

  @override
  String notifJoined(String name, String group) {
    return '$name $group grubuna katıldı';
  }

  @override
  String notifLeft(String name, String group) {
    return '$name $group grubundan ayrıldı';
  }

  @override
  String get notifLastWeek => 'Son 7 gün';

  @override
  String get notifOlder => 'Daha eski';

  @override
  String get notifJustNow => 'Az önce';

  @override
  String notifMinutesAgo(int minutes) {
    return '$minutes dk önce';
  }

  @override
  String notifHoursAgo(int hours) {
    return '$hours saat önce';
  }

  @override
  String notifDaysAgo(int days) {
    return '$days gün önce';
  }

  @override
  String get reminderErrorDays => 'Gün sayısı 1 ile 14 arasında olmalı.';

  @override
  String get reminderErrorEvery =>
      'Hatırlatma sıklığı, başlangıç gününden büyük olamaz.';

  @override
  String get reminderErrorTimes => 'En az 1, en çok 3 saat seçilebilir.';

  @override
  String get reminderErrorBadTime => 'Geçersiz saat.';

  @override
  String get reminderErrorSameTime => 'Aynı saat iki kez seçilemez.';

  @override
  String reminderSummary(int before, int every, String times) {
    return '$before gün önce · $every günde bir · $times';
  }

  @override
  String reminderPreview(String due, String days, String times) {
    return 'Son ödeme $due ise: $days · $times';
  }

  @override
  String commonListAnd(String head, String last) {
    return '$head ve $last';
  }

  @override
  String get notifPermissionExplanation =>
      'Payım, faturaların son ödeme gününden önce ve kira gibi tekrarlanan giderlerden bir gün önce telefonuna bildirim gönderir. Banka SMS\'lerini okuma açıksa, uygulama kapalıyken gelen banka harcamalarını da haber verir.';

  @override
  String get notifRemindersDenied =>
      'Bildirim izni verilmedi. Hatırlatmalar uygulama içinde görünmeye devam eder.';

  @override
  String get notifBankDenied =>
      'Bildirim izni verilmedi; yeni banka harcamalarını uygulamayı açınca görürsün.';

  @override
  String get notifBackgroundTitle =>
      'Bildirimlerin zamanında gelmesi için arka planda çalışmaya izin ver';

  @override
  String get notifPermissionOffTitle => 'Bildirim izni kapalı';

  @override
  String get notifPermissionOffMessage =>
      'Android bu izni artık sormuyor. Ayarlar › Bildirimler bölümünden Payım için açabilirsin.';

  @override
  String get notifOpenSettings => 'Ayarları aç';

  @override
  String get notifAllowTitle => 'Bildirimlere izin ver';

  @override
  String get notifAllow => 'İzin ver';

  @override
  String get notifTurnOn => 'Aç';

  @override
  String get notifNotNow => 'Şimdi değil';

  @override
  String get notifEmptyTitle => 'Yeni bildirim yok';

  @override
  String get notifEmptyMessage =>
      'Onaylar, faturalar, bütçe ve banka harcamaları burada görünür.';

  @override
  String get notifTitle => 'Bildirimler';

  @override
  String get reminderSettingsTitle => 'Hatırlatma ayarları';

  @override
  String get reminderDaysBefore => 'Kaç gün önce';

  @override
  String get reminderEvery => 'Kaç günde bir';

  @override
  String get reminderTimes => 'Saatler';

  @override
  String get reminderAddTime => 'Saat ekle';

  @override
  String get reminderRemoveTime => 'Saati kaldır';

  @override
  String get splashTagline => 'Her fişte herkesin payı belli.';

  @override
  String receiptSaved(int count, String amount) {
    return 'Fiş kaydedildi · $count ürün · $amount';
  }

  @override
  String receiptYourShare(String amount) {
    return 'payın $amount';
  }

  @override
  String get reminderBillTitle => 'Fatura hatırlatması';

  @override
  String get reminderRecurringTitle => 'Ödeme hatırlatması';

  @override
  String reminderBillToday(String title, String amount) {
    return '$title bugün son gün — $amount';
  }

  @override
  String reminderBillInDays(String title, int days, String amount) {
    return '$title $days gün sonra — $amount';
  }

  @override
  String get channelReminders => 'Fatura hatırlatmaları';

  @override
  String get channelRemindersInfo => 'Son ödeme günü ve kira hatırlatmaları';

  @override
  String get channelBankInfo => 'Uygulama kapalıyken gelen banka harcamaları';

  @override
  String get channelApprovals => 'Onay bekleyenler';

  @override
  String get channelApprovalsInfo =>
      'Ev arkadaşlarının senin için eklediği kayıtlar';

  @override
  String approvalsNotifyTitle(int count) {
    return 'Onay bekleyen $count kayıt var';
  }

  @override
  String get approvalsNotifyBody => 'Ortak Ev\'de onayla ya da reddet.';

  @override
  String get bankNotifyTitle => 'Yeni banka harcaması';

  @override
  String bankNotifyBody(String merchant, String amount) {
    return '$merchant $amount';
  }
}
