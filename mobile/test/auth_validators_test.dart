import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/utils/text_utils.dart';
import 'package:mobile/features/auth/data/auth_validators.dart';

void main() {
  test('validateEmail', () {
    expect(validateEmail(''), 'E-posta gerekli');
    expect(validateEmail('   '), 'E-posta gerekli');
    expect(validateEmail('majed'), 'Geçerli bir e-posta adresi girin');
    expect(validateEmail('majed@mail'), 'Geçerli bir e-posta adresi girin');
    expect(
      validateEmail('ma jed@mail.com'),
      'Geçerli bir e-posta adresi girin',
    );
    expect(validateEmail('majed@mail.com'), isNull);
    expect(validateEmail('  majed@mail.com  '), isNull);
  });

  test('validatePassword', () {
    expect(validatePassword(''), 'Şifre gerekli');
    expect(validatePassword('12345'), 'Şifre en az 6 karakter olmalı');
    expect(validatePassword('123456'), isNull);
  });

  test('validatePasswordConfirm and validateName', () {
    expect(validatePasswordConfirm('', 'secret1'), 'Şifreyi tekrar girin');
    expect(
      validatePasswordConfirm('secret2', 'secret1'),
      'Şifreler eşleşmiyor',
    );
    expect(validatePasswordConfirm('secret1', 'secret1'), isNull);
    expect(validateName(' '), 'Ad gerekli');
    expect(validateName('Majed'), isNull);
  });

  test('trUpper uses Turkish rules', () {
    expect(trUpper('ilker'), 'İLKER');
    expect(trUpper('ışık'), 'IŞIK');
  });
}
