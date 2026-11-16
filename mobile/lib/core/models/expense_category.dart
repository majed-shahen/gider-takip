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
  kisiselBakim('Kişisel bakım', Icons.spa_outlined, CategoryColor.ulasim);

  const ExpenseCategory(this.label, this.icon, this.colors);

  final String label;
  final IconData icon;
  final CategoryColor colors;

  /// The chips shown on the Gider Ekle screen, in mockup order.
  static const manualEntryChoices = [
    market,
    yemeIcme,
    ulasim,
    temizlik,
    eglence,
  ];
}
