import 'package:flutter/material.dart' show DateUtils;

import '../../models/expense.dart';
import '../../models/income.dart';
import '../../models/project.dart';
import '../../models/project_member.dart';
import '../../models/project_task.dart';
import '../../models/sticky_note.dart';
import 'monthly_totals.dart';
import 'morning_brief.dart';
import 'project_summary.dart';
import 'task_grouping.dart';

const _maxTasks = 500;
const _maxRecords = 200;

/// Days of briefs prepared ahead, for a helper that works while the app is
/// closed.
const _briefDays = 14;

/// The planner as an AI agent gets it.
///
/// Every field is named here on purpose: a new model field is not sent until
/// someone adds it. Card numbers, members' phones and emails, and paths of
/// images and attachments are never sent.
Map<String, Object?> buildAgentSnapshot({
  required DateTime now,
  required List<Project> projects,
  required List<ProjectTask> Function(String projectId) tasksOf,
  required List<ProjectMember> Function(String projectId) membersOf,
  required List<String> Function(String projectId) repositoriesOf,
  required String currency,
  required double Function(double amount, String currency) convert,
  required List<Income> incomes,
  required List<Expense> expenses,
  required String Function(Income) incomeCategory,
  required String Function(Expense) expenseCategory,
  required List<({String name, String type, double balance})> wallets,
  required List<StickyNote> notes,
}) {
  final active = projects.where((p) => p.status != 'archived').toList();
  final monthAgo = now.subtract(const Duration(days: 30));
  final quarterAgo = now.subtract(const Duration(days: 90));

  bool matters(ProjectTask task) =>
      !task.isArchived &&
      (!task.isDone ||
          (task.cost > 0 && !task.isPaid) ||
          (task.timerEndAt ?? task.endDate ?? task.startDate).isAfter(
            monthAgo,
          ));

  final all = [
    for (final project in active) ...tasksOf(project.id).where(matters),
  ];
  // Open work first, so a very long list loses finished tasks.
  final sent = ([
    ...all.where((t) => !t.isDone),
    ...all.where((t) => t.isDone),
  ]).take(_maxTasks).toList();
  final sentIds = {for (final task in sent) task.id};

  Map<String, Object?> project(Project project) {
    final summary = summarizeTasks(tasksOf(project.id), convert);
    final members = {
      for (final member in membersOf(project.id)) member.id: member.name,
    };
    final repositories = repositoriesOf(project.id);
    return {
      'id': project.id,
      'name': project.name,
      if (project.description.trim().isNotEmpty)
        'description': _short(project.description),
      if (project.customer?.trim().isNotEmpty ?? false)
        'client': project.customer,
      if (project.endDate != null) 'endDate': _day(project.endDate!),
      'tasksDone': summary.done,
      'tasksTotal': summary.total,
      'cost': _money(summary.cost),
      'unpaid': _money(summary.unpaid),
      if (repositories.isNotEmpty) 'repositories': repositories,
      'tasks': [
        for (final task in sent)
          if (task.projectId == project.id) _task(task, members),
      ],
    };
  }

  List<String> ids(List<ProjectTask> tasks) => [
    for (final task in tasks)
      if (sentIds.contains(task.id)) task.id,
  ];

  final today = DateUtils.dateOnly(now);
  final recentIncomes =
      incomes.where((i) => i.date.isAfter(quarterAgo)).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  final recentExpenses =
      expenses.where((e) => e.date.isAfter(quarterAgo)).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  return {
    'currency': currency,
    'projects': [for (final each in active) project(each)],
    if (sent.length < all.length) 'tasksLeftOut': all.length - sent.length,
    'days': {
      for (var offset = 0; offset < _briefDays; offset++)
        if (DateUtils.addDaysToDate(today, offset) case final day)
          _day(day): switch (buildMorningBrief(tasks: sent, now: day)) {
            final brief => {
              'overdue': ids(brief.overdue),
              'meetings': ids(brief.meetings),
              'dueToday': ids(brief.dueToday),
              'runningTimers': ids(brief.runningTimers),
              'awaitingPayment': ids(brief.awaitingPayment),
            },
          },
    },
    'money': {
      'wallets': [
        for (final wallet in wallets)
          {
            'name': wallet.name,
            'type': wallet.type,
            'balance': _money(wallet.balance),
          },
      ],
      'months': [
        for (final month in monthlyTotals(
          incomes: incomes,
          expenses: expenses,
          now: now,
          convert: convert,
        ))
          {
            'month': _day(month.month).substring(0, 7),
            'income': _money(month.income),
            'expenses': _money(month.expense),
          },
      ],
      'incomes': [
        for (final income in recentIncomes.take(_maxRecords))
          {
            'date': _day(income.date),
            'title': income.title,
            'amount': _money(income.amount),
            'currency': income.currency,
            'category': incomeCategory(income),
            if (income.note?.trim().isNotEmpty ?? false)
              'note': _short(income.note!),
          },
      ],
      'expenses': [
        for (final expense in recentExpenses.take(_maxRecords))
          {
            'date': _day(expense.date),
            'title': expense.title,
            'amount': _money(expense.amount),
            'currency': expense.currency,
            'category': expenseCategory(expense),
            if (expense.note?.trim().isNotEmpty ?? false)
              'note': _short(expense.note!),
          },
      ],
    },
    'notes': [
      for (final note in notes)
        {'text': _short(note.content), if (note.isImportant) 'important': true},
    ],
  };
}

Map<String, Object?> _task(ProjectTask task, Map<String, String> members) {
  final due = taskDueDate(task);
  final meeting = task.type == 'meeting';
  return {
    'id': task.id,
    'name': task.name,
    if (task.details.trim().isNotEmpty) 'details': _short(task.details),
    'type': task.type,
    'status': taskStatusKey(task),
    if (meeting)
      'startsAt': task.startDate.toIso8601String().substring(0, 16)
    else if (due != null)
      'dueDate': _day(due),
    if (task.isDone && task.timerEndAt != null)
      'finishedOn': _day(task.timerEndAt!),
    if (task.isTimerRunning) 'timerRunning': true,
    if (task.timeSpentInSeconds > 0)
      'hoursSpent': _money(task.timeSpentInSeconds / 3600),
    if (task.estimatedTime > 0) 'hoursEstimated': task.estimatedTime,
    if (task.cost > 0) ...{
      'cost': _money(task.cost),
      'currency': task.currency,
      'paid': task.isPaid,
    },
    if (task.subTasks.isNotEmpty)
      'subtasks': [
        for (final item in task.subTasks)
          {'name': '${item['title']}', 'done': item['isDone'] == true},
      ],
    if (task.assigneeIds.isNotEmpty)
      'people': [for (final id in task.assigneeIds) ?members[id]],
  };
}

String _day(DateTime date) => date.toIso8601String().substring(0, 10);

/// Two decimals are enough, and hide floating-point tails.
double _money(double amount) => (amount * 100).roundToDouble() / 100;

String _short(String text) {
  final trimmed = text.trim();
  return trimmed.length <= 600 ? trimmed : '${trimmed.substring(0, 599)}…';
}
