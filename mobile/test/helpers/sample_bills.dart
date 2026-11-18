import 'package:mobile/core/models/expense.dart';
import 'package:mobile/core/models/expense_category.dart';
import 'package:mobile/core/utils/date_utils.dart';
import 'package:mobile/features/bills/data/bill.dart';

// Test data from docs/design/screens/Bills.dc.html: the test user's bills in
// the fake backend. (Moved from lib/: real users start with no bills.)
// Dates are relative to [now] but stay inside the current month. The paid
// bills and the rent match expenses in features/expenses/data/
// sample_expenses.dart (same ids), so Home's numbers stay consistent.

const sampleRentId = 'rent';
const sampleElektrikBillId = 'bill-elektrik';
const sampleDogalgazBillId = 'bill-dogalgaz';

List<Bill> buildSampleBills(DateTime now) => [
  Bill(
    id: sampleElektrikBillId,
    type: BillType.elektrik,
    amountKurus: 64000,
    dueDate: dayInThisMonth(now, -4),
    paidAt: dayInThisMonth(now, -1),
    owner: ExpenseOwner.shared,
  ),
  Bill(
    id: 'bill-su',
    type: BillType.su,
    amountKurus: 21000,
    dueDate: dayInThisMonth(now, 3),
    owner: ExpenseOwner.shared,
  ),
  Bill(
    id: 'bill-internet',
    type: BillType.internet,
    amountKurus: 26500,
    dueDate: dayInThisMonth(now, 9),
    owner: ExpenseOwner.shared,
  ),
  Bill(
    id: sampleDogalgazBillId,
    type: BillType.dogalgaz,
    amountKurus: 50000,
    dueDate: dayInThisMonth(now, -8),
    paidAt: dayInThisMonth(now, -8),
    owner: ExpenseOwner.shared,
  ),
];

const sampleRecurringExpenses = [
  RecurringExpense(
    id: sampleRentId,
    title: 'Ev kirası',
    amountKurus: 750000,
    dayOfMonth: 1,
    category: ExpenseCategory.kira,
    owner: ExpenseOwner.shared,
  ),
];
