import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum ExpenseCategory {
  market('Market', Icons.shopping_basket_outlined, CategoryColor.market),
  yemeIcme('Yeme-İçme', Icons.restaurant_outlined, CategoryColor.yemeIcme),
  ulasim('Ulaşım', Icons.directions_bus_outlined, CategoryColor.ulasim),
  temizlik(
    'Temizlik',
    Icons.cleaning_services_outlined,
    CategoryColor.temizlik,
  ),
  eglence('Eğlence', Icons.celebration_outlined, CategoryColor.eglence),
  fatura('Fatura', Icons.bolt_outlined, CategoryColor.fatura),
  kira('Kira', Icons.home_outlined, CategoryColor.kira),
  kisiselBakim('Kişisel bakım', Icons.spa_outlined, CategoryColor.ulasim),

  /// Mostly from receipt items (ScanResult.dc.html uses the market colors).
  sebzeMeyve('Sebze-Meyve', Icons.eco_outlined, CategoryColor.market),

  /// Fallback for categories the app doesn't know yet (e.g. custom ones),
  /// so a row from the database never breaks the list.
  diger('Diğer', Icons.category_outlined, CategoryColor.neutral);

  const ExpenseCategory(this.label, this.icon, this.colors);

  final String label;
  final IconData icon;
  final CategoryColor colors;

  /// The key in public.categories (0006_seed.sql) is the enum name.
  String get key => name;

  /// The category for a public.categories key; unknown keys → [diger].
  static ExpenseCategory fromKey(String? key) =>
      values.asNameMap()[key] ?? diger;

  /// The chips shown on the Gider Ekle screen, in mockup order.
  static const manualEntryChoices = [
    market,
    yemeIcme,
    ulasim,
    temizlik,
    eglence,
  ];
}
