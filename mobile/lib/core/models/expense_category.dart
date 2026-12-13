import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'category_style.dart';

/// A spending category: one of the built-ins (static constants, seeded in
/// 0006_seed.sql) or one of the user's own (task 39, [isCustom]).
///
/// Two categories are equal when their [key] is: the built-in key, or the
/// database id of a custom one. So a category read from two different rows
/// is the same map key (budget and report totals).
@immutable
class ExpenseCategory {
  const ExpenseCategory._(this.key, this.label, this.icon, this.colors)
    : id = null,
      iconName = null,
      colorName = null;

  const ExpenseCategory._custom({
    required String this.id,
    required this.label,
    required this.icon,
    required this.colors,
    required String this.iconName,
    required String this.colorName,
  }) : key = id;

  /// A custom category from its stored values. An icon or color the app
  /// doesn't know (not expected) shows as the default one.
  factory ExpenseCategory.custom({
    required String id,
    required String name,
    required String iconName,
    required String colorName,
  }) => ExpenseCategory._custom(
    id: id,
    label: name,
    icon: categoryIconFor(iconName),
    colors: categoryColorFor(colorName),
    iconName: iconName,
    colorName: colorName,
  );

  static const market = ExpenseCategory._(
    'market',
    'Market',
    Icons.shopping_basket_outlined,
    CategoryColor.market,
  );
  static const yemeIcme = ExpenseCategory._(
    'yemeIcme',
    'Yeme-İçme',
    Icons.restaurant_outlined,
    CategoryColor.yemeIcme,
  );
  static const ulasim = ExpenseCategory._(
    'ulasim',
    'Ulaşım',
    Icons.directions_bus_outlined,
    CategoryColor.ulasim,
  );
  static const temizlik = ExpenseCategory._(
    'temizlik',
    'Temizlik',
    Icons.cleaning_services_outlined,
    CategoryColor.temizlik,
  );
  static const eglence = ExpenseCategory._(
    'eglence',
    'Eğlence',
    Icons.celebration_outlined,
    CategoryColor.eglence,
  );
  static const fatura = ExpenseCategory._(
    'fatura',
    'Fatura',
    Icons.bolt_outlined,
    CategoryColor.fatura,
  );
  static const kira = ExpenseCategory._(
    'kira',
    'Kira',
    Icons.home_outlined,
    CategoryColor.kira,
  );
  static const kisiselBakim = ExpenseCategory._(
    'kisiselBakim',
    'Kişisel bakım',
    Icons.spa_outlined,
    CategoryColor.ulasim,
  );

  /// Mostly from receipt items (ScanResult.dc.html uses the market colors).
  static const sebzeMeyve = ExpenseCategory._(
    'sebzeMeyve',
    'Sebze-Meyve',
    Icons.eco_outlined,
    CategoryColor.market,
  );

  /// Fallback for categories the app can't read (e.g. another group
  /// member's custom one), so a row from the database never breaks a list.
  static const diger = ExpenseCategory._(
    'diger',
    'Diğer',
    Icons.category_outlined,
    CategoryColor.neutral,
  );

  /// Every built-in, in the seed order.
  static const builtIns = [
    market,
    yemeIcme,
    ulasim,
    temizlik,
    eglence,
    fatura,
    kira,
    kisiselBakim,
    sebzeMeyve,
    diger,
  ];

  /// The built-in chips shown on the Gider Ekle screen, in mockup order.
  static const manualEntryChoices = [
    market,
    yemeIcme,
    ulasim,
    temizlik,
    eglence,
  ];

  /// The built-in key in public.categories (0006_seed.sql), or the id of a
  /// custom category.
  final String key;
  final String label;
  final IconData icon;
  final CategoryColor colors;

  /// The public.categories id of a custom category; null for built-ins
  /// (CategoryLookup finds theirs).
  final String? id;

  /// A custom category's stored icon and color names (for the edit form).
  final String? iconName;
  final String? colorName;

  bool get isCustom => id != null;

  /// The built-in for a public.categories key; unknown keys → [diger].
  static ExpenseCategory fromKey(String? key) {
    for (final c in builtIns) {
      if (c.key == key) return c;
    }
    return diger;
  }

  /// An embedded `categories(id, key, name, icon, color)` row (see
  /// categoryEmbed). Null (RLS hides another user's custom category) or an
  /// unknown key → [diger].
  static ExpenseCategory fromRow(Map<String, dynamic>? row) {
    if (row == null) return diger;
    final key = row['key'] as String?;
    if (key != null) return fromKey(key);
    return ExpenseCategory.custom(
      id: row['id'] as String,
      name: row['name'] as String,
      iconName: row['icon'] as String,
      colorName: row['color'] as String,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ExpenseCategory && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'ExpenseCategory($key)';
}
