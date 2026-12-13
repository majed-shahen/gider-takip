import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/theme/app_colors.dart';

void main() {
  group('ExpenseCategory.fromRow (task 39)', () {
    test('a built-in by its key', () {
      expect(
        ExpenseCategory.fromRow({'id': 'x', 'key': 'market', 'name': 'Market'}),
        ExpenseCategory.market,
      );
    });

    test('a custom category with its name, icon and color', () {
      final c = ExpenseCategory.fromRow({
        'id': 'c1',
        'key': null,
        'name': 'Kırtasiye',
        'icon': 'school_outlined',
        'color': 'kira',
      });
      expect(c.isCustom, isTrue);
      expect(c.label, 'Kırtasiye');
      expect(c.colors, CategoryColor.kira);
      // Equal by id, so two rows of it are one map key.
      expect(
        c,
        ExpenseCategory.custom(
          id: 'c1',
          name: 'Eski ad',
          iconName: 'x',
          colorName: 'y',
        ),
      );
    });

    test("null (another member's category, hidden by RLS) is Diğer", () {
      expect(ExpenseCategory.fromRow(null), ExpenseCategory.diger);
    });
  });
}
