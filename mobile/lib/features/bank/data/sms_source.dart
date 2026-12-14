import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// False in the "nosms" build (`--dart-define=SMS=false`): that APK declares
/// no SMS permission (android/app/build.gradle.kts), so the app treats SMS
/// as unsupported and hides "Banka mesajlarını oku". "SMS yapıştır" works.
const bool smsReadingBuild = bool.fromEnvironment('SMS', defaultValue: true);

/// The SMS permission on this phone.
enum SmsPermission { granted, denied, permanentlyDenied, unsupported }

/// One SMS as the phone gives it. Kept in memory only until it's parsed
/// (parseBankSms); never saved, logged or sent anywhere.
class RawSms {
  const RawSms({required this.body, required this.receivedAt, this.sender});

  final String body;
  final String? sender;
  final DateTime receivedAt;

  /// Never prints the message.
  @override
  String toString() => 'RawSms(${body.length} chars)';
}

/// Bank SMS on the phone (Android only). The app uses [AndroidSmsSource];
/// tests use a fake.
abstract class SmsSource {
  Future<SmsPermission> status();

  /// Shows Android's permission dialog (when it still can).
  Future<SmsPermission> request();

  /// Inbox messages newer than [since].
  Future<List<RawSms>> readInbox(DateTime since);

  /// Messages that arrive while the app is open.
  Stream<RawSms> incoming();

  /// The app's page in Android settings (after "don't ask again").
  Future<void> openSettings();

  /// Whether a bank SMS that arrives while the app is closed shows a
  /// notification (task 35). Stored on the phone for BankSmsReceiver.kt,
  /// which runs without the app.
  Future<void> setBackgroundEnabled(bool enabled);
}

/// The Kotlin side is in android/app/src/main/kotlin/.../MainActivity.kt.
class AndroidSmsSource implements SmsSource {
  static const _methods = MethodChannel('payim/sms');
  static const _events = EventChannel('payim/sms/incoming');

  bool get _supported => smsReadingBuild && Platform.isAndroid;

  @override
  Future<SmsPermission> status() => _permission('status');

  @override
  Future<SmsPermission> request() => _permission('request');

  Future<SmsPermission> _permission(String method) async {
    if (!_supported) return SmsPermission.unsupported;
    final value = await _methods.invokeMethod<String>(method);
    return SmsPermission.values.asNameMap()[value] ?? SmsPermission.denied;
  }

  @override
  Future<List<RawSms>> readInbox(DateTime since) async {
    if (!_supported) return const [];
    final rows = await _methods.invokeListMethod<Map<Object?, Object?>>(
      'readInbox',
      {'sinceMillis': since.millisecondsSinceEpoch},
    );
    return [for (final row in rows ?? const []) _fromMap(row)];
  }

  @override
  Stream<RawSms> incoming() => _supported
      ? _events.receiveBroadcastStream().map(
          (event) => _fromMap(event as Map<Object?, Object?>),
        )
      : const Stream.empty();

  @override
  Future<void> openSettings() async {
    if (_supported) await _methods.invokeMethod<void>('openSettings');
  }

  @override
  Future<void> setBackgroundEnabled(bool enabled) async {
    if (_supported) {
      await _methods.invokeMethod<void>('setBackgroundEnabled', {
        'enabled': enabled,
      });
    }
  }

  static RawSms _fromMap(Map<Object?, Object?> map) => RawSms(
    body: map['body'] as String? ?? '',
    sender: map['sender'] as String?,
    receivedAt: DateTime.fromMillisecondsSinceEpoch(
      (map['dateMillis'] as num?)?.toInt() ?? 0,
    ),
  );
}
