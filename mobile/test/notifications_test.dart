import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/widgets/number_stepper.dart';
import 'package:mobile/core/widgets/user_avatar.dart';
import 'package:mobile/features/bank/data/sms_source.dart';
import 'package:mobile/features/bank/presentation/bank_alert_screen.dart';
import 'package:mobile/features/bills/presentation/bills_screen.dart';
import 'package:mobile/features/home/presentation/home_screen.dart';
import 'package:mobile/features/notifications/data/local_notifications.dart';
import 'package:mobile/features/notifications/data/reminder_settings.dart';
import 'package:mobile/features/notifications/presentation/notification_permission_flow.dart';
import 'package:mobile/features/notifications/presentation/reminder_settings_sheet.dart';
import 'package:mobile/features/splash/presentation/splash_screen.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

void main() {
  /// A backend where "Son ödeme günü hatırlat" is off and Android hasn't
  /// asked for the notification permission yet.
  FakeBackend remindersOff() {
    final backend = FakeBackend();
    backend.profiles.rows[testUserId] = backend.profiles.rows[testUserId]!
        .copyWith(billRemindersEnabled: false);
    backend.notifications.permission = NotificationPermission.denied;
    return backend;
  }

  Future<void> openProfile(WidgetTester tester, FakeBackend backend) async {
    await pumpApp(tester, backend: backend);
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
  }

  // Profil: the bank switch first, then "Son ödeme günü hatırlat".
  Finder remindersSwitch() => find.byType(Switch).last;

  Future<void> tapRemindersSwitch(WidgetTester tester) async {
    await tester.ensureVisible(remindersSwitch());
    await tester.pumpAndSettle();
    await tester.tap(remindersSwitch());
    await tester.pumpAndSettle();
  }

  bool remindersSaved(FakeBackend backend) =>
      backend.profiles.rows[testUserId]!.billRemindersEnabled;

  group('"Son ödeme günü hatırlat" asks for notifications', () {
    testWidgets('declined: stays off with a SnackBar', (tester) async {
      final backend = remindersOff();
      backend.notifications.requestAnswer = NotificationPermission.denied;
      await openProfile(tester, backend);

      await tapRemindersSwitch(tester);
      // The explanation comes before Android's dialog.
      expect(find.text('Bildirimlere izin ver'), findsOneWidget);
      expect(find.text(notificationPermissionExplanation), findsOneWidget);
      await tester.tap(find.text('İzin ver'));
      await tester.pumpAndSettle();

      expect(backend.notifications.requests, 1);
      expect(find.text(remindersDeniedMessage), findsOneWidget);
      expect(tester.widget<Switch>(remindersSwitch()).value, isFalse);
      expect(remindersSaved(backend), isFalse);
    });

    testWidgets('Vazgeç: stays off, Android is not asked', (tester) async {
      final backend = remindersOff();
      await openProfile(tester, backend);

      await tapRemindersSwitch(tester);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();

      expect(backend.notifications.requests, 0);
      expect(remindersSaved(backend), isFalse);
    });

    testWidgets('allowed: turns on and schedules', (tester) async {
      final backend = remindersOff();
      await openProfile(tester, backend);
      expect(backend.notifications.scheduled, isEmpty);

      await tapRemindersSwitch(tester);
      await tester.tap(find.text('İzin ver'));
      await tester.pumpAndSettle();

      expect(tester.widget<Switch>(remindersSwitch()).value, isTrue);
      expect(remindersSaved(backend), isTrue);
      // The sample bills and rent are planned.
      expect(backend.notifications.scheduled, isNotEmpty);
    });

    testWidgets('permanently denied: offers the settings, stays off', (
      tester,
    ) async {
      final backend = remindersOff();
      backend.notifications.permission =
          NotificationPermission.permanentlyDenied;
      await openProfile(tester, backend);

      await tapRemindersSwitch(tester);
      expect(find.text('Bildirim izni kapalı'), findsOneWidget);
      await tester.tap(find.text('Ayarları aç'));
      await tester.pumpAndSettle();

      expect(backend.notifications.settingsOpened, 1);
      expect(backend.notifications.requests, 0);
      expect(remindersSaved(backend), isFalse);
    });

    testWidgets('the Faturalar switch uses the same flow', (tester) async {
      final backend = remindersOff();
      backend.notifications.requestAnswer = NotificationPermission.denied;
      await pumpApp(tester, backend: backend);
      await tester.tap(find.text('Faturalar').first);
      await tester.pumpAndSettle();
      expect(find.byType(BillsScreen), findsOneWidget);

      await tester.ensureVisible(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.text('İzin ver'));
      await tester.pumpAndSettle();

      expect(find.text(remindersDeniedMessage), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(remindersSaved(backend), isFalse);
    });

    testWidgets('turning it off needs no permission', (tester) async {
      final backend = FakeBackend();
      await openProfile(tester, backend);
      await tester.pumpAndSettle();
      expect(backend.notifications.scheduled, isNotEmpty);

      await tapRemindersSwitch(tester);

      expect(remindersSaved(backend), isFalse);
      expect(backend.notifications.scheduled, isEmpty);
    });
  });

  testWidgets('on but blocked in Android: a line offers the permission', (
    tester,
  ) async {
    final backend = FakeBackend(); // the switch is on by default
    backend.notifications.permission = NotificationPermission.denied;
    await openProfile(tester, backend);

    // Below the fold since Profil has the "Kategoriler" row (task 39).
    await tester.scrollUntilVisible(
      find.text('Telefon bildirimleri kapalı.'),
      200,
    );
    expect(find.text('Telefon bildirimleri kapalı.'), findsOneWidget);
    await tester.ensureVisible(find.text('İzin ver'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('İzin ver'));
    await tester.pumpAndSettle();
    expect(find.text('Bildirimlere izin ver'), findsOneWidget);
    await tester.tap(find.text('İzin ver').last);
    await tester.pumpAndSettle();

    expect(find.text('Telefon bildirimleri kapalı.'), findsNothing);
  });

  testWidgets('turning reminders on asks for background work, the brand '
      'dialog only once', (tester) async {
    final backend = remindersOff();
    backend.notifications.knownBrand = true;
    await openProfile(tester, backend);

    await tapRemindersSwitch(tester);
    await tester.tap(find.text('İzin ver'));
    await tester.pumpAndSettle();
    expect(backend.notifications.batteryRequests, 1);
    expect(find.text(backgroundWorkTitle), findsOneWidget);
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
    expect(backend.notifications.backgroundSettingsOpened, 1);
    expect(remindersSaved(backend), isTrue);

    // Off and on again: the battery dialog again, the brand dialog not.
    await tapRemindersSwitch(tester);
    await tapRemindersSwitch(tester);
    expect(backend.notifications.batteryRequests, 2);
    expect(find.text(backgroundWorkTitle), findsNothing);
  });

  testWidgets('Hatırlatma ayarları: the sheet saves and Profil shows it', (
    tester,
  ) async {
    final backend = FakeBackend();
    await openProfile(tester, backend);
    await tester.scrollUntilVisible(find.text('Hatırlatma ayarları'), 200);
    expect(find.text('3 gün önce · 3 günde bir · 10:00'), findsOneWidget);
    await tester.tap(find.text('Hatırlatma ayarları'));
    await tester.pumpAndSettle();

    // 3 → 4 days before, and a second time (11:00).
    await tester.tap(
      find.descendant(
        of: find.byKey(reminderDaysKey),
        matching: find.byIcon(NumberStepper.upIcon),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Saat ekle'));
    await tester.tap(find.text('Saat ekle'));
    await tester.pump();
    expect(find.textContaining('· 10:00 ve 11:00'), findsOneWidget);

    await tester.ensureVisible(find.text('Kaydet'));
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(
      backend.profiles.rows[testUserId]!.reminderSettings,
      const ReminderSettings(daysBefore: 4, everyDays: 3, times: [600, 660]),
    );
    expect(
      find.text('4 gün önce · 3 günde bir · 10:00, 11:00'),
      findsOneWidget,
    );
  });

  group('bank notifications', () {
    testWidgets('notifications declined: bank reading stays on', (
      tester,
    ) async {
      final backend = FakeBackend();
      backend.sms.permission = SmsPermission.granted;
      backend.notifications.permission = NotificationPermission.denied;
      backend.notifications.requestAnswer = NotificationPermission.denied;
      await openProfile(tester, backend);
      expect(backend.sms.backgroundEnabled, isFalse);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(find.text('Bildirimlere izin ver'), findsOneWidget);
      // The dialog's (the reminders card also offers it behind the dialog).
      await tester.tap(find.text('İzin ver').last);
      await tester.pumpAndSettle();

      expect(find.text(bankNotificationsDeniedMessage), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
      expect(backend.profiles.rows[testUserId]!.bankReadingEnabled, isTrue);
    });

    testWidgets('the bank switch controls the closed-app flag', (tester) async {
      final backend = FakeBackend();
      backend.sms.permission = SmsPermission.granted;
      await openProfile(tester, backend);
      expect(backend.sms.backgroundEnabled, isFalse);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(backend.sms.backgroundEnabled, isTrue);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(backend.sms.backgroundEnabled, isFalse);
    });

    testWidgets('no SMS permission: the flag stays off', (tester) async {
      final backend = FakeBackend();
      backend.profiles.rows[testUserId] = backend.profiles.rows[testUserId]!
          .copyWith(bankReadingEnabled: true);
      backend.sms.permission = SmsPermission.denied;
      await pumpApp(tester, backend: backend);

      expect(backend.sms.backgroundEnabled, isFalse);
    });
  });

  group('tapping a notification', () {
    testWidgets('a bank one opens Banka harcamaları; Back returns', (
      tester,
    ) async {
      final backend = await pumpApp(tester);
      backend.notifications.tap(bankPayload);
      await tester.pumpAndSettle();
      expect(find.byType(BankAlertScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a reminder opens Faturalar', (tester) async {
      final backend = await pumpApp(tester);
      backend.notifications.tap(remindersPayload);
      await tester.pumpAndSettle();
      expect(find.byType(BillsScreen), findsOneWidget);
    });

    testWidgets('signed out: it opens nothing', (tester) async {
      final backend = await pumpApp(tester, signedIn: false);
      backend.notifications.tap(bankPayload);
      await tester.pumpAndSettle();
      expect(find.byType(BankAlertScreen), findsNothing);
    });

    testWidgets('one that started the app opens after the splash, on Home', (
      tester,
    ) async {
      final backend = FakeBackend()..notifications.launch = bankPayload;
      await pumpApp(tester, backend: backend, skipSplash: false);
      await tester.pump(SplashScreen.totalDuration);
      await tester.pumpAndSettle();
      expect(find.byType(BankAlertScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });
}
