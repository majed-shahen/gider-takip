import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/utils/amount_entry.dart';
import 'package:mobile/core/utils/money_format.dart';

/// Types [keys] ("50,25", "<" = backspace) into [start].
AmountEntry type(String keys, [AmountEntry start = const AmountEntry()]) {
  var e = start;
  for (final k in keys.split('')) {
    if (k == '<') {
      e = e.backspace();
    } else if (k == ',' || k == '.') {
      e = e.typeSeparator();
    } else {
      e = e.typeDigit(int.parse(k));
    }
  }
  return e;
}

String shown(AmountEntry e) => formatKurus(e.kurus);

void main() {
  group('lira zone', () {
    test('digits build the lira part; kuruş stays ,00', () {
      expect(shown(type('5')), '₺5,00');
      expect(shown(type('50')), '₺50,00');
      expect(shown(type('5000')), '₺5.000,00');
      expect(type('5000').liraText, '5.000');
      expect(type('50').kurus, 5000);
      expect(type('50').kurusDigits, '');
    });

    test('no leading zeros', () {
      expect(type('0').lira, 0);
      expect(type('007').lira, 7);
      expect(type('007').liraText, '7');
    });

    test('backspace removes the last lira digit', () {
      expect(type('5000<').lira, 500);
      expect(type('5<').lira, 0);
      expect(type('<<').lira, 0); // nothing left: stays 0
    });
  });

  group('kuruş zone', () {
    test('comma or dot jumps to the kuruş zone', () {
      expect(type('50,').zone, AmountZone.kurus);
      expect(type('50.').zone, AmountZone.kurus);
    });

    test('one digit means tenths, two digits are the kuruş', () {
      final e = type('50,2');
      expect(e.kurusDigits, '2');
      expect(e.kurusPlaceholders, 1); // shown as ",2" + grey "0"
      expect(e.kurus, 5020);
      expect(type('50,25').kurus, 5025);
      expect(type('50,25').kurusPlaceholders, 0);
    });

    test('at most 2 kuruş digits', () {
      expect(type('50,259').kurusDigits, '25');
      expect(type('50,259').kurus, 5025);
    });

    test('backspace deletes kuruş first, then moves back to lira', () {
      final e = type('50,25<');
      expect(e.kurusDigits, '2');
      expect(e.zone, AmountZone.kurus);

      final empty = type('<', e);
      expect(empty.kurusDigits, '');
      expect(empty.zone, AmountZone.kurus);

      final back = type('<', empty);
      expect(back.zone, AmountZone.lira);
      expect(back.lira, 50); // that press deleted nothing
      expect(type('<', back).lira, 5);
    });

    test('back in the lira zone, digits go to lira; kuruş is kept', () {
      final e = type('50,25').select(AmountZone.lira);
      expect(type('0', e).kurus, 50025); // ₺500,25
    });

    test('₺0,50 works', () {
      expect(type(',5').kurus, 50);
      expect(type('0,50').kurus, 50);
    });
  });

  test('max ₺10.000.000: digits above it are ignored', () {
    final max = type('10000000');
    expect(max.kurus, AmountEntry.maxKurus);
    expect(type('0', max).kurus, AmountEntry.maxKurus); // ₺100.000.000 refused
    expect(
      type(',5', max).kurus,
      AmountEntry.maxKurus,
    ); // ₺10.000.000,50 refused
    expect(type('9999999,99').kurus, 999999999);
  });

  group('fromKurus', () {
    test('an initial value shows naturally', () {
      final e = AmountEntry.fromKurus(2200000);
      expect(e.liraText, '22.000');
      expect(e.kurusDigits, ''); // ",00" untouched
      expect(e.kurus, 2200000);
    });

    test('with kuruş', () {
      final e = AmountEntry.fromKurus(18340);
      expect(e.lira, 183);
      expect(e.kurusDigits, '40');
      expect(e.kurus, 18340);
      expect(AmountEntry.fromKurus(5).kurusDigits, '05');
      expect(AmountEntry.fromKurus(0).kurus, 0);
    });
  });
}
