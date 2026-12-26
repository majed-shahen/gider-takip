import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/scan/data/scan_error.dart';
import 'package:mobile/features/scan/presentation/scan_screen.dart';
import 'package:mobile/features/scan/providers/scan_providers.dart';

import 'helpers/fake_backend.dart';
import 'helpers/pump_app.dart';

const _hint = 'Fişi çerçevenin içine al. Tüm satırlar görünsün.';
const _noCamera = 'Kamera bulunamadı. Galeriden fotoğraf seçebilirsin.';

/// A valid 1×1 PNG, so the still image can be decoded.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// Home → Fiş tara. Tests have no camera (FakeBackend overrides the list).
Future<FakeBackend> _openScan(WidgetTester tester) async {
  final backend = await pumpApp(tester);
  await tester.tap(find.text('Fiş tara'));
  await tester.pumpAndSettle();
  return backend;
}

ScanController _controller(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(ScanScreen)))
        .read(scanControllerProvider.notifier);

/// The shutter's tap handler (null = disabled).
bool _shutterEnabled(WidgetTester tester) =>
    tester
        .widget<GestureDetector>(
          find.descendant(
            of: find.bySemanticsLabel('Fotoğraf çek'),
            matching: find.byType(GestureDetector),
          ),
        )
        .onTap !=
    null;

void main() {
  testWidgets('no camera: message, gallery still works, shutter off', (
    tester,
  ) async {
    await _openScan(tester);

    expect(find.text('Fiş tara'), findsOneWidget);
    expect(find.text(_hint), findsOneWidget);
    expect(find.text(_noCamera), findsOneWidget);
    expect(find.byTooltip('Galeriden seç'), findsOneWidget);
    expect(_shutterEnabled(tester), isFalse);
    // No "Tekrar dene" for a missing camera, and no flash button.
    expect(find.text('Tekrar dene'), findsNothing);
    expect(find.byTooltip('Flaşı aç'), findsNothing);
  });

  testWidgets(
    'reading: the photo stays in the frame, dimmed, with "Fiş okunuyor…"',
    (tester) async {
      final backend = await _openScan(tester);
      backend.receipts.gate = Completer<void>();

      final scan = _controller(tester).scanPhoto(_png, 'png');
      // The scan line animates: pump frames instead of settling.
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Fiş okunuyor…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // The camera state (here: no camera) is hidden behind the photo.
      expect(find.text(_noCamera), findsNothing);
      expect(_shutterEnabled(tester), isFalse);

      backend.receipts.gate!.complete();
      backend.receipts.gate = null;
      await tester.runAsync(() => scan);
      await tester.pumpAndSettle();

      // Rejected (default fake answer: unreadable): back to the camera with
      // the banner.
      expect(find.byType(Image), findsNothing);
      expect(find.text(_noCamera), findsOneWidget);
      expect(
        find.text(
          'Okunamadı. Fişi ya da faturayı düz tut, ışığı artır ve tekrar çek.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(find.text(_hint), findsOneWidget);
    },
  );

  // The phone bug: coming back from the system gallery resumes the app, and
  // the camera started again while the picked photo was being read.
  testWidgets('returning to the app during a scan does not start the camera', (
    tester,
  ) async {
    var cameraStarts = 0;
    final backend = FakeBackend()
      ..cameraList = () async {
        cameraStarts++;
        throw CameraException('CameraAccessDenied', 'denied');
      };
    await pumpApp(tester, backend: backend);
    await tester.tap(find.text('Fiş tara'));
    await tester.pumpAndSettle();
    expect(cameraStarts, 1);
    expect(find.textContaining('Kamera izni yok'), findsOneWidget);

    Future<void> leaveAndComeBack() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Without a scan, coming back retries (a permission allowed in
    // Settings is picked up).
    await leaveAndComeBack();
    expect(cameraStarts, 2);

    backend.receipts.gate = Completer<void>();
    final scan = _controller(tester).scanPhoto(_png, 'png');
    await tester.pump(const Duration(milliseconds: 100));
    await leaveAndComeBack();

    expect(cameraStarts, 2);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Fiş okunuyor…'), findsOneWidget);

    backend.receipts.scanError = const ScanException(ScanError.network);
    backend.receipts.gate!.complete();
    backend.receipts.gate = null;
    await tester.runAsync(() => scan);
    await tester.pumpAndSettle();

    // Failed: the camera view is back with the banner; the permission
    // problem keeps its own "Tekrar dene" instead of asking again by itself.
    expect(find.byType(Image), findsNothing);
    expect(find.textContaining('Kamera izni yok'), findsOneWidget);
    expect(find.text(scanErrorMessage(ScanError.network)), findsOneWidget);
    expect(cameraStarts, 2);
  });

  testWidgets('daily limit: message and "Elle gir" opens Gider ekle', (
    tester,
  ) async {
    final backend = await _openScan(tester);
    backend.receipts.scanError = const ScanException(ScanError.dailyLimit);

    await tester.runAsync(
      () => _controller(tester).scanPhoto(Uint8List(10), 'jpg'),
    );
    await tester.pumpAndSettle();

    expect(find.text(scanErrorMessage(ScanError.dailyLimit)), findsOneWidget);
    await tester.tap(find.text('Elle gir'));
    await tester.pumpAndSettle();
    expect(find.text('Gider ekle'), findsOneWidget);
  });

  testWidgets('a network error offers "Tekrar dene"', (tester) async {
    final backend = await _openScan(tester);
    backend.receipts.scanError = const ScanException(ScanError.network);

    await tester.runAsync(
      () => _controller(tester).scanPhoto(Uint8List(10), 'jpg'),
    );
    await tester.pumpAndSettle();

    expect(find.text(scanErrorMessage(ScanError.network)), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
  });
}
