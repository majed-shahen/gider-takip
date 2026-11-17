-- 0006_seed.sql
-- Built-in categories. key = the Dart ExpenseCategory enum name
-- (mobile/lib/core/models/expense_category.dart), icon = the Material icon
-- name used there, color = the CategoryColor token name
-- (mobile/lib/core/theme/app_colors.dart).
-- sebzeMeyve and diger are new: receipt items and Report need them, and the
-- Dart enum gets them when receipt scanning is built.
-- Safe to run more than once: existing rows are updated, not duplicated.

begin;

insert into public.categories (key, name, icon, color)
values
  ('market',       'Market',        'shopping_basket_outlined',   'market'),
  ('yemeIcme',     'Yeme-İçme',     'restaurant_outlined',        'yemeIcme'),
  ('ulasim',       'Ulaşım',        'directions_bus_outlined',    'ulasim'),
  ('temizlik',     'Temizlik',      'cleaning_services_outlined', 'temizlik'),
  ('eglence',      'Eğlence',       'celebration_outlined',       'eglence'),
  ('fatura',       'Fatura',        'bolt_outlined',              'fatura'),
  ('kira',         'Kira',          'home_outlined',              'kira'),
  -- Same color as Ulaşım, like in the app.
  ('kisiselBakim', 'Kişisel bakım', 'spa_outlined',               'ulasim'),
  ('sebzeMeyve',   'Sebze-Meyve',   'eco_outlined',               'market'),
  ('diger',        'Diğer',         'category_outlined',          'neutral')
-- Matches the partial unique index categories_key_unique (0001).
on conflict (key) where key is not null do update
  set name  = excluded.name,
      icon  = excluded.icon,
      color = excluded.color;

commit;
