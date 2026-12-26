import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/expenses/providers/expenses_provider.dart';
import 'package:mobile/features/scan/data/receipt_draft.dart';
import 'package:mobile/features/scan/data/receipt_repository.dart';
import 'package:mobile/features/scan/data/scan_answer.dart';
import 'package:mobile/features/scan/data/scan_error.dart';
import 'package:mobile/features/scan/data/scan_photo.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';
import 'package:mobile/features/scan/providers/scan_providers.dart';

import 'helpers/fake_backend.dart';
import 'scan_repository_test.dart' show okAnswer;

void main() {
  late FakeBackend backend;
  late ProviderContainer container;
  late FakeReceiptRepository receipts;

  final photo = Uint8List(100);

  setUp(() {
    backend = FakeBackend();
    receipts = backend.receipts;
    container = backend.container();
    // autoDispose: keep it alive like the open screen does.
    container.listen(scanControllerProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  ScanState state() => container.read(scanControllerProvider);
  ScanController controller() =>
      container.read(scanControllerProvider.notifier);

  test('starts idle', () {
    expect(state(), isA<ScanIdle>());
  });

  test('a readable receipt → Found, photo kept for saving', () async {
    receipts.nextAnswer = parseScanAnswer(okAnswer());

    await controller().scanPhoto(photo, 'jpg');

    final found = state() as ScanFound;
    expect(found.receipt.items, hasLength(2));
    expect(found.imagePath, startsWith('$testUserId/'));
    expect(found.imagePath, endsWith('.jpg'));
    expect(receipts.photos, contains(found.imagePath));
    expect(receipts.scanned, [found.imagePath]);
  });

  test('Reading while the photo is uploaded and read', () async {
    receipts.gate = Completer<void>();
    final scan = controller().scanPhoto(photo, 'jpg');
    expect(state(), isA<ScanReading>());

    receipts.gate!.complete();
    receipts.gate = null;
    await scan;
    expect(state(), isA<ScanRejected>());
  });

  for (final status in [ScanStatus.unreadable, ScanStatus.notReceipt]) {
    test('$status → Rejected and the photo is deleted', () async {
      receipts.nextAnswer = ScannedReceipt(status: status);

      await controller().scanPhoto(photo, 'png');

      expect((state() as ScanRejected).status, status);
      expect(receipts.photos, isEmpty);
      expect(receipts.deleted, hasLength(1));
    });
  }

  test('daily limit → Failed, no retry, photo deleted', () async {
    receipts.scanError = const ScanException(ScanError.dailyLimit);

    await controller().scanPhoto(photo, 'jpg');

    final failed = state() as ScanFailed;
    expect(failed.error, ScanError.dailyLimit);
    expect(failed.canRetry, isFalse);
    expect(receipts.photos, isEmpty);
  });

  test(
    'timeout → Failed with retry; retry sends the same photo again',
    () async {
      receipts.scanError = const ScanException(ScanError.timeout);
      await controller().scanPhoto(photo, 'jpg');
      expect((state() as ScanFailed).canRetry, isTrue);

      receipts.scanError = null;
      receipts.nextAnswer = parseScanAnswer(okAnswer());
      await controller().retry();

      expect(state(), isA<ScanFound>());
      expect(receipts.scanned, hasLength(2));
    },
  );

  test('no connection while uploading → network error, nothing left', () async {
    receipts.failNext = const SocketException('offline');

    await controller().scanPhoto(photo, 'jpg');

    expect((state() as ScanFailed).error, ScanError.network);
    expect(receipts.photos, isEmpty);
    expect(receipts.scanned, isEmpty);
  });

  test('a format the bucket refuses fails before uploading', () async {
    await controller().scanPhoto(photo, photoExtension('IMG_1.heic'));

    expect((state() as ScanFailed).error, ScanError.unsupportedImage);
    expect(receipts.photos, isEmpty);
  });

  test('over 5 MB fails before uploading', () async {
    await controller().scanPhoto(Uint8List(maxPhotoBytes + 1), 'jpg');

    expect((state() as ScanFailed).error, ScanError.imageTooLarge);
    expect(receipts.photos, isEmpty);
  });

  test('a second photo while reading is ignored', () async {
    receipts.gate = Completer<void>();
    final first = controller().scanPhoto(photo, 'jpg');
    await controller().scanPhoto(photo, 'jpg');

    receipts.gate!.complete();
    receipts.gate = null;
    await first;
    expect(receipts.scanned, hasLength(1));
  });

  test('back from Tarama Sonucu without saving deletes the photo', () async {
    receipts.nextAnswer = parseScanAnswer(okAnswer());
    await controller().scanPhoto(photo, 'jpg');
    final path = (state() as ScanFound).imagePath;

    await controller().discardFound();

    expect(state(), isA<ScanIdle>());
    expect(receipts.deleted, [path]);
  });

  test('signing out during a scan: answer dropped, photo deleted', () async {
    receipts.nextAnswer = parseScanAnswer(okAnswer());
    receipts.gate = Completer<void>();
    final scan = controller().scanPhoto(photo, 'jpg');

    await container.read(authProvider.notifier).signOut();
    receipts.gate!.complete();
    receipts.gate = null;
    await scan;

    expect(state(), isA<ScanIdle>());
    expect(receipts.photos, isEmpty);
  });

  group('save', () {
    Future<ScanFound> found() async {
      receipts.nextAnswer = parseScanAnswer(okAnswer());
      await controller().scanPhoto(photo, 'jpg');
      return state() as ScanFound;
    }

    test('sends the reviewed draft with the scan\'s receipt id', () async {
      final scan = await found();
      final draft = ReceiptDraft.fromScan(scan.receipt)
          .withMerchant('ŞOK Kastamonu')
          .updateItem(0, scan.receipt.items[0].copyWith(name: 'Süt'));

      await controller().save(draft);

      final saved = receipts.saved[scan.receiptId]!;
      expect(saved.receipt.merchant, 'ŞOK Kastamonu');
      expect(saved.receipt.items[0].name, 'Süt');
      expect(saved.imagePath, scan.imagePath);
    });

    test('success → Saved; the photo is kept and expenses reload', () async {
      await FakeBackend.loaded(container);
      final scan = await found();

      await controller().save(ReceiptDraft.fromScan(scan.receipt));

      final saved = state() as ScanSaved;
      expect(saved.itemCount, 2);
      expect(saved.paidKurus, 5350);
      // Closing the screens after a save must not delete the photo.
      await controller().discardFound();
      expect(receipts.deleted, isEmpty);
      expect(receipts.photos, contains(scan.imagePath));

      // Reloaded from the (fake) database: the receipt's expense is there.
      final expenses = await container.read(expensesProvider.future);
      final receipt = expenses.singleWhere(
        (e) => e.source == ExpenseSource.receipt && e.amountKurus == 5350,
      );
      expect(receipt.title, 'ŞOK Market');
    });

    test('"Ortak" items go to the group: two expenses, my share', () async {
      await FakeBackend.loaded(container);
      final scan = await found();
      final items = scan.receipt.items;
      final draft = ReceiptDraft.fromScan(scan.receipt).setShared(1, true);

      await controller().save(draft, groupId: 'group-kuzeykent');

      expect(receipts.saved[scan.receiptId]!.groupId, 'group-kuzeykent');
      final group = backend.expenses.groupRows.single;
      expect(group.expense.amountKurus, items[1].totalKurus);
      expect(group.expense.source, ExpenseSource.receipt);

      // Reloaded: the Ben part, and my share of the Ortak part.
      final expenses = await container.read(expensesProvider.future);
      expect(
        expenses.any(
          (e) => e.groupId == null && e.amountKurus == items[0].totalKurus,
        ),
        isTrue,
      );
      final mine = expenses.singleWhere((e) => e.groupId == 'group-kuzeykent');
      expect(mine.myAmountKurus, group.shares[testUserId]);
    });

    test('no "Ortak" items: no group is sent', () async {
      final scan = await found();
      await controller().save(
        ReceiptDraft.fromScan(scan.receipt),
        groupId: 'group-kuzeykent',
      );
      expect(receipts.saved[scan.receiptId]!.groupId, isNull);
      expect(backend.expenses.groupRows, isEmpty);
    });

    test('a failed save keeps Found; the retry uses the same id', () async {
      final scan = await found();
      final draft = ReceiptDraft.fromScan(scan.receipt);

      receipts.failNext = const SocketException('offline');
      await expectLater(
        controller().save(draft),
        throwsA(isA<SocketException>()),
      );
      expect(state(), isA<ScanFound>());

      await controller().save(draft);
      expect(receipts.saved.keys, [scan.receiptId]);
      expect(state(), isA<ScanSaved>());
    });
  });

  // Task 49: the app was killed while a review was open.
  group('restore', () {
    const path = '$testUserId/photo-9.jpg';

    test('the review comes back as scanned, with the same id', () async {
      receipts.photos.add(path);

      await controller().restore(
        PendingScan(imagePath: path, id: 'r-1', answer: okAnswer()),
      );

      final found = state() as ScanFound;
      expect(found.receiptId, 'r-1'); // a save stays safe to retry
      expect(found.imagePath, path);
      expect(found.receipt.items, hasLength(2));
      expect(found.photo, isNotEmpty);
      // Kept again, in case the app is killed a second time.
      expect(controller().pending?.id, 'r-1');
    });

    test('a bill answer comes back as Faturayı kontrol et', () async {
      receipts.photos.add(path);

      await controller().restore(
        PendingScan(
          imagePath: path,
          id: 'b-1',
          answer: {
            'status': 'ok',
            'document_type': 'bill',
            'bill': {
              'bill_type': 'elektrik',
              'company': 'CK Enerji',
              'amount_kurus': 41230,
              'due_date': '2026-11-28',
              'period_month': '2026-11-01',
            },
            'warnings': <String>[],
          },
        ),
      );

      final found = state() as BillFound;
      expect(found.billId, 'b-1');
      expect(found.bill.amountKurus, 41230);
    });

    test('the photo is gone → Failed, nothing left behind', () async {
      await controller().restore(
        PendingScan(imagePath: path, id: 'r-1', answer: okAnswer()),
      );

      expect(state(), isA<ScanFailed>());
      expect(receipts.deleted, [path]);
      expect(controller().pending, isNull);
    });

    test('the parsed answer keeps the JSON that gets saved', () {
      final answer = parseScanDocument(okAnswer());
      expect((answer as ReceiptAnswer).json, okAnswer());
    });
  });
}
