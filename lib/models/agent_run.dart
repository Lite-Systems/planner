/// What the assistant can be asked for. The names are saved and sent to the
/// helper, so they must not change.
enum AgentRunKind { brief, project, ask }

enum SuggestionState { open, added, dismissed }

/// A task or note the assistant proposes. It is saved in the planner only when
/// the user adds it, under this same [id], so adding it twice is not possible.
class AgentSuggestion {
  const AgentSuggestion({
    required this.id,
    required this.isTask,
    required this.name,
    this.projectId,
    this.details = '',
    this.dueDate,
    this.state = SuggestionState.open,
  });

  final String id;
  final bool isTask;
  final String name;
  final String? projectId;
  final String details;
  final DateTime? dueDate;
  final SuggestionState state;

  AgentSuggestion withState(SuggestionState state) => AgentSuggestion(
    id: id,
    isTask: isTask,
    name: name,
    projectId: projectId,
    details: details,
    dueDate: dueDate,
    state: state,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'kind': isTask ? 'task' : 'note',
    'name': name,
    'projectId': projectId,
    'details': details,
    'dueDate': dueDate?.toIso8601String(),
    'state': state.name,
  };

  /// Null for anything incomplete: the text comes from an AI agent.
  static AgentSuggestion? fromMap(Object? value) {
    if (value case {
      'id': final String id,
      'kind': final String kind,
      'name': final String name,
    } when id.isNotEmpty && name.trim().isNotEmpty) {
      final project = value['projectId'];
      final due = value['dueDate'];
      final date = due is String ? DateTime.tryParse(due) : null;
      if (kind != 'task' && kind != 'note') return null;
      if (kind == 'task' && project is! String) return null;
      if (due is String && date == null) return null;
      return AgentSuggestion(
        id: id,
        isTask: kind == 'task',
        name: name.trim(),
        projectId: project is String ? project : null,
        details: value['details'] is String ? value['details'] as String : '',
        dueDate: date,
        state: SuggestionState.values.firstWhere(
          (s) => s.name == value['state'],
          orElse: () => SuggestionState.open,
        ),
      );
    }
    return null;
  }
}

/// One request to the assistant and its result.
class AgentRun {
  const AgentRun({
    required this.id,
    required this.kind,
    required this.agent,
    required this.createdAt,
    this.status = 'done',
    this.projectIds = const [],
    this.question = '',
    this.scheduleId,
    this.finishedAt,
    this.title = '',
    this.summary = '',
    this.suggestions = const [],
    this.error,
    this.message,
  });

  final String id;
  final AgentRunKind kind;

  /// The agent's id, such as `claude`.
  final String agent;
  final DateTime createdAt;

  /// `waiting`, `running`, `done` or `failed`. Only finished runs are saved.
  final String status;
  final List<String> projectIds;
  final String question;
  final String? scheduleId;
  final DateTime? finishedAt;
  final String title;

  /// Simple Markdown.
  final String summary;
  final List<AgentSuggestion> suggestions;

  /// Why it failed: a code with its own text in the app.
  final String? error;

  /// What the agent itself said about the failure.
  final String? message;

  bool get isFinished => status == 'done' || status == 'failed';
  bool get failed => status == 'failed';

  AgentRun withSuggestion(String id, SuggestionState state) => AgentRun(
    id: this.id,
    kind: kind,
    agent: agent,
    createdAt: createdAt,
    status: status,
    projectIds: projectIds,
    question: question,
    scheduleId: scheduleId,
    finishedAt: finishedAt,
    title: title,
    summary: summary,
    error: error,
    message: message,
    suggestions: [
      for (final each in suggestions)
        each.id == id ? each.withState(state) : each,
    ],
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'kind': kind.name,
    'agent': agent,
    'createdAt': createdAt.toIso8601String(),
    'status': status,
    'projectIds': projectIds,
    'question': question,
    'scheduleId': scheduleId,
    'finishedAt': finishedAt?.toIso8601String(),
    'title': title,
    'summary': summary,
    'suggestions': [for (final each in suggestions) each.toMap()],
    'error': error,
    'message': message,
  };

  /// Reads a saved run, or one from the helper, where the answer is a map of
  /// its own under `result`.
  static AgentRun? fromMap(Object? value) {
    if (value is! Map) return null;
    final result = value['result'] is Map ? value['result'] as Map : value;
    final kind = AgentRunKind.values
        .where((k) => k.name == value['kind'])
        .firstOrNull;
    final created = DateTime.tryParse('${value['createdAt']}');
    if (kind == null || created == null || value['id'] is! String) return null;
    String text(Object? value) => value is String ? value : '';
    return AgentRun(
      id: value['id'] as String,
      kind: kind,
      agent: text(value['agent']),
      createdAt: created,
      status: text(value['status']),
      projectIds: [
        for (final id in value['projectIds'] as List? ?? const []) '$id',
      ],
      question: text(value['question']),
      scheduleId: value['scheduleId'] as String?,
      finishedAt: DateTime.tryParse('${value['finishedAt']}'),
      title: text(result['title']),
      summary: text(result['summary']),
      suggestions: [
        for (final each in result['suggestions'] as List? ?? const [])
          ?AgentSuggestion.fromMap(each),
      ],
      error: value['error'] as String?,
      message: value['message'] as String?,
    );
  }
}

/// A request that repeats on chosen weekdays.
class AgentSchedule {
  const AgentSchedule({
    required this.id,
    required this.kind,
    required this.days,
    required this.minutes,
    this.agent,
    this.projectIds = const [],
    this.question = '',
    this.enabled = true,
  });

  final String id;
  final AgentRunKind kind;

  /// Null uses the default agent.
  final String? agent;

  /// `DateTime.monday`..`sunday`.
  final Set<int> days;

  /// From local midnight.
  final int minutes;
  final List<String> projectIds;
  final String question;
  final bool enabled;

  AgentSchedule withEnabled(bool enabled) => AgentSchedule(
    id: id,
    kind: kind,
    agent: agent,
    days: days,
    minutes: minutes,
    projectIds: projectIds,
    question: question,
    enabled: enabled,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'kind': kind.name,
    'agent': agent,
    'days': days.toList()..sort(),
    'minutes': minutes,
    'projectIds': projectIds,
    'question': question,
    'enabled': enabled,
  };

  static AgentSchedule? fromMap(Object? value) {
    if (value case {
      'id': final String id,
      'kind': final String kind,
      'days': final List<Object?> days,
      'minutes': final int minutes,
    }) {
      final known = AgentRunKind.values
          .where((k) => k.name == kind)
          .firstOrNull;
      if (known == null || minutes < 0 || minutes >= 24 * 60) return null;
      return AgentSchedule(
        id: id,
        kind: known,
        agent: value['agent'] as String?,
        days: days.whereType<int>().toSet(),
        minutes: minutes,
        projectIds: [
          for (final id in value['projectIds'] as List? ?? const []) '$id',
        ],
        question: value['question'] as String? ?? '',
        enabled: value['enabled'] != false,
      );
    }
    return null;
  }
}
