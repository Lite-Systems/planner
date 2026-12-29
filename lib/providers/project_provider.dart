import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../core/utils/project_colors.dart';
import '../models/project.dart';
import '../models/project_member.dart';
import '../models/project_task.dart';
import '../core/services/database_helper.dart';
import '../core/services/notification_service.dart';

typedef TaskPaidCallback = Future<void> Function(ProjectTask task, bool isPaid);

class ProjectProvider with ChangeNotifier {
  List<Project> _projects = [];
  final Map<String, List<ProjectTask>> _tasks = {}; // projectId -> tasks
  final Map<String, List<ProjectMember>> _members = {}; // projectId -> members
  Map<String, int> _colors = {}; // projectId -> chosen colour

  /// Cached task aggregates, refreshed from SQL once per mutation so summary
  /// widgets never re-scan the task list on every build.
  _TaskStats _stats = _TaskStats.empty;

  /// Optional callback fired when a task's isPaid status changes.
  /// Wired to IncomeProvider in HomeScreen after providers are available.
  TaskPaidCallback? onTaskPaidChanged;
  Future<void> Function()? onFinancialDataChanged;

  List<Project> get projects => _projects;

  List<ProjectTask> getTasks(String projectId) {
    return _tasks[projectId] ?? [];
  }

  List<ProjectMember> getMembers(String projectId) {
    return _members[projectId] ?? [];
  }

  /// The index in [ProjectColors.hues] of the project's chosen colour, or its
  /// automatic one.
  int projectColor(String projectId) {
    final chosen = _colors[projectId];
    return chosen != null && chosen >= 0 && chosen < ProjectColors.hues.length
        ? chosen
        : ProjectColors.automatic(projectId);
  }

  Future<void> setProjectColor(String projectId, int color) async {
    if (_colors[projectId] == color) return;
    await DatabaseHelper.instance.setProjectColor(projectId, color);
    _colors[projectId] = color;
    notifyListeners();
  }

  List<ProjectTask> activeTasks(String projectId) {
    return getTasks(projectId).where((t) => !t.isArchived).toList();
  }

  List<ProjectTask> archivedTasks({String? projectId}) {
    final source = projectId == null
        ? _tasks.values.expand((e) => e)
        : getTasks(projectId);
    return source.where((t) => t.isArchived).toList();
  }

  int archivableCount(String projectId) {
    return getTasks(projectId).where((t) => t.canArchive).length;
  }

  Future<int> archiveTasks(String projectId, {Iterable<String>? ids}) async {
    var eligible = getTasks(projectId).where((t) => t.canArchive);
    if (ids != null) {
      final idSet = ids.toSet();
      eligible = eligible.where((t) => idSet.contains(t.id));
    }
    final list = eligible.toList();
    if (list.isEmpty) return 0;

    final tasks = _tasks[projectId];
    for (final task in list) {
      final archived = task.copyWith(isArchived: true);
      await DatabaseHelper.instance.updateTask(archived);
      final index = tasks?.indexWhere((t) => t.id == archived.id) ?? -1;
      if (index != -1) tasks![index] = archived;
      await _cancelReminders(archived.id);
    }
    // One aggregate refresh and one notification for the whole batch.
    await _refreshStats();
    notifyListeners();
    return list.length;
  }

  Future<void> restoreArchivedTask(ProjectTask task) {
    return updateTask(task.copyWith(isArchived: false));
  }

  List<ProjectMember> assigneesFor(ProjectTask task) {
    final members = getMembers(task.projectId);
    if (task.assigneeIds.isEmpty || members.isEmpty) return const [];
    final idSet = task.assigneeIds.toSet();
    return members.where((m) => idSet.contains(m.id)).toList();
  }

  int get totalTasksCount => _stats.total;
  int get completedTasksCount => _stats.completed;
  int get pendingTasksCount => _stats.pending;
  int get inProgressTasksCount => _stats.inProgress;
  double get totalEarnings => _stats.totalEarnings;
  double get paidEarnings => _stats.paidEarnings;
  double get unpaidEarnings => _stats.totalEarnings - _stats.paidEarnings;

  /// Recomputes the cached task aggregates with a single grouped SQL query.
  Future<void> _refreshStats() async {
    try {
      final rows = await DatabaseHelper.instance.getProjectTaskAggregates();
      var total = 0, completed = 0, pending = 0, inProgress = 0;
      var totalEarnings = 0.0, paidEarnings = 0.0;
      for (final row in rows) {
        total += (row['total'] as num?)?.toInt() ?? 0;
        completed += (row['completed'] as num?)?.toInt() ?? 0;
        pending += (row['pending'] as num?)?.toInt() ?? 0;
        inProgress += (row['inProgress'] as num?)?.toInt() ?? 0;
        totalEarnings += (row['totalEarnings'] as num?)?.toDouble() ?? 0;
        paidEarnings += (row['paidEarnings'] as num?)?.toDouble() ?? 0;
      }
      _stats = _TaskStats(
        total: total,
        completed: completed,
        pending: pending,
        inProgress: inProgress,
        totalEarnings: totalEarnings,
        paidEarnings: paidEarnings,
      );
    } catch (e) {
      debugPrint('ProjectProvider _refreshStats error: $e');
    }
  }

  Future<void> loadData() async {
    try {
      _projects = await DatabaseHelper.instance.getProjects();
      _colors = await DatabaseHelper.instance.getProjectColors();
      final allTasks = await DatabaseHelper.instance.getAllTasks();
      _tasks.clear();
      for (var task in allTasks) {
        _tasks.putIfAbsent(task.projectId, () => []).add(task);
      }
      final allMembers = await DatabaseHelper.instance.getAllProjectMembers();
      _members.clear();
      for (final member in allMembers) {
        _members.putIfAbsent(member.projectId, () => []).add(member);
      }
      for (final project in _projects) {
        _tasks.putIfAbsent(project.id, () => []);
        _members.putIfAbsent(project.id, () => []);
      }
      await _refreshStats();
    } catch (e) {
      debugPrint('ProjectProvider loadData error: $e');
    }
    notifyListeners();
  }

  Future<void> loadTasks(String projectId) async {
    // The initial load already includes every project's tasks and members.
    // Reopening a pane should not query SQLite or rebuild the whole dashboard.
    if (_tasks.containsKey(projectId) && _members.containsKey(projectId)) {
      return;
    }
    try {
      _tasks[projectId] = await DatabaseHelper.instance.getTasks(projectId);
      _members[projectId] = await DatabaseHelper.instance.getProjectMembers(
        projectId,
      );
      await _refreshStats();
    } catch (e) {
      debugPrint('ProjectProvider loadTasks error: $e');
    }
    notifyListeners();
  }

  Future<void> addProject(Project project) async {
    await DatabaseHelper.instance.insertProject(project);
    _projects.add(project);
    _members[project.id] = [];
    notifyListeners();
  }

  Future<void> updateProject(Project project) async {
    await DatabaseHelper.instance.updateProject(project);
    final index = _projects.indexWhere((p) => p.id == project.id);
    if (index != -1) {
      _projects[index] = project;
      notifyListeners();
    }
  }

  Future<void> deleteProject(String id) async {
    await DatabaseHelper.instance.deleteProject(id);
    await onFinancialDataChanged?.call();
    for (final task in getTasks(id)) {
      await _cancelReminders(task.id);
    }
    _projects.removeWhere((p) => p.id == id);
    _tasks.remove(id);
    _members.remove(id);
    _colors.remove(id);
    await _refreshStats();
    notifyListeners();
  }

  Future<void> addMember(ProjectMember member) async {
    await DatabaseHelper.instance.insertProjectMember(member);
    _members.putIfAbsent(member.projectId, () => []).add(member);
    notifyListeners();
  }

  Future<void> updateMember(ProjectMember member) async {
    await DatabaseHelper.instance.updateProjectMember(member);
    final list = _members[member.projectId];
    if (list == null) return;
    final index = list.indexWhere((m) => m.id == member.id);
    if (index != -1) {
      list[index] = member;
      notifyListeners();
    }
  }

  Future<void> deleteMember(String memberId, String projectId) async {
    await DatabaseHelper.instance.deleteProjectMember(memberId);
    _members[projectId]?.removeWhere((m) => m.id == memberId);
    final tasks = _tasks[projectId];
    if (tasks != null) {
      for (var i = 0; i < tasks.length; i++) {
        if (tasks[i].assigneeIds.contains(memberId)) {
          tasks[i] = tasks[i].copyWith(
            assigneeIds: tasks[i].assigneeIds
                .where((id) => id != memberId)
                .toList(),
          );
        }
      }
    }
    notifyListeners();
  }

  Future<void> setTaskAssignees(String taskId, List<String> memberIds) async {
    await DatabaseHelper.instance.setTaskAssignees(taskId, memberIds);
    for (final entry in _tasks.entries) {
      final index = entry.value.indexWhere((t) => t.id == taskId);
      if (index != -1) {
        entry.value[index] = entry.value[index].copyWith(
          assigneeIds: List<String>.from(memberIds),
        );
        notifyListeners();
        return;
      }
    }
  }

  Future<void> addTask(ProjectTask task) async {
    await DatabaseHelper.instance.insertTask(task);
    if (task.isPaid) await onFinancialDataChanged?.call();
    _tasks.putIfAbsent(task.projectId, () => []).add(task);
    await _syncTaskReminder(task);
    await _refreshStats();
    notifyListeners();
  }

  Future<void> updateTask(ProjectTask task) async {
    final existing = _tasks[task.projectId]
        ?.where((t) => t.id == task.id)
        .firstOrNull;
    final paymentChanged = existing != null && existing.isPaid != task.isPaid;

    var taskToUpdate = task;
    if (task.isDone) {
      final now = DateTime.now();
      if (taskToUpdate.isTimerRunning) {
        taskToUpdate = _stopTimer(taskToUpdate, now);
      }
      // The finish time dates the task in the weekly report, so completing it
      // again must replace an earlier pause or completion. Work that was
      // already done keeps its date: paying for it is not finishing it.
      final completing = existing == null
          ? taskToUpdate.timerEndAt == null
          : !existing.isDone;
      if (completing) {
        taskToUpdate = taskToUpdate.copyWith(
          timerEndAt: now,
          timerStartAt: taskToUpdate.timerStartAt ?? taskToUpdate.startDate,
        );
      }
    }
    // Mirrors the linked-income update in DatabaseHelper.updateTask.
    final incomeChanged =
        taskToUpdate.isPaid &&
        existing != null &&
        (existing.name != taskToUpdate.name ||
            existing.cost != taskToUpdate.cost ||
            existing.currency != taskToUpdate.currency ||
            existing.paymentMethodId != taskToUpdate.paymentMethodId);
    await DatabaseHelper.instance.updateTask(taskToUpdate);
    if (_tasks.containsKey(taskToUpdate.projectId)) {
      final index = _tasks[taskToUpdate.projectId]!.indexWhere(
        (t) => t.id == taskToUpdate.id,
      );
      if (index != -1) {
        _tasks[taskToUpdate.projectId]![index] = taskToUpdate;
      }
    }
    await _refreshStats();
    notifyListeners();
    await _syncTaskReminder(taskToUpdate);
    if (paymentChanged || incomeChanged) {
      await onFinancialDataChanged?.call();
    }
    if (paymentChanged && onTaskPaidChanged != null) {
      await onTaskPaidChanged!(taskToUpdate, taskToUpdate.isPaid);
    }
  }

  /// Moves a task to [status], keeping the legacy `isCompleted` flag in step.
  Future<void> setTaskStatus(ProjectTask task, String status) async {
    final current = task.isDone ? 'done' : task.status;
    if (current == status) return;
    await updateTask(
      task.copyWith(status: status, isCompleted: status == 'done'),
    );
  }

  /// Takes back finishing a task: its status, time and cost return to what they
  /// were in [before], and a timer that was running goes on as if it had never
  /// stopped. Anything else that changed since then stays.
  Future<void> undoFinish(ProjectTask before) async {
    final current = getTasks(
      before.projectId,
    ).where((t) => t.id == before.id).firstOrNull;
    if (current == null || !current.isDone) return;
    // Through maps, because copyWith cannot clear a date.
    final old = before.toMap();
    await updateTask(
      ProjectTask.fromMap({
        ...current.toMap(),
        for (final field in [
          'status',
          'isCompleted',
          'timeSpentInSeconds',
          'isTimerRunning',
          'lastStartTime',
          'timerStartAt',
          'timerEndAt',
          // A payment received meanwhile was for the finished price.
          if (current.isPaid == before.isPaid) 'cost',
        ])
          field: old[field],
      }, assigneeIds: current.assigneeIds),
    );
  }

  Future<void> _subtaskWrites = Future.value();

  /// Ticks or clears one subtask. Quick ticks are saved one after another, so
  /// none of them starts from a version that misses the one before.
  Future<void> setSubtaskDone(
    String taskId,
    String projectId,
    int index,
    bool done,
  ) {
    final write = _subtaskWrites.then((_) async {
      final task = getTasks(
        projectId,
      ).where((t) => t.id == taskId).firstOrNull;
      if (task == null || index >= task.subTasks.length) return;
      await updateTask(
        task.copyWith(
          subTasks: [
            for (final (i, item) in task.subTasks.indexed)
              i == index ? {...item, 'isDone': done} : item,
          ],
        ),
      );
    });
    // A failed save must not block the next one.
    _subtaskWrites = write.catchError((_) {});
    return write;
  }

  /// Records that [walletId] received the payment. Saving the paid task creates
  /// its income; a task that is already paid stays as it is.
  Future<void> markTaskPaid(
    String taskId,
    String projectId,
    String walletId,
  ) async {
    final task = getTasks(projectId).where((t) => t.id == taskId).firstOrNull;
    if (task == null || task.isPaid) return;
    await updateTask(task.copyWith(isPaid: true, paymentMethodId: walletId));
  }

  /// Takes back [markTaskPaid]: the task is unpaid again, as it was in
  /// [before], and saving it removes the income it created.
  Future<void> undoPaid(ProjectTask before) async {
    final current = getTasks(
      before.projectId,
    ).where((t) => t.id == before.id).firstOrNull;
    if (current == null || !current.isPaid) return;
    // Through maps, because copyWith cannot clear the wallet.
    await updateTask(
      ProjectTask.fromMap({
        ...current.toMap(),
        'isPaid': 0,
        'paymentMethodId': before.paymentMethodId,
      }, assigneeIds: current.assigneeIds),
    );
  }

  Future<void> deleteTask(String id, String projectId) async {
    await DatabaseHelper.instance.deleteTask(id);
    await onFinancialDataChanged?.call();
    await _cancelReminders(id);
    if (_tasks.containsKey(projectId)) {
      _tasks[projectId]!.removeWhere((t) => t.id == id);
      await _refreshStats();
      notifyListeners();
    }
  }

  Future<void> refreshReminders() async {
    await NotificationService().cancelAllTaskReminders();
    for (final task in _tasks.values.expand((tasks) => tasks)) {
      await _syncTaskReminder(task);
    }
  }

  /// The due reminder needs its own ID so it never replaces the start reminder.
  static String _dueReminderId(String taskId) => '$taskId:due';

  Future<void> _cancelReminders(String taskId) async {
    await NotificationService().cancelTaskReminder(taskId);
    await NotificationService().cancelTaskReminder(_dueReminderId(taskId));
  }

  /// Reminds at 09:00 on the end date. Meetings already alert before they start.
  Future<void> _syncDueReminder(ProjectTask task) async {
    final due = task.endDate;
    if (due == null || task.type == 'meeting') {
      await NotificationService().cancelTaskReminder(_dueReminderId(task.id));
      return;
    }
    await NotificationService().scheduleTaskReminder(
      taskId: _dueReminderId(task.id),
      title: 'taskDueTodayTitle'.tr(),
      body: 'taskDueTodayBody'.tr(namedArgs: {'name': task.name}),
      when: DateTime(due.year, due.month, due.day, 9),
    );
  }

  Future<void> _syncTaskReminder(ProjectTask task) async {
    if (task.isCompleted || task.status == 'done' || task.isArchived) {
      await _cancelReminders(task.id);
      return;
    }
    await _syncDueReminder(task);
    final isMeeting = task.type == 'meeting';
    // Meetings are alerted ahead of time ([reminderOffsetMinutes] before the
    // start). Tasks keep the legacy "an hour after the start date" alert.
    final when = isMeeting
        ? task.startDate.subtract(Duration(minutes: task.reminderOffsetMinutes))
        : task.startDate.add(Duration(minutes: task.reminderOffsetMinutes));
    await NotificationService().scheduleTaskReminder(
      taskId: task.id,
      title: isMeeting ? 'meetingReminderTitle'.tr() : 'taskDueReminderTitle'.tr(),
      body: isMeeting
          ? 'meetingReminderBody'.tr(
              namedArgs: {
                'name': task.name,
                'time': DateFormat('HH:mm', 'en').format(task.startDate),
              },
            )
          : 'taskDueReminderBody'.tr(namedArgs: {'name': task.name}),
      when: when,
    );
  }

  /// Adds the running stretch to the recorded time. Hourly tasks are repriced,
  /// except paid ones: their price has already been collected.
  ProjectTask _stopTimer(ProjectTask task, DateTime now) {
    final elapsed = now.difference(task.lastStartTime ?? now).inSeconds;
    final timeSpent = task.timeSpentInSeconds + elapsed;
    return task.copyWith(
      timeSpentInSeconds: timeSpent,
      cost: task.earnsByTime ? task.earnedIn(timeSpent) : task.cost,
      isTimerRunning: false,
      timerEndAt: now,
    );
  }

  Future<void> toggleTaskTimer(String taskId, String projectId) async {
    final tasks = _tasks[projectId];
    if (tasks == null) return;

    final index = tasks.indexWhere((t) => t.id == taskId);
    if (index == -1) return;

    final task = tasks[index];
    final now = DateTime.now();
    ProjectTask updatedTask;

    if (task.isTimerRunning) {
      updatedTask = _stopTimer(task, now);
    } else {
      updatedTask = task.copyWith(
        isTimerRunning: true,
        lastStartTime: now,
        timerStartAt: task.timerStartAt ?? now,
      );
    }

    await updateTask(updatedTask);
  }
}

/// Cached task aggregates (non-archived tasks), refreshed from SQL.
class _TaskStats {
  const _TaskStats({
    required this.total,
    required this.completed,
    required this.pending,
    required this.inProgress,
    required this.totalEarnings,
    required this.paidEarnings,
  });

  static const empty = _TaskStats(
    total: 0,
    completed: 0,
    pending: 0,
    inProgress: 0,
    totalEarnings: 0,
    paidEarnings: 0,
  );

  final int total;
  final int completed;
  final int pending;
  final int inProgress;
  final double totalEarnings;
  final double paidEarnings;
}
