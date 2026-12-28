import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() {
    return _instance;
  }

  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _initialization;

  Future<void> init() async {
    await _ensureInitialized();
  }

  /// The platforms configured in [_initialize].
  static bool get isSupported =>
      !kIsWeb &&
      {
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }.contains(defaultTargetPlatform);

  Future<bool> _ensureInitialized() async {
    // Optional reminders must not stop task saves on a platform with no
    // configured notification backend.
    if (!isSupported) return false;
    final initialization = _initialization ??= _initialize();
    try {
      await initialization;
      return true;
    } catch (error) {
      if (identical(_initialization, initialization)) _initialization = null;
      _logFailure('initialization', error);
      return false;
    }
  }

  Future<void> _initialize() async {
    await _configureLocalTimeZone();

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
          requestSoundPermission: true,
          requestBadgePermission: true,
          requestAlertPermission: true,
        );

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
          macOS: initializationSettingsIOS,
        );

    await _notificationsPlugin.initialize(settings: initializationSettings);

    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  Future<void> showNotification({
    required String title,
    required String body,
    int id = 0,
  }) => _runSafely(
    'show',
    () => _notificationsPlugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _details,
    ),
  );

  /// Android 12+ gates exact alarms behind a setting; other platforms always
  /// deliver on time.
  static bool get needsExactPermission =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  AndroidFlutterLocalNotificationsPlugin? get _android => _notificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<bool> canScheduleExact() async {
    if (!needsExactPermission) return true;
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (error) {
      _logFailure('exact alarm check', error);
      return false;
    }
  }

  /// Opens the system setting. Read [canScheduleExact] when the app resumes:
  /// the user may come back without answering.
  Future<void> requestExactPermission() => _runSafely(
    'exact alarm request',
    () async => _android?.requestExactAlarmsPermission(),
  );

  /// Exact alarms throw without the permission, so fall back to a delivery
  /// window, which Android can stretch to an hour.
  Future<AndroidScheduleMode> _scheduleMode() async => await canScheduleExact()
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  /// Schedules a reminder to fire at [when]. Callers compute the
  /// moment (task reminders fire an hour after start; meeting reminders fire
  /// a user-selected delay **before** the meeting time).
  Future<void> scheduleTaskReminder({
    required String taskId,
    required String title,
    required String body,
    required DateTime when,
  }) => _runSafely('schedule task reminder', () async {
    await _notificationsPlugin.cancel(id: _idForTask(taskId));
    if (!when.isAfter(DateTime.now())) return;

    await _notificationsPlugin.zonedSchedule(
      id: _idForTask(taskId),
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: _details,
      androidScheduleMode: await _scheduleMode(),
    );
  });

  /// One slot per weekday. Negative, so it never meets a task's ID.
  static int _briefId(int weekday) => -weekday;

  Future<void> scheduleMorningBrief({
    required String title,
    required String body,
    required DateTime when,
  }) => _runSafely('schedule morning brief', () async {
    if (!when.isAfter(DateTime.now())) return;
    await _notificationsPlugin.zonedSchedule(
      id: _briefId(when.weekday),
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: _details,
      androidScheduleMode: await _scheduleMode(),
    );
  });

  Future<void> cancelMorningBriefs() =>
      _runSafely('cancel morning briefs', () async {
        for (var day = DateTime.monday; day <= DateTime.sunday; day++) {
          await _notificationsPlugin.cancel(id: _briefId(day));
        }
      });

  /// Clears every notification, morning briefs included.
  Future<void> cancelAllTaskReminders() =>
      _runSafely('clear reminders', _notificationsPlugin.cancelAll);

  Future<void> cancelTaskReminder(String taskId) => _runSafely(
    'cancel task reminder',
    () => _notificationsPlugin.cancel(id: _idForTask(taskId)),
  );

  /// Mirrors the OS timezone into the `tz` database. The timezone package
  /// defaults to UTC, so without this every scheduled alert fires at the UTC
  /// wall clock — the classic "scheduled notification never shows / shows
  /// hours late" failure.
  Future<void> _configureLocalTimeZone() async {
    if (kIsWeb) return;
    tzdata.initializeTimeZones();
    if (!kIsWeb &&
        !{TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS}
            .contains(defaultTargetPlatform)) {
      return;
    }
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (error) {
      _logFailure('configure local timezone', error);
    }
  }

  Future<void> _runSafely(
    String operation,
    Future<void> Function() action,
  ) async {
    // macOS's native content builder requires presentation defaults written by
    // initialize. Calling it earlier traps in Swift, beyond Dart try/catch.
    if (!await _ensureInitialized()) return;
    try {
      await action();
    } catch (error) {
      // Reminder failures are optional side effects, never database save errors.
      _logFailure(operation, error);
    }
  }

  void _logFailure(String operation, Object error) => developer.log(
    'Local notification $operation failed '
    '(${error is PlatformException ? error.code : error.runtimeType}).',
    name: 'NotificationService',
  );

  int _idForTask(String taskId) => taskId.hashCode.abs() % 2147483647;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'planner_channel',
      'Smart Planner Notifications',
      importance: Importance.max,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );
}
