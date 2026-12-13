import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The icons a custom category can have (task 39). The key is stored in
/// public.categories.icon, so never rename one.
const categoryIcons = <String, IconData>{
  'shopping_basket_outlined': Icons.shopping_basket_outlined,
  'restaurant_outlined': Icons.restaurant_outlined,
  'local_cafe_outlined': Icons.local_cafe_outlined,
  'directions_bus_outlined': Icons.directions_bus_outlined,
  'cleaning_services_outlined': Icons.cleaning_services_outlined,
  'celebration_outlined': Icons.celebration_outlined,
  'bolt_outlined': Icons.bolt_outlined,
  'home_outlined': Icons.home_outlined,
  'spa_outlined': Icons.spa_outlined,
  'eco_outlined': Icons.eco_outlined,
  'sports_esports_outlined': Icons.sports_esports_outlined,
  'fitness_center_outlined': Icons.fitness_center_outlined,
  'school_outlined': Icons.school_outlined,
  'menu_book_outlined': Icons.menu_book_outlined,
  'pets_outlined': Icons.pets_outlined,
  'local_hospital_outlined': Icons.local_hospital_outlined,
  'checkroom_outlined': Icons.checkroom_outlined,
  'card_giftcard_outlined': Icons.card_giftcard_outlined,
  'phone_android_outlined': Icons.phone_android_outlined,
  'category_outlined': Icons.category_outlined,
};

/// The colors a custom category can have: the theme's category pairs. The
/// key is stored in public.categories.color (save_category checks the same
/// list), so never rename one.
const categoryColors = <String, CategoryColor>{
  'market': CategoryColor.market,
  'yemeIcme': CategoryColor.yemeIcme,
  'ulasim': CategoryColor.ulasim,
  'temizlik': CategoryColor.temizlik,
  'eglence': CategoryColor.eglence,
  'fatura': CategoryColor.fatura,
  'kira': CategoryColor.kira,
  'neutral': CategoryColor.neutral,
};

const defaultCategoryIcon = 'category_outlined';
const defaultCategoryColor = 'neutral';

IconData categoryIconFor(String name) =>
    categoryIcons[name] ?? Icons.category_outlined;

CategoryColor categoryColorFor(String name) =>
    categoryColors[name] ?? CategoryColor.neutral;
