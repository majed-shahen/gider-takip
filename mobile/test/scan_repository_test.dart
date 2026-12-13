import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mobile/core/errors/error_messages.dart';
import 'package:mobile/features/scan/data/receipt_repository.dart';
import 'package:mobile/features/scan/data/scan_error.dart';
import 'package:mobile/features/scan/data/scan_photo.dart';
import 'package:mobile/features/scan/data/scanned_receipt.dart';

/// A scan-receipt 200 answer (supabase/functions/scan-receipt contract).
Map<String, dynamic> okAnswer() => {
  'status': 'ok',
  'merchant': 'ŞOK Market',
  'badge': 'ŞOK',
  'purchased_at': '2026-11-16T14:32:00+03:00',
  'total_kurus': 5350,
  'discount_kurus': 0,
  'items': [
    {
      'raw_name': 'SUT 1L',
      'name': 'Süt 1L',
      'quantity': null,
      'total_kurus': 3850,
      'category': 'market',
      'warning': null,
    },
    {
      'raw_name': 'EKMEK',
      'name': 'Ekmek',
      'quantity': 2,
      'total_kurus': 1500,
      'category': 'market',
      'warning': null,
    },
  ],
  'warnings': <String>[],
  'model': 'gemini-3.5-flash-lite',
};

void main() {
  group('error codes', () {
    test('function codes → ScanError', () {
      expect(scanErrorFromCode('daily_limit'), ScanError.dailyLimit);
      expect(scanErrorFromCode('image_too_large'), ScanError.imageTooLarge);
      expect(scanErrorFromCode('model_timeout'), ScanError.timeout);
      expect(scanErrorFromCode('not_signed_in'), ScanError.notSignedIn);
      for (final code in [
        'model_failed',
        'server_error',
        'bad_image_path',
        null,
      ]) {
        expect(scanErrorFromCode(code), ScanError.failed, reason: '$code');
      }
    });

    test('the code is read from the FunctionException body', () {
      expect(
        functionErrorCode(
          const FunctionException(
            status: 429,
            details: {'error': 'daily_limit'},
          ),
        ),
        'daily_limit',
      );
      expect(
        functionErrorCode(
          const FunctionException(status: 500, details: 'oops'),
        ),
        isNull,
      );
    });

    test(
      'every error has a Turkish message; network reuses the shared one',
      () {
        for (final error in ScanError.values) {
          expect(scanErrorMessage(error), isNotEmpty);
        }
        expect(scanErrorMessage(ScanError.network), networkErrorMessage);
      },
    );
  });

  group('photo rules', () {
    test('extension: jpg / png / webp only', () {
      expect(photoExtension('/cache/IMG_1.JPEG'), 'jpg');
      expect(photoExtension('a.jpg'), 'jpg');
      expect(photoExtension('scan.png'), 'png');
      expect(photoExtension('x.WebP'), 'webp');
      expect(photoExtension('photo.heic'), isNull);
      expect(photoExtension('noext'), isNull);
      expect(photoExtension('dot.'), isNull);
    });

    test('path is {user id}/{id}.{ext} in the user folder', () {
      expect(receiptPhotoPath('u1', 'abc', 'jpg'), 'u1/abc.jpg');
      expect(photoContentType('jpg'), 'image/jpeg');
      expect(photoContentType('webp'), 'image/webp');
    });
  });

  group('answers', () {
    test('a 200 answer becomes a ScannedReceipt', () {
      final receipt = parseScanAnswer(okAnswer());
      expect(receipt.status, ScanStatus.ok);
      expect(receipt.items, hasLength(2));
      expect(receipt.totalKurus, 5350);
    });

    test('an answer outside the contract is a failed scan', () {
      final broken = okAnswer()..['total_kurus'] = 53.5;
      for (final data in [broken, null, 'text', <String, dynamic>{}]) {
        expect(
          () => parseScanAnswer(data),
          throwsA(
            isA<ScanException>().having(
              (e) => e.error,
              'error',
              ScanError.failed,
            ),
          ),
        );
      }
    });

    test('save_receipt params carry the receipt and receiptItemRows', () {
      final receipt = parseScanAnswer(okAnswer());
      final params = saveReceiptParams(
        receiptId: 'r1',
        receipt: receipt,
        imagePath: 'u1/r1.jpg',
      );
      expect(params['p_id'], 'r1');
      expect(params['p_merchant'], 'ŞOK Market');
      expect(params['p_badge'], 'ŞOK');
      expect(params['p_purchased_at'], '2026-11-16T11:32:00.000Z');
      expect(params['p_total_kurus'], 5350);
      expect(params['p_discount_kurus'], 0);
      expect(params['p_image_path'], 'u1/r1.jpg');
      expect(params['p_ai_model'], 'gemini-3.5-flash-lite');
      final items = params['p_items']! as List<Map<String, Object?>>;
      expect(items.first['position'], 1);
      expect(items.first['normalized_name'], 'sut 1l');
      expect(items.last['quantity'], 2.0);
      // All "Ben": no group.
      expect(params['p_group_id'], isNull);
    });

    test('with "Ortak" items the group goes along (p_group_id, 0011)', () {
      final params = saveReceiptParams(
        receiptId: 'r1',
        receipt: parseScanAnswer(okAnswer()),
        imagePath: 'u1/r1.jpg',
        groupId: 'g1',
      );
      expect(params['p_group_id'], 'g1');
      // I paid (default).
      expect(params['p_paid_by'], isNull);
    });

    test('another payer goes along (p_paid_by, 0023)', () {
      final params = saveReceiptParams(
        receiptId: 'r1',
        receipt: parseScanAnswer(okAnswer()),
        imagePath: 'u1/r1.jpg',
        groupId: 'g1',
        paidBy: 'u2',
      );
      expect(params['p_paid_by'], 'u2');
    });

    test('no date on the receipt → null (the database uses the save time)', () {
      final receipt = parseScanAnswer(okAnswer()..['purchased_at'] = null);
      final params = saveReceiptParams(
        receiptId: 'r1',
        receipt: receipt,
        imagePath: 'u1/r1.jpg',
      );
      expect(params['p_purchased_at'], isNull);
    });
  });
}
