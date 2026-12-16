import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Kind of bill (public.bill_type). Its icon and colors are used on the
/// Faturalar screen and for the expense created when the bill is paid.
enum BillType {
  elektrik('Elektrik', Icons.bolt_outlined, CategoryColor.fatura),
  su('Su', Icons.water_drop_outlined, CategoryColor.temizlik),
  dogalgaz(
    'Doğal gaz',
    Icons.local_fire_department_outlined,
    CategoryColor.yemeIcme,
  ),
  internet('İnternet', Icons.wifi, CategoryColor.ulasim),
  // Added in 0015 (scanned phone bills: Turkcell, Vodafone, ...).
  telefon('Telefon', Icons.phone_iphone_outlined, CategoryColor.eglence),
  diger('Diğer', Icons.receipt_outlined, CategoryColor.neutral);

  const BillType(this.label, this.icon, this.colors);

  final String label;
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
