import '../../models/project_task.dart';

/// A project's totals over its unarchived tasks, in the app currency. Records
/// compare by value, so widgets can `select` one and skip unrelated changes.
typedef ProjectSummary = ({int total, int done, double cost, double paid});

ProjectSummary summarizeTasks(
  Iterable<ProjectTask> tasks,
  double Function(double amount, String currency) convert,
) {
  var total = 0;
  var done = 0;
  var cost = 0.0;
  var paid = 0.0;
  for (final task in tasks) {
    if (task.isArchived) continue;
    total++;
    if (task.isDone) done++;
    if (task.cost == 0) continue;
    final value = convert(task.cost, task.currency);
    cost += value;
    if (task.isPaid) paid += value;
  }
  return (total: total, done: done, cost: cost, paid: paid);
}

extension ProjectSummaryProgress on ProjectSummary {
  double get progress => total == 0 ? 0 : done / total;
  double get unpaid => cost - paid;
}
