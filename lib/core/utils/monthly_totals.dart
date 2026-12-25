import '../../models/expense.dart';
import '../../models/income.dart';

class MonthTotals {
  const MonthTotals(this.month, {this.income = 0, this.expense = 0});

  final DateTime month;
  final double income;
  final double expense;

  double get net => income - expense;
}

/// Income and expenses for the last [count] calendar months, oldest first and
/// ending with the month of [now]. Quiet months stay in the list as zeros.
/// [convert] turns an amount in the given currency into the display currency.
List<MonthTotals> monthlyTotals({
  required Iterable<Income> incomes,
  required Iterable<Expense> expenses,
  required DateTime now,
  required double Function(double amount, String currency) convert,
  int count = 6,
}) {
  int index(DateTime date) =>
      (date.year - now.year) * 12 + date.month - now.month + count - 1;
  final income = List.filled(count, 0.0);
  final expense = List.filled(count, 0.0);
  for (final item in incomes) {
    final i = index(item.date);
    if (i >= 0 && i < count) income[i] += convert(item.amount, item.currency);
  }
  for (final item in expenses) {
    final i = index(item.date);
    if (i >= 0 && i < count) expense[i] += convert(item.amount, item.currency);
  }
  return [
    for (var i = 0; i < count; i++)
      MonthTotals(
        DateTime(now.year, now.month - count + 1 + i),
        income: income[i],
        expense: expense[i],
      ),
  ];
}
