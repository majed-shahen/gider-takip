import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/app_colors.dart';

/// Kind of bill (public.bill_type). Its icon and colors are used on the
/// Faturalar screen and for the expense created when the bill is paid.
enum BillType {
  elektrik(Icons.bolt_outlined, CategoryColor.fatura),
  su(Icons.water_drop_outlined, CategoryColor.temizlik),
  dogalgaz(Icons.local_fire_department_outlined, CategoryColor.yemeIcme),
  internet(Icons.wifi, CategoryColor.ulasim),
  // Added in 0015 (scanned phone bills: Turkcell, Vodafone, ...).
  telefon(Icons.phone_iphone_outlined, CategoryColor.eglence),
  diger(Icons.receipt_outlined, CategoryColor.neutral);

  const BillType(this.icon, this.colors);

  /// The name in the app's language (task 51).
  String get label {
    final l10n = currentL10n;
    return switch (this) {
      elektrik => l10n.billTypeElektrik,
      su => l10n.billTypeSu,
      dogalgaz => l10n.billTypeDogalgaz,
      internet => l10n.billTypeInternet,
      telefon => l10n.billTypeTelefon,
      diger => l10n.billTypeDiger,
    };
  }

  final IconData icon;
  final CategoryColor colors;

  /// The type with this database name ('elektrik', …); null when unknown.
  static BillType? fromName(String? name) {
    for (final type in values) {
      if (type.name == name) return type;
    }
    return null;
  }
}
