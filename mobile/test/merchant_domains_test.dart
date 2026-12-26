import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/config/brandfetch_config.dart';
import 'package:mobile/core/utils/merchant_domains.dart';

void main() {
  group('merchantDomain', () {
    test('finds each chain by its usual receipt name', () {
      const cases = {
        'ŞOK MARKETLER TİC. A.Ş.': 'sokmarket.com.tr',
        'BİM BİRLEŞİK MAĞAZALAR A.Ş.': 'bim.com.tr',
        'A101 YENİ MAĞAZACILIK A.Ş.': 'a101.com.tr',
        'MİGROS TİCARET A.Ş.': 'migros.com.tr',
        'Migros Jet': 'migros.com.tr',
        'Macrocenter': 'macrocenter.com.tr',
        'CarrefourSA': 'carrefoursa.com',
        'CARREFOURSA CARREFOUR SABANCI': 'carrefoursa.com',
        'FİLE MARKET': 'file.com.tr',
        'Metro Grosmarket': 'metro-tr.com',
        'Getir': 'getir.com',
        'BİZİM TOPTAN SATIŞ MAĞAZALARI': 'bizimtoptan.com.tr',
        'Tarım Kredi Koop Market': 'tkkoop.com.tr',
        'MOPAŞ MARKETÇİLİK': 'mopas.com.tr',
        'Happy Center': 'happycenter.com.tr',
        'Gratis': 'gratis.com',
        'Rossmann': 'rossmann.com.tr',
      };
      cases.forEach((name, domain) {
        expect(merchantDomain(name, null), domain, reason: name);
      });
    });

    test('is case-insensitive and Turkish-aware', () {
      expect(merchantDomain('şok', null), 'sokmarket.com.tr');
      expect(merchantDomain('Bim', null), 'bim.com.tr');
      expect(merchantDomain('mopas', null), 'mopas.com.tr');
    });

    test('accepts the dotless spellings receipts print', () {
      expect(merchantDomain('SOK MARKETLER', null), 'sokmarket.com.tr');
      expect(merchantDomain('BIM BIRLESIK MAGAZALAR', null), 'bim.com.tr');
      expect(merchantDomain('MIGROS', null), 'migros.com.tr');
    });

    test('falls back to the whole badge', () {
      expect(merchantDomain('Mahalle şubesi', 'ŞOK'), 'sokmarket.com.tr');
      expect(merchantDomain(null, 'A101'), 'a101.com.tr');
      expect(merchantDomain('', 'BİM'), 'bim.com.tr');
    });

    test('the merchant wins over the badge', () {
      expect(merchantDomain('Migros', 'ŞOK'), 'migros.com.tr');
    });

    test('Macrocenter is not taken for Migros', () {
      expect(merchantDomain('Migros Macrocenter', null), 'macrocenter.com.tr');
    });

    test('matches whole words only', () {
      expect(merchantDomain('Bimbo Cafe', null), isNull);
      expect(merchantDomain('Fileto Restoran', null), isNull);
      expect(merchantDomain('Metropol Kırtasiye', null), isNull);
      expect(merchantDomain('Sokak Lezzetleri', null), isNull);
      // A truncated badge ("MİGR") is not a chain name either.
      expect(merchantDomain(null, 'MİGR'), isNull);
    });

    test('unknown shops and empty input give null', () {
      expect(merchantDomain('Kahve Dünyası', 'KAHV'), isNull);
      expect(merchantDomain(null, null), isNull);
      expect(merchantDomain('  ', ''), isNull);
      expect(merchantDomain('A.Ş.', null), isNull);
    });
  });

  group('brandfetch config', () {
    test('logo URL asks for a square icon with a 404 fallback', () {
      final url = Uri.parse(
        brandfetchLogoUrl('bim.com.tr', 'test-client', px: 96),
      );
      expect(url.scheme, 'https');
      expect(url.host, 'cdn.brandfetch.io');
      expect(url.path, '/domain/bim.com.tr/w/96/h/96/fallback/404/icon');
      expect(url.queryParameters, {'c': 'test-client'});
    });

    test('Client ID from env: trimmed, empty means none', () {
      expect(
        brandfetchClientIdFromEnv({'BRANDFETCH_CLIENT_ID': ' abc '}),
        'abc',
      );
      expect(brandfetchClientIdFromEnv({'BRANDFETCH_CLIENT_ID': '  '}), isNull);
      expect(brandfetchClientIdFromEnv({}), isNull);
    });
  });
}
