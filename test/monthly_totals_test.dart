import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/monthly_totals.dart';
import 'package:planner/models/expense.dart';
import 'package:planner/models/income.dart';
import 'package:planner/screens/money/widgets/cash_flow_chart.dart';

Income _income(DateTime date, double amount, [String currency = 'EGP']) =>
    Income(
      id: '$date',
      title: '',
      amount: amount,
      date: date,
      categoryId: 'c',
      currency: currency,
    );

void main() {
  test('covers six months across a year boundary and converts amounts', () {
    final months = monthlyTotals(
      incomes: [
        _income(DateTime(2026, 9, 1), 5),
        _income(DateTime(2026, 8, 31, 23, 59), 999), // One day too old.
        _income(DateTime(2027, 2, 28), 2, 'USD'),
        _income(DateTime(2027, 3, 1), 999), // Next month.
      ],
      expenses: [
        Expense(
          id: 'e',
          title: '',
          amount: 40,
          date: DateTime(2027, 2, 1),
          categoryId: 'c',
        ),
      ],
      now: DateTime(2027, 2, 10),
      convert: (amount, currency) => currency == 'USD' ? amount * 50 : amount,
    );
    expect(months.map((m) => m.month), [
      DateTime(2026, 9),
      DateTime(2026, 10),
      DateTime(2026, 11),
      DateTime(2026, 12),
      DateTime(2027, 1),
      DateTime(2027, 2),
    ]);
    expect(months.map((m) => m.income), [5, 0, 0, 0, 0, 100]);
    expect(months.last.expense, 40);
    expect(months.last.net, 60);
  });

  test('axis steps are round and give at most five gridlines', () {
    for (final (value, step) in [(0.0, 1.0), (4.0, 1.0), (90.0, 50.0)]) {
      expect(CashFlowChart.axisStep(value), closeTo(step, 1e-9));
    }
    for (final value in [0.3, 7.0, 1234.0, 98765.0]) {
      expect(value / CashFlowChart.axisStep(value), lessThanOrEqualTo(4.0001));
    }
  });
}
