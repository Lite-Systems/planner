import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/day_plan.dart';
import '../../../core/utils/project_colors.dart';
import '../../../providers/project_provider.dart';

/// The week of the chosen [day], with a dot in the colour of each project that
/// has open work on a day. Arrows and swipes move by a week.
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
        colorOf: p.projectColor,
        now: today,
      ),
    );
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() < 200) return;
        // Dragging the week away brings in the one behind it.
        final forward = (velocity < 0) != rtl;
        onSelect(addDays(day, forward ? 7 : -7));
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        decoration: AppCard.container(context, radius: AppRadius.lg),
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      start == weekStartOf(today)
                          ? 'thisWeek'.tr()
                          : DateFormat.yMMMM(
                              context.locale.toString(),
                            ).format(day),
                      style: AppText.cardTitle(context),
                    ),
                  ),
                ),
                _WeekButton(
                  key: const ValueKey('week-previous'),
                  icon: CupertinoIcons.chevron_back,
                  label: 'previousWeek'.tr(),
                  onTap: () => onSelect(addDays(day, -7)),
                ),
                _WeekButton(
                  key: const ValueKey('week-next'),
                  icon: CupertinoIcons.chevron_forward,
                  label: 'nextWeek'.tr(),
                  onTap: () => onSelect(addDays(day, 7)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _Day(
                      date: addDays(start, i),
                      selected: DateUtils.isSameDay(addDays(start, i), day),
                      today: DateUtils.isSameDay(addDays(start, i), today),
                      colors: [
                        for (var c = 0; c < weekColorBits; c++)
                          if (openWork & 1 << (i * weekColorBits + c) != 0) c,
                      ],
                      onSelect: onSelect,
                    ),
                  ),
              ],
            ),
          ],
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
    minimumSize: const Size(44, 44),
    onPressed: onTap,
    child: Icon(
      icon,
      size: 18,
      color: AppColors.label.resolveFrom(context),
      semanticLabel: label,
    ),
  );
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.selected,
    required this.today,
    required this.colors,
    required this.onSelect,
  });

  final DateTime date;
  final bool selected;
  final bool today;

  /// The project colours with open work on this day.
  final List<int> colors;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final number = AppText.heading(context).copyWith(
      fontSize: 17,
      height: 1.35,
      fontWeight: selected || today ? FontWeight.w600 : FontWeight.w500,
      color: today ? AppColors.primaryText(context) : null,
    );
    return Semantics(
      button: true,
      selected: selected,
      label: [
        DateFormat.MMMMEEEEd(locale).format(date),
        if (today) 'today'.tr(),
        if (colors.isNotEmpty) 'dayHasWork'.tr(),
      ].join(', '),
      excludeSemantics: true,
      onTap: () => onSelect(date),
      child: CupertinoButton(
        key: ValueKey('day-${date.year}-${date.month}-${date.day}'),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        minimumSize: const Size(0, 68),
        borderRadius: BorderRadius.circular(AppRadius.md),
        color: selected ? AppColors.selected(context) : null,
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
                  style: AppText.micro(context).copyWith(
                    color: selected
                        ? AppColors.label.resolveFrom(context)
                        : AppColors.secondaryLabel(context),
                    height: 1.35,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: DecoratedBox(
                  // Today keeps its line on every selection.
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 2,
                        color: today
                            ? AppColors.primaryText(context)
                            : const Color(0x00000000),
                      ),
                    ),
                  ),
                  child: Text(DateFormat.d(locale).format(date), style: number),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 3,
                  children: [
                    for (final color in colors)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ProjectColors.hue(context, color),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
