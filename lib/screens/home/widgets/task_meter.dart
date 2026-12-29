import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/widgets/task_elapsed.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';
import 'day_items.dart';

/// Where the ruler ends and how far apart its marks are, in hours.
typedef MeterScale = ({double max, double step});

/// A ruler with round marks that fits [hours], from two to five steps long.
MeterScale meterScaleFor(double hours) {
  final need = math.max(hours, 0.5);
  var step = need <= 1.5 ? 0.5 : 1.0;
  while (need > step * 5) {
    step *= 2;
  }
  // Rounding in the division must not add an empty step.
  final steps = math.max(2, (need / step - 1e-6).ceil());
  return (max: steps * step, step: step);
}

/// The task being worked on, or the one to start next: its time and what that
/// time earned, on one ruler. The one bold element of Today.
class TaskMeter extends StatelessWidget {
  const TaskMeter({super.key, required this.task, required this.onOpen});

  final ProjectTask task;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    // Its numbers change every second and the page around it does not.
    child: LayoutBuilder(
      builder: (context, constraints) =>
          _card(context, wide: constraints.maxWidth >= 480),
    ),
  );

  Widget _card(BuildContext context, {required bool wide}) {
    final running = task.isTimerRunning;
    final muted = AppText.body(
      context,
    ).copyWith(fontSize: 14, color: AppColors.onMeterMuted(context));
    return Container(
      padding: wide
          ? const EdgeInsets.fromLTRB(32, 26, 32, 26)
          : const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.meter(context),
        borderRadius: BorderRadius.circular(
          wide ? AppRadius.xxl : AppRadius.xl,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: running ? AppColors.live : null,
                  border: running
                      ? null
                      : Border.all(
                          color: AppColors.onMeterMuted(context),
                          width: 2,
                        ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  (running
                          ? 'workingOnNow'
                          : task.timeSpentInSeconds > 0
                          ? 'timerPaused'
                          : 'nextUp')
                      .tr(),
                  style: running
                      ? muted.copyWith(color: AppColors.onMeter)
                      : muted,
                ),
              ),
            ],
          ),
          CupertinoButton(
            padding: const EdgeInsets.only(top: 6),
            minimumSize: const Size(44, 44),
            onPressed: onOpen,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                task.name,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppText.sectionTitle(context).copyWith(
                  fontSize: wide ? 24 : 21,
                  height: 1.3,
                  color: AppColors.onMeter,
                ),
              ),
            ),
          ),
          Text(
            projectNameOf(context, task.projectId),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
          const SizedBox(height: 16),
          _Figures(task: task, wide: wide),
          const SizedBox(height: 14),
          _Ruler(task: task),
          const SizedBox(height: 14),
          _actions(context, muted, wide: wide),
        ],
      ),
    );
  }

  Widget _actions(BuildContext context, TextStyle muted, {required bool wide}) {
    final running = task.isTimerRunning;
    final timer = TaskActionButton(
      buttonKey: ValueKey('now-timer-${task.id}'),
      icon: running ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
      label: (running ? 'pauseTimer' : 'startTimer').tr(),
      background: running ? AppColors.live : AppColors.onMeter,
      foreground: running ? AppColors.onLive : AppColors.meterFill.color,
      onTap: () => context.read<ProjectProvider>().toggleTaskTimer(
        task.id,
        task.projectId,
      ),
    );
    final done = TaskActionButton(
      buttonKey: ValueKey('now-done-${task.id}'),
      icon: CupertinoIcons.checkmark,
      label: 'done'.tr(),
      semanticLabel: 'markTaskDone'.tr(),
      background: AppColors.meterLine(context),
      foreground: AppColors.onMeter,
      onTap: () => changeTaskStatus(context, task, 'done'),
    );
    final rest = task.estimatedTime > 0
        ? _Rest(task: task, style: muted, atEnd: wide)
        : null;
    if (wide) {
      return Row(
        children: [
          Expanded(
            flex: 3,
            child: Wrap(spacing: 10, runSpacing: 10, children: [timer, done]),
          ),
          if (rest != null) ...[
            const SizedBox(width: 16),
            Expanded(flex: 2, child: rest),
          ],
        ],
      );
    }
    // Two equal buttons while their words fit side by side.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (rest != null) ...[rest, const SizedBox(height: 12)],
        if (large) ...[
          timer,
          const SizedBox(height: 10),
          done,
        ] else
          Row(
            children: [
              Expanded(child: timer),
              const SizedBox(width: 10),
              Expanded(child: done),
            ],
          ),
      ],
    );
  }
}

/// Another task whose timer runs at the same time, in one line.
class RunningTaskRow extends StatelessWidget {
  const RunningTaskRow({super.key, required this.task, required this.onOpen});

  final ProjectTask task;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Container(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 8, 6),
      decoration: BoxDecoration(
        color: AppColors.meter(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 6),
              minimumSize: const Size(44, 48),
              onPressed: onOpen,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(context).copyWith(
                        fontWeight: FontWeight.w500,
                        color: AppColors.onMeter,
                      ),
                    ),
                    TaskElapsed(
                      task: task,
                      builder: (context, elapsed) => Text(
                        elapsed,
                        textDirection: TextDirection.ltr,
                        semanticsLabel: '${'recordedTime'.tr()} $elapsed',
                        style: AppText.bodySecondary(context).copyWith(
                          color: AppColors.onMeterMuted(context),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CupertinoButton(
            key: ValueKey('now-timer-${task.id}'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 48),
            onPressed: () => context.read<ProjectProvider>().toggleTaskTimer(
              task.id,
              task.projectId,
            ),
            child: Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.live,
              ),
              child: Icon(
                CupertinoIcons.pause_fill,
                size: 16,
                color: AppColors.onLive,
                semanticLabel: '${'pauseTimer'.tr()}: ${task.name}',
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The clock, and beside it what the recorded time is worth.
class _Figures extends StatelessWidget {
  const _Figures({required this.task, required this.wide});

  final ProjectTask task;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 24,
      runSpacing: 4,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: TaskElapsed(
            task: task,
            builder: (context, elapsed) => Text(
              elapsed,
              key: const ValueKey('now-timer'),
              textDirection: TextDirection.ltr,
              semanticsLabel: '${'recordedTime'.tr()} $elapsed',
              style: AppText.timer(
                context,
                wide: wide,
              ).copyWith(color: AppColors.onMeter),
            ),
          ),
        ),
        if (task.earnsByTime)
          Padding(
            padding: EdgeInsets.only(bottom: wide ? 8 : 0),
            child: Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TaskSeconds(
                  task: task,
                  builder: (context, seconds) => Text(
                    settings.formatMoney(task.earnedIn(seconds), task.currency),
                    key: const ValueKey('now-earned'),
                    textDirection: TextDirection.ltr,
                    style: AppText.total(context).copyWith(
                      fontSize: 24,
                      fontWeight: FontWeight.w500,
                      color: AppColors.onMeter,
                    ),
                  ),
                ),
                Text(
                  'earnedSoFar'.tr(),
                  style: AppText.body(context).copyWith(
                    fontSize: 14,
                    color: AppColors.onMeterMuted(context),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Time left of the estimate, or how far past it the work went.
class _Rest extends StatelessWidget {
  const _Rest({required this.task, required this.style, required this.atEnd});

  final ProjectTask task;
  final TextStyle style;
  final bool atEnd;

  @override
  Widget build(BuildContext context) => TaskSeconds(
    task: task,
    builder: (context, seconds) {
      final left = (task.estimatedTime * 3600).round() - seconds;
      return Text(
        (left >= 0 ? 'leftOfEstimate' : 'overEstimate').tr(
          args: ['\u2066${formatHoursMinutes(left.abs())}\u2069'],
        ),
        key: const ValueKey('now-rest'),
        textAlign: atEnd ? TextAlign.end : TextAlign.start,
        style: style,
      );
    },
  );
}

/// The filled track over its marks. Each second moves the track only; the
/// marks are kept until the ruler itself has to grow.
class _Ruler extends StatefulWidget {
  const _Ruler({required this.task});

  final ProjectTask task;

  @override
  State<_Ruler> createState() => _RulerState();
}

class _RulerState extends State<_Ruler> {
  MeterScale? _scale;
  Widget? _marks;

  @override
  void didUpdateWidget(_Ruler oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scale = null;
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    return TaskSeconds(
      task: task,
      builder: (context, seconds) {
        final spent = seconds / 3600;
        final scale = meterScaleFor(math.max(task.estimatedTime, spent));
        if (scale != _scale) {
          _scale = scale;
          _marks = _Marks(task: task, scale: scale);
        }
        final estimate = task.estimatedTime > 0
            ? ' / ${formatHours(task.estimatedTime)}'
            : '';
        return Semantics(
          label:
              '${'recordedTime'.tr()} '
              '\u2066${formatHoursMinutes(seconds)}\u2069$estimate',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.xs),
                child: SizedBox(
                  height: 10,
                  child: ColoredBox(
                    color: AppColors.meterLine(context),
                    child: FractionallySizedBox(
                      key: const ValueKey('now-track'),
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: (spent / scale.max).clamp(0.0, 1.0),
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: task.isTimerRunning
                              ? AppColors.live
                              : AppColors.onMeterMuted(context),
                          borderRadius: BorderRadius.circular(AppRadius.xs),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _marks!,
            ],
          ),
        );
      },
    );
  }
}

/// Hours along the ruler and, under them, what that much time is worth.
class _Marks extends StatelessWidget {
  const _Marks({required this.task, required this.scale});

  final ProjectTask task;
  final MeterScale scale;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    final scaler = MediaQuery.textScalerOf(context);
    final muted = AppColors.onMeterMuted(context);
    final style = AppText.bodySecondary(context).copyWith(
      height: 1.45,
      color: AppColors.onMeter,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final steps = (scale.max / scale.step).round();
    final earns = task.earnsByTime;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final gap = width / steps;
        // Marks without room for their label keep the line only.
        final every = (scaler.scale(earns ? 48 : 34) / gap).ceil().clamp(
          1,
          steps,
        );
        final box = gap * every;
        // The amount above the ruler already names the currency.
        final named = box >= scaler.scale(84);
        String money(double hours) {
          if (settings.hideAmounts) return CurrencyHelper.hiddenMask;
          final value = NumberFormat.compact(
            locale: 'en',
          ).format(hours * task.hourlyRate);
          return named
              ? '${CurrencyHelper.normalize(task.currency)} $value'
              : value;
        }

        Widget label(int i) {
          final hours = i * scale.step;
          final (start, align) = i == 0
              ? (0.0, TextAlign.start)
              : i == steps
              ? (width - box, TextAlign.end)
              : (i * gap - box / 2, TextAlign.center);
          return Positioned.directional(
            textDirection: Directionality.of(context),
            start: start,
            top: 8,
            width: box,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  formatHours(hours),
                  textAlign: align,
                  maxLines: 1,
                  style: style,
                ),
                if (earns)
                  Text(
                    '\u2066${money(hours)}\u2069',
                    textAlign: align,
                    maxLines: 1,
                    style: style.copyWith(color: muted),
                  ),
              ],
            ),
          );
        }

        return SizedBox(
          height: 10 + scaler.scale(13) * 1.45 * (earns ? 2 : 1),
          child: Stack(
            children: [
              for (var i = 0; i <= steps; i++) ...[
                Positioned.directional(
                  textDirection: Directionality.of(context),
                  start: (i * gap).clamp(0.0, width - 1),
                  top: 4,
                  width: 1,
                  height: 5,
                  child: ColoredBox(color: muted),
                ),
                if (i % every == 0) label(i),
              ],
            ],
          ),
        );
      },
    );
  }
}
