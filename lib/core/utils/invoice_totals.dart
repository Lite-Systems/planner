import '../../models/project_task.dart';
import 'currency_helper.dart';

/// Signature of `SettingsProvider.convert`.
typedef MoneyConverter =
    double Function(double amount, String from, [String? to]);

/// Cost and paid totals for a list of tasks, in a single [currency].
class TaskTotals {
  const TaskTotals({
    required this.currency,
    required this.cost,
    required this.paid,
  });

  /// Tasks that share one currency are totalled in it, so a client billed in
  /// USD never sees a converted figure. Mixed lists are converted to
  /// [fallbackCurrency].
  factory TaskTotals.of(
    Iterable<ProjectTask> tasks, {
    required String fallbackCurrency,
    required MoneyConverter convert,
  }) {
    final currencies = {
      for (final task in tasks) CurrencyHelper.normalize(task.currency),
    };
    final currency = currencies.length == 1
        ? currencies.single
        : CurrencyHelper.normalize(fallbackCurrency);
    var cost = 0.0;
    var paid = 0.0;
    for (final task in tasks) {
      final value = CurrencyHelper.normalize(task.currency) == currency
          ? task.cost
          : convert(task.cost, task.currency, currency);
      cost += value;
      if (task.isPaid) paid += value;
    }
    return TaskTotals(currency: currency, cost: cost, paid: paid);
  }

  final String currency;
  final double cost;
  final double paid;

  double get remaining => cost - paid;
}
