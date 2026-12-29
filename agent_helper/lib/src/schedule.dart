/// A request that repeats on chosen weekdays.
class Schedule {
  const Schedule({
    required this.id,
    required this.kind,
    required this.agent,
    required this.days,
    required this.minutes,
    required this.since,
    this.lead = 0,
    this.projectIds = const [],
    this.question = '',
  });

  final String id;
  final String kind;
  final String agent;

  /// `DateTime.monday`..`sunday`.
  final Set<int> days;

  /// The time the result is wanted, from local midnight.
  final int minutes;

  /// Minutes to start before that, so the result is ready.
  final int lead;

  /// When it was made or last changed. Earlier times were never asked for.
  final DateTime since;
  final List<String> projectIds;
  final String question;

  static Schedule? parse(Object? value) {
    if (value case {
      'id': final String id,
      'kind': final String kind,
      'agent': final String agent,
      'days': final List<Object?> days,
      'minutes': final int minutes,
      'since': final String since,
    } when minutes >= 0 && minutes < 24 * 60) {
      final from = DateTime.tryParse(since);
      final lead = value['lead'];
      if (from == null) return null;
      return Schedule(
        id: id,
        kind: kind,
        agent: agent,
        days: days.whereType<int>().toSet(),
        minutes: minutes,
        since: from,
        lead: lead is int ? lead.clamp(0, 120) : 0,
        projectIds: [
          for (final id in value['projectIds'] as List? ?? const [])
            if (id is String) id,
        ],
        question: value['question'] as String? ?? '',
      );
    }
    return null;
  }

  /// How late a run may still start, for a Mac that was asleep.
  static const grace = Duration(hours: 4);

  /// The day, as yyyy-mm-dd, whose run is due at [now], or null. The day also
  /// marks a run as done, so a clock change cannot run it twice.
  String? dueDay(DateTime now) {
    // Tomorrow matters when the lead crosses midnight, yesterday when the
    // grace does.
    for (final offset in const [1, 0, -1]) {
      // Calendar arithmetic keeps the wall time across clock changes.
      final time = DateTime(
        now.year,
        now.month,
        now.day + offset,
        minutes ~/ 60,
        minutes % 60,
      );
      if (!days.contains(time.weekday) || !time.isAfter(since)) continue;
      final start = time.subtract(Duration(minutes: lead));
      if (now.isBefore(start) || now.isAfter(start.add(grace))) continue;
      return time.toIso8601String().substring(0, 10);
    }
    return null;
  }
}
