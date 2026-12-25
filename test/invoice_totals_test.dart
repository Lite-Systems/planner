import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/currency_helper.dart';
import 'package:planner/core/utils/invoice_totals.dart';
import 'package:planner/models/project_task.dart';

ProjectTask _task(double cost, String currency, {bool paid = false}) =>
    ProjectTask(
      id: '$cost$currency',
      projectId: 'p',
      name: 'Task',
      details: '',
      attachments: const [],
      startDate: DateTime(2026, 12, 1),
      cost: cost,
      currency: currency,
      isPaid: paid,
    );

double _convert(double amount, String from, [String? to]) =>
    CurrencyHelper.convert(
      amount,
      from,
      to!,
      usdToEgp: 50,
      usdToSar: 4,
    );

void main() {
  test('tasks in one currency are totalled in it without conversion', () {
    final totals = TaskTotals.of(
      [_task(200, 'USD', paid: true), _task(100, r'$')],
      fallbackCurrency: 'EGP',
      convert: (_, _, [_]) => fail('must not convert'),
    );
    expect(totals.currency, 'USD');
    expect(totals.cost, 300);
    expect(totals.paid, 200);
    expect(totals.remaining, 100);
  });

  test('mixed currencies are converted to the app currency', () {
    final totals = TaskTotals.of(
      [_task(200, 'USD', paid: true), _task(500, 'EGP'), _task(4, 'SAR')],
      fallbackCurrency: 'EGP',
      convert: _convert,
    );
    expect(totals.currency, 'EGP');
    expect(totals.cost, closeTo(10550, 0.001));
    expect(totals.paid, closeTo(10000, 0.001));
  });

  test('an empty list totals zero in the app currency', () {
    final totals = TaskTotals.of(
      const [],
      fallbackCurrency: 'SAR',
      convert: _convert,
    );
    expect((totals.currency, totals.cost), ('SAR', 0));
  });
}
