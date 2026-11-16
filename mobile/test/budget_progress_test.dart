import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/utils/text_utils.dart';
import 'package:mobile/features/budget/data/budget_limit.dart';
import 'package:mobile/features/budget/data/budget_progress.dart';

CategoryBudget _budget(int spent, {int limit = 100000}) => CategoryBudget(
  category: ExpenseCategory.yemeIcme,
  limitKurus: limit,
  spentKurus: spent,
);

Expense _expense(int kurus, ExpenseCategory category, DateTime date) => Expense(
  id: '$kurus-$date',
  title: 't',
  amountKurus: kurus,
  category: category,
  date: date,
  owner: ExpenseOwner.me,
  source: ExpenseSource.manual,
);

void main() {
  group('CategoryBudget levels', () {
    test('79 % is ok, 80 % is warning', () {
      expect(_budget(79000).level, BudgetLevel.ok);
      expect(_budget(79999).level, BudgetLevel.ok);
      expect(_budget(80000).level, BudgetLevel.warning);
    });

    test('exactly the limit is still warning, with ₺0 left', () {
      final b = _budget(100000);
      expect(b.level, BudgetLevel.warning);
      expect(b.caption, '₺0 kaldı · dikkat');
    });

    test('one kuruş over the limit is exceeded', () {
      expect(_budget(100001).level, BudgetLevel.exceeded);
    });

    test('captions match the mockup', () {
      expect(_budget(214000, limit: 400000).caption, '₺1.860 kaldı');
      expect(_budget(129000, limit: 150000).caption, '₺210 kaldı · dikkat');
      expect(_budget(72000, limit: 60000).caption, '₺120 aşıldı');
    });

    test('percent rounds down; bar is capped at full', () {
      expect(_budget(129000, limit: 150000).percent, 86);
      expect(_budget(72000, limit: 60000).barFill, 1.0);
    });
  });

  test('computeBudgetProgress counts only this month and that category', () {
    final today = DateTime(2026, 11, 16);
    final progress = computeBudgetProgress(sampleBudgetLimits, [
      _expense(100000, ExpenseCategory.market, DateTime(2026, 11, 2)),
      _expense(14000, ExpenseCategory.market, DateTime(2026, 11, 16)),
      _expense(50000, ExpenseCategory.market, DateTime(2026, 10, 31)),
      _expense(9900, ExpenseCategory.fatura, DateTime(2026, 11, 5)),
    ], today);

    expect(
      [for (final b in progress) b.category],
      [
        ExpenseCategory.market,
        ExpenseCategory.yemeIcme,
        ExpenseCategory.eglence,
        ExpenseCategory.ulasim,
      ],
    );
    expect(progress.first.spentKurus, 114000);
    expect(progress[1].spentKurus, 0);
  });

  group('budgetAlert', () {
    test('picks the highest warning category, ignoring exceeded ones', () {
      final alert = budgetAlert([
        CategoryBudget(
          category: ExpenseCategory.market,
          limitKurus: 100000,
          spentKurus: 81000,
        ),
        CategoryBudget(
          category: ExpenseCategory.yemeIcme,
          limitKurus: 150000,
          spentKurus: 129000,
        ),
        CategoryBudget(
          category: ExpenseCategory.eglence,
          limitKurus: 60000,
          spentKurus: 72000,
        ),
      ], DateTime(2026, 11, 16));

      expect(alert!.category, ExpenseCategory.yemeIcme);
      expect(alert.percent, 86);
      expect(
        alert.message,
        " limitinin %86'sını kullandın. Ay bitimine 14 gün var.",
      );
    });

    test('no alert when nothing is in the warning range', () {
      expect(budgetAlert([_budget(10000)], DateTime(2026, 11, 16)), isNull);
      expect(budgetAlert([_budget(200000)], DateTime(2026, 11, 16)), isNull);
    });

    test('last day of the month', () {
      final alert = budgetAlert([_budget(90000)], DateTime(2026, 2, 28));
      expect(alert!.daysLeft, 0);
      expect(
        alert.message,
        " limitinin %90'ını kullandın. Bugün ayın son günü.",
      );
    });
  });

  group('limitCrossedMessage', () {
    test('ok → warning', () {
      expect(
        limitCrossedMessage(
          _budget(110000, limit: 150000),
          _budget(129000, limit: 150000),
        ),
        "Yeme-İçme limitinin %86'sı kullanıldı",
      );
    });

    test('warning → exceeded and ok → exceeded', () {
      expect(
        limitCrossedMessage(_budget(90000), _budget(104000)),
        'Yeme-İçme limiti ₺40 aşıldı',
      );
      expect(
        limitCrossedMessage(_budget(1000), _budget(104000)),
        'Yeme-İçme limiti ₺40 aşıldı',
      );
    });

    test('nothing when the level did not go up or there is no limit', () {
      expect(limitCrossedMessage(_budget(1000), _budget(2000)), isNull);
      expect(limitCrossedMessage(_budget(85000), _budget(90000)), isNull);
      expect(limitCrossedMessage(_budget(110000), _budget(120000)), isNull);
      expect(limitCrossedMessage(null, null), isNull);
    });
  });

  test('trNumberSuffix: possessive and accusative', () {
    expect(
      [
        for (final n in [40, 50, 60, 70, 80, 86, 90, 100]) trNumberSuffix(n),
      ],
      ["40'ı", "50'si", "60'ı", "70'i", "80'i", "86'sı", "90'ı", "100'ü"],
    );
    expect(
      [
        for (final n in [80, 83, 86, 89, 90, 92])
          trNumberSuffix(n, accusative: true),
      ],
      ["80'ini", "83'ünü", "86'sını", "89'unu", "90'ını", "92'sini"],
    );
  });
}
