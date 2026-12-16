import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/utils/text_utils.dart';
import 'package:mobile/features/budget/data/budget_limit.dart';
import 'package:mobile/features/budget/data/budget_progress.dart';

import 'helpers/sample_budget_limits.dart';

CategoryBudget _budget(
  int spent, {
  int limit = 100000,
  ExpenseCategory category = ExpenseCategory.yemeIcme,
}) => CategoryBudget(
  limit: BudgetLimit(categories: [category], limitKurus: limit),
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
      [for (final b in progress) b.limit.categories.single],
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
        _budget(81000, limit: 100000, category: ExpenseCategory.market),
        _budget(129000, limit: 150000, category: ExpenseCategory.yemeIcme),
        _budget(72000, limit: 60000, category: ExpenseCategory.eglence),
      ], DateTime(2026, 11, 16));

      expect(alert!.name, 'Yeme İçme');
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
        "Yeme İçme limitinin %86'sı kullanıldı",
      );
    });

    test('warning → exceeded and ok → exceeded', () {
      expect(
        limitCrossedMessage(_budget(90000), _budget(104000)),
        'Yeme İçme limiti ₺40 aşıldı',
      );
      expect(
        limitCrossedMessage(_budget(1000), _budget(104000)),
        'Yeme İçme limiti ₺40 aşıldı',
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

  group('receipts count by their items (task 30)', () {
    final today = DateTime(2026, 11, 16);
    const limits = [
      BudgetLimit(categories: [ExpenseCategory.market], limitKurus: 100000),
      BudgetLimit(categories: [ExpenseCategory.temizlik], limitKurus: 100000),
    ];
    int spent(List<Expense> expenses, ExpenseCategory c) =>
        computeBudgetProgress(
          limits,
          expenses,
          today,
        ).firstWhere((b) => b.limit.contains(c)).spentKurus;

    Expense receipt({int? share, String? groupId}) => Expense(
      id: 'r',
      title: 'BİM',
      amountKurus: 20000,
      category: ExpenseCategory.market,
      date: today,
      owner: groupId == null ? ExpenseOwner.me : ExpenseOwner.shared,
      source: ExpenseSource.receipt,
      groupId: groupId,
      shareKurus: share,
      receiptId: 'receipt-1',
      receiptItems: const [
        (category: ExpenseCategory.market, totalKurus: 15000),
        (category: ExpenseCategory.temizlik, totalKurus: 8000),
      ],
    );

    test('Market and Temizlik both fill; the discount is on Market', () {
      final expenses = [receipt()];
      expect(spent(expenses, ExpenseCategory.market), 12000);
      expect(spent(expenses, ExpenseCategory.temizlik), 8000);
    });

    test('a shared receipt counts only my share, per category', () {
      final expenses = [receipt(groupId: 'g1', share: 10000)];
      expect(spent(expenses, ExpenseCategory.market), 6000);
      expect(spent(expenses, ExpenseCategory.temizlik), 4000);
    });

    test('old and manual expenses still count under one category', () {
      final expenses = [
        _expense(4500, ExpenseCategory.temizlik, today),
        // A receipt expense without item data counts as before.
        Expense(
          id: 'old',
          title: 'ŞOK',
          amountKurus: 7000,
          category: ExpenseCategory.market,
          date: today,
          owner: ExpenseOwner.me,
          source: ExpenseSource.receipt,
        ),
      ];
      expect(spent(expenses, ExpenseCategory.market), 7000);
      expect(spent(expenses, ExpenseCategory.temizlik), 4500);
    });
  });

  group('combined limits (task 39)', () {
    final today = DateTime(2026, 11, 16);
    const combined = BudgetLimit(
      id: 'l1',
      categories: [ExpenseCategory.market, ExpenseCategory.yemeIcme],
      limitKurus: 100000,
    );

    test('one bar for the total of its categories', () {
      final progress = computeBudgetProgress(
        [combined],
        [
          _expense(50000, ExpenseCategory.market, today),
          _expense(35000, ExpenseCategory.yemeIcme, today),
          _expense(9000, ExpenseCategory.ulasim, today), // not in the limit
        ],
        today,
      );

      expect(progress, hasLength(1));
      expect(progress.single.spentKurus, 85000);
      expect(progress.single.level, BudgetLevel.warning);
    });

    test('budgetFor finds it by any of its categories', () {
      final progress = computeBudgetProgress([combined], const [], today);
      expect(budgetFor(progress, ExpenseCategory.yemeIcme), progress.single);
      expect(budgetFor(progress, ExpenseCategory.market), progress.single);
      expect(budgetFor(progress, ExpenseCategory.ulasim), isNull);
    });

    test('auto name, or the given one; messages use it', () {
      expect(combined.displayName, 'Market + Yeme İçme');
      expect(
        const BudgetLimit(
          name: 'Mutfak',
          categories: [ExpenseCategory.market],
          limitKurus: 1,
        ).displayName,
        'Mutfak',
      );
      expect(
        limitCrossedMessage(
          CategoryBudget(limit: combined, spentKurus: 70000),
          CategoryBudget(limit: combined, spentKurus: 85000),
        ),
        "Market + Yeme İçme limitinin %${trNumberSuffix(85)} kullanıldı",
      );
    });
  });
}
