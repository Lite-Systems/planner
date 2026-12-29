import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

import '../../models/project_task.dart';
import '../utils/timer_ticker.dart';

String _two(int value) => value.toString().padLeft(2, '0');

/// `HH:MM:SS`, for clocks that count.
String formatClock(int seconds) =>
    '${_two(seconds ~/ 3600)}:${_two(seconds ~/ 60 % 60)}:${_two(seconds % 60)}';

/// `H:MM`, for recorded time that stands still.
String formatHoursMinutes(int seconds) =>
    '${seconds ~/ 3600}:${_two(seconds ~/ 60 % 60)}';

/// A length in hours, such as `1.5h`.
String formatHours(double hours) => 'hoursShort'.tr(
  args: [hours.toStringAsFixed(hours == hours.roundToDouble() ? 0 : 1)],
);

/// Gives [builder] the task's recorded seconds. While its timer runs, only
/// this widget rebuilds each second, through [TimerTicker].
class TaskSeconds extends StatefulWidget {
  const TaskSeconds({super.key, required this.task, required this.builder});

  final ProjectTask task;
  final Widget Function(BuildContext context, int seconds) builder;

  @override
  State<TaskSeconds> createState() => _TaskSecondsState();
}

class _TaskSecondsState extends State<TaskSeconds> {
  bool _attached = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TaskSeconds oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    if (_attached) TimerTicker.instance.release();
    super.dispose();
  }

  /// Holds the shared ticker only while this task's timer runs. The ticker
  /// stops itself once the last holder lets go.
  void _sync() {
    if (widget.task.isTimerRunning == _attached) return;
    _attached = widget.task.isTimerRunning;
    _attached ? TimerTicker.instance.acquire() : TimerTicker.instance.release();
  }

  int get _seconds {
    final task = widget.task;
    var seconds = task.timeSpentInSeconds;
    if (task.isTimerRunning && task.lastStartTime != null) {
      seconds += DateTime.now().difference(task.lastStartTime!).inSeconds;
    }
    return seconds < 0 ? 0 : seconds;
  }

  @override
  Widget build(BuildContext context) => widget.task.isTimerRunning
      ? ValueListenableBuilder<int>(
          valueListenable: TimerTicker.instance.tick,
          builder: (context, _, _) => widget.builder(context, _seconds),
        )
      : widget.builder(context, _seconds);
}

/// [TaskSeconds] as a counting clock.
class TaskElapsed extends StatelessWidget {
  const TaskElapsed({super.key, required this.task, required this.builder});

  final ProjectTask task;
  final Widget Function(BuildContext context, String elapsed) builder;

  @override
  Widget build(BuildContext context) => TaskSeconds(
    task: task,
    builder: (context, seconds) => builder(context, formatClock(seconds)),
  );
}
