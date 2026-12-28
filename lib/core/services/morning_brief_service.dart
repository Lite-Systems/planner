import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

import '../../providers/locale_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../utils/morning_brief.dart';
import 'notification_service.dart';

/// One-line notification text: counts only, never amounts. With app lock on,
/// nothing about the day is shown outside the app.
String morningBriefText(MorningBrief brief, {required bool protected}) {
  if (protected) return 'morningBriefReady'.tr();
  String count(String key, int value) => '${key.tr()}: $value';
  return [
    if (brief.dueToday.isNotEmpty)
      count('morningBriefDueToday', brief.dueToday.length),
    if (brief.overdue.isNotEmpty) count('overdue', brief.overdue.length),
    if (brief.meetings.isNotEmpty)
      '${'morningBriefFirstMeeting'.tr()}: '
          '${DateFormat('HH:mm', 'en').format(brief.meetings.first.startDate)}',
    if (brief.runningTimers.isNotEmpty)
      count('activeTimers', brief.runningTimers.length),
    if (brief.awaitingPayment.isNotEmpty)
      count('morningBriefAwaitingPayment', brief.awaitingPayment.length),
  ].join(' · ');
}

/// Keeps the next week of brief notifications in step with the user's data.
/// The app does no background work, so each day's text is prepared ahead.
class MorningBriefService {
  MorningBriefService({
    required this.settings,
    required this.projects,
    required this.locale,
    this.clock = DateTime.now,
  }) {
    if (!NotificationService.isSupported) return;
    for (final source in _sources) {
      source.addListener(_schedule);
    }
    _lifecycle = AppLifecycleListener(onResume: _schedule);
  }

  final SettingsProvider settings;
  final ProjectProvider projects;
  final LocaleProvider locale;
  final DateTime Function() clock;

  AppLifecycleListener? _lifecycle;
  Timer? _debounce;
  String? _lastPlan;
  bool _started = false;
  bool _pending = false;
  bool _disposed = false;
  Future<void>? _writing;

  List<ChangeNotifier> get _sources => [settings, projects, locale];

  void _schedule() {
    // Until the first refresh the task list is empty; syncing then would
    // cancel briefs that are still correct.
    if (_disposed || !_started) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _sync);
  }

  /// Call once data is loaded, and after anything cancels all notifications.
  Future<void> refresh() {
    _started = true;
    _lastPlan = null;
    return _sync();
  }

  Future<void> _sync() async {
    if (!NotificationService.isSupported || _disposed) return;
    _debounce?.cancel();
    if (!settings.areSettingsLoaded || !trExists('morningBrief')) {
      // Startup: settings or translations are still loading.
      _debounce = Timer(const Duration(seconds: 1), _sync);
      return;
    }
    _pending = true;
    if (_writing != null) return _writing;
    final writing = _writePending();
    _writing = writing;
    try {
      await writing;
    } finally {
      _writing = null;
    }
  }

  Future<void> _writePending() async {
    while (_pending && !_disposed) {
      _pending = false;
      final title = 'morningBrief'.tr();
      final briefs = _upcoming();
      final plan = '$title|$briefs';
      if (plan == _lastPlan) continue;
      _lastPlan = plan;
      await NotificationService().cancelMorningBriefs();
      for (final (time, body) in briefs) {
        await NotificationService().scheduleMorningBrief(
          title: title,
          body: body,
          when: time,
        );
      }
    }
  }

  List<(DateTime, String)> _upcoming() {
    if (!settings.morningBriefEnabled) return const [];
    final tasks = projects.projects
        .expand((project) => projects.getTasks(project.id))
        .toList();
    final briefs = <(DateTime, String)>[];
    for (final when in nextBriefTimes(
      now: clock(),
      days: settings.morningBriefDays,
      minutes: settings.morningBriefMinutes,
    )) {
      final brief = buildMorningBrief(tasks: tasks, now: when);
      if (brief.isEmpty) continue;
      briefs.add((
        when,
        morningBriefText(brief, protected: settings.isBiometricEnabled),
      ));
    }
    return briefs;
  }

  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _lifecycle?.dispose();
    if (!NotificationService.isSupported) return;
    for (final source in _sources) {
      source.removeListener(_schedule);
    }
  }
}
