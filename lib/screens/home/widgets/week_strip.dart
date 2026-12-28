import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/day_plan.dart';
import '../../../providers/project_provider.dart';

/// The week of the chosen [day], with a dot under days that have open work.
/// Arrows and swipes move by a week.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.day,
    required this.today,
    required this.onSelect,
  });

  final DateTime day;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final start = weekStartOf(day);
    final openWork = context.select<ProjectProvider, int>(
      (p) => openWorkInWeek(
        p.projects.expand((x) => p.getTasks(x.id)),
        start,
        now: today,
      ),
    );
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ColoredBox(
      color: AppColors.plum,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: GestureDetector(
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity.abs() < 200) return;
              // Dragging the week away brings in the one behind it.
              final forward = (velocity < 0) != rtl;
              onSelect(addDays(day, forward ? 7 : -7));
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Row(
                children: [
                  _WeekButton(
                    key: const ValueKey('week-previous'),
                    icon: CupertinoIcons.chevron_back,
                    label: 'previousWeek'.tr(),
                    onTap: () => onSelect(addDays(day, -7)),
                  ),
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: _Day(
                        date: addDays(start, i),
                        selected: DateUtils.isSameDay(addDays(start, i), day),
                        today: DateUtils.isSameDay(addDays(start, i), today),
                        hasWork: openWork & 1 << i != 0,
                        onSelect: onSelect,
                      ),
                    ),
                  _WeekButton(
                    key: const ValueKey('week-next'),
                    icon: CupertinoIcons.chevron_forward,
                    label: 'nextWeek'.tr(),
                    onTap: () => onSelect(addDays(day, 7)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekButton extends StatelessWidget {
  const _WeekButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(30, 64),
    onPressed: onTap,
    child: Icon(
      icon,
      size: 18,
      color: AppColors.onPlumMuted,
      semanticLabel: label,
    ),
  );
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.selected,
    required this.today,
    required this.hasWork,
    required this.onSelect,
  });

  final DateTime date;
  final bool selected;
  final bool today;
  final bool hasWork;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final color = selected ? AppColors.plum : AppColors.onPlum;
    TextStyle style(double size, FontWeight weight) => TextStyle(
      fontFamily: AppText.family,
      fontSize: size,
      height: 1.35,
      fontWeight: weight,
      color: color,
    );
    return Semantics(
      button: true,
      selected: selected,
      label: [
        DateFormat.MMMMEEEEd(locale).format(date),
        if (today) 'today'.tr(),
        if (hasWork) 'dayHasWork'.tr(),
      ].join(', '),
      excludeSemantics: true,
      onTap: () => onSelect(date),
      child: CupertinoButton(
        key: ValueKey('day-${date.year}-${date.month}-${date.day}'),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
        minimumSize: const Size(0, 64),
        borderRadius: BorderRadius.circular(14),
        color: selected
            ? AppColors.onPlum
            : today
            ? AppColors.onPlum.withValues(alpha: 0.14)
            : null,
        onPressed: () => onSelect(date),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  DateFormat.E(locale).format(date),
                  style: style(12, FontWeight.w400),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  DateFormat.d(locale).format(date),
                  style: style(19, FontWeight.w700),
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasWork ? color : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
