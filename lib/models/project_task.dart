import 'dart:convert';

class ProjectTask {
  final String id;
  final String projectId;
  final String name;
  final String details;
  final List<String> attachments;
  final DateTime startDate;
  final DateTime? endDate;
  final double cost;
  final String currency;
  final bool isCompleted;
  final String status;
  final String type; // 'newFeature', 'bug', 'enhancement'
  final List<Map<String, dynamic>> subTasks;
  final bool isPaid;
  final String? paymentMethodId;
  final int timeSpentInSeconds;
  final bool isTimerRunning;
  final DateTime? lastStartTime;
  final DateTime? timerStartAt;
  final DateTime? timerEndAt;
  final bool isArchived;

  final double estimatedTime;
  final double hourlyRate;

  /// Minutes after [startDate] the local notification fires. Shared by normal
  /// task reminders (60 = the legacy "an hour after start" behavior) and
  /// meeting reminders, where the offset becomes user-configurable.
  final int reminderOffsetMinutes;

  /// Member IDs tagged on this task (runtime; persisted in task_assignees).
  final List<String> assigneeIds;

  bool get isDone => isCompleted || status == 'done';

  /// Recorded seconds for [hours] and [minutes] typed in the editor, which
  /// hides seconds: unchanged fields keep the exact recorded time.
  int recordedSecondsFor(int hours, int minutes) {
    final unchanged =
        hours == timeSpentInSeconds ~/ 3600 &&
        minutes == (timeSpentInSeconds % 3600) ~/ 60;
    return unchanged ? timeSpentInSeconds : hours * 3600 + minutes * 60;
  }

  /// Whether recorded time sets the price: hourly work nobody has paid yet.
  bool get earnsByTime => hourlyRate > 0 && !isPaid;

  /// The price of [seconds] of work, to the cent. Pausing saves this as the
  /// cost, so what the meter shows is what the task ends up costing.
  double earnedIn(int seconds) =>
      double.parse((seconds / 3600.0 * hourlyRate).toStringAsFixed(2));

  bool get canArchive => isDone && isPaid && !isArchived;

  ProjectTask({
    required this.id,
    required this.projectId,
    required this.name,
    required this.details,
    required this.attachments,
    required this.startDate,
    this.endDate,
    required this.cost,
    this.currency = 'USD',
    this.isCompleted = false,
    this.status = 'toDo',
    this.type = 'newFeature',
    this.subTasks = const [],
    this.isPaid = false,
    this.paymentMethodId,
    this.timeSpentInSeconds = 0,
    this.isTimerRunning = false,
    this.lastStartTime,
    this.timerStartAt,
    this.timerEndAt,
    this.estimatedTime = 0.0,
    this.hourlyRate = 0.0,
    this.reminderOffsetMinutes = 60,
    this.isArchived = false,
    this.assigneeIds = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'projectId': projectId,
      'name': name,
      'details': details,
      'attachments': jsonEncode(attachments),
      'startDate': startDate.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'cost': cost,
      'currency': currency,
      'isCompleted': isCompleted ? 1 : 0,
      'status': status,
      'type': type,
      'subTasks': jsonEncode(subTasks),
      'isPaid': isPaid ? 1 : 0,
      'paymentMethodId': paymentMethodId,
      'timeSpentInSeconds': timeSpentInSeconds,
      'isTimerRunning': isTimerRunning ? 1 : 0,
      'lastStartTime': lastStartTime?.toIso8601String(),
      'timerStartAt': timerStartAt?.toIso8601String(),
      'timerEndAt': timerEndAt?.toIso8601String(),
      'estimatedTime': estimatedTime,
      'hourlyRate': hourlyRate,
      'reminderOffsetMinutes': reminderOffsetMinutes,
      'isArchived': isArchived ? 1 : 0,
    };
  }

  factory ProjectTask.fromMap(
    Map<String, dynamic> map, {
    List<String> assigneeIds = const [],
  }) {
    return ProjectTask(
      id: map['id'],
      projectId: map['projectId'],
      name: map['name'],
      details: map['details'],
      attachments: List<String>.from(jsonDecode(map['attachments'] ?? '[]')),
      startDate: DateTime.parse(map['startDate']),
      endDate: map['endDate'] != null ? DateTime.parse(map['endDate']) : null,
      cost: map['cost'],
      currency: map['currency'] ?? 'USD',
      isCompleted: map['isCompleted'] == 1,
      status: _normalizeStatus(map['status']),
      type: map['type'] ?? 'newFeature',
      subTasks: List<Map<String, dynamic>>.from(
        jsonDecode(map['subTasks'] ?? '[]'),
      ),
      isPaid: map['isPaid'] == 1,
      paymentMethodId: map['paymentMethodId'],
      timeSpentInSeconds: map['timeSpentInSeconds'] ?? 0,
      isTimerRunning: map['isTimerRunning'] == 1,
      lastStartTime: map['lastStartTime'] != null
          ? DateTime.parse(map['lastStartTime'])
          : null,
      timerStartAt: map['timerStartAt'] != null
          ? DateTime.parse(map['timerStartAt'])
          : null,
      timerEndAt: map['timerEndAt'] != null
          ? DateTime.parse(map['timerEndAt'])
          : null,
      estimatedTime: map['estimatedTime'] ?? 0.0,
      hourlyRate: map['hourlyRate'] ?? 0.0,
      reminderOffsetMinutes: map['reminderOffsetMinutes'] ?? 60,
      isArchived: map['isArchived'] == 1,
      assigneeIds: assigneeIds,
    );
  }

  static String _normalizeStatus(dynamic raw) {
    final status = raw?.toString() ?? 'toDo';
    return status == 'todo' ? 'toDo' : status;
  }

  ProjectTask copyWith({
    String? id,
    String? projectId,
    String? name,
    String? details,
    List<String>? attachments,
    DateTime? startDate,
    DateTime? endDate,
    double? cost,
    String? currency,
    bool? isCompleted,
    String? status,
    String? type,
    List<Map<String, dynamic>>? subTasks,
    bool? isPaid,
    String? paymentMethodId,
    int? timeSpentInSeconds,
    bool? isTimerRunning,
    DateTime? lastStartTime,
    DateTime? timerStartAt,
    DateTime? timerEndAt,
    double? estimatedTime,
    double? hourlyRate,
    int? reminderOffsetMinutes,
    bool? isArchived,
    List<String>? assigneeIds,
  }) {
    return ProjectTask(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      name: name ?? this.name,
      details: details ?? this.details,
      attachments: attachments ?? this.attachments,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      cost: cost ?? this.cost,
      currency: currency ?? this.currency,
      isCompleted: isCompleted ?? this.isCompleted,
      status: status ?? this.status,
      type: type ?? this.type,
      subTasks: subTasks ?? this.subTasks,
      isPaid: isPaid ?? this.isPaid,
      paymentMethodId: paymentMethodId ?? this.paymentMethodId,
      timeSpentInSeconds: timeSpentInSeconds ?? this.timeSpentInSeconds,
      isTimerRunning: isTimerRunning ?? this.isTimerRunning,
      lastStartTime: lastStartTime ?? this.lastStartTime,
      timerStartAt: timerStartAt ?? this.timerStartAt,
      timerEndAt: timerEndAt ?? this.timerEndAt,
      estimatedTime: estimatedTime ?? this.estimatedTime,
      hourlyRate: hourlyRate ?? this.hourlyRate,
      reminderOffsetMinutes: reminderOffsetMinutes ?? this.reminderOffsetMinutes,
      isArchived: isArchived ?? this.isArchived,
      assigneeIds: assigneeIds ?? this.assigneeIds,
    );
  }
}
