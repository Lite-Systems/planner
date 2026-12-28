import 'package:flutter/widgets.dart';

import '../../models/project_task.dart';
import '../utils/timer_ticker.dart';

/// Gives [builder] the task's recorded time as `HH:MM:SS`. While its timer
/// runs, only this widget rebuilds each second, through [TimerTicker].
class TaskElapsed extends StatefulWidget {
  const TaskElapsed({super.key, required this.task, required this.builder});

  final ProjectTask task;
  final Widget Function(BuildContext context, String elapsed) builder;

  @override
  State<TaskElapsed> createState() => _TaskElapsedState();
}

class _TaskElapsedState extends State<TaskElapsed> {
  bool _attached = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TaskElapsed oldWidget) {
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

  String get _elapsed {
    final task = widget.task;
    var seconds = task.timeSpentInSeconds;
    if (task.isTimerRunning && task.lastStartTime != null) {
      seconds += DateTime.now().difference(task.lastStartTime!).inSeconds;
    }
    if (seconds < 0) seconds = 0;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(seconds ~/ 3600)}:${two(seconds ~/ 60 % 60)}'
        ':${two(seconds % 60)}';
  }

  @override
  Widget build(BuildContext context) => widget.task.isTimerRunning
      ? ValueListenableBuilder<int>(
          valueListenable: TimerTicker.instance.tick,
          builder: (context, _, _) => widget.builder(context, _elapsed),
        )
      : widget.builder(context, _elapsed);
}
