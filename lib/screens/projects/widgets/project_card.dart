import 'dart:io';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/icon_utils.dart';
import 'package:planner/models/project.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';

class ProjectCard extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;
  final bool selected;

  const ProjectCard({
    super.key,
    required this.project,
    required this.onTap,
    this.selected = false,
  });

  static const _coverSize = 52.0;
  static const _coverRadius = BorderRadius.all(Radius.circular(14));

  @override
  Widget build(BuildContext context) {
    final isArchived = project.status == 'archived';
    context.select<SettingsProvider, (bool, String)>(
      (s) => (s.hideAmounts, s.currency),
    );
    final settings = context.read<SettingsProvider>();

    return _HoverCard(
      selected: selected,
      onTap: onTap,
      child: Consumer<ProjectProvider>(
        builder: (context, provider, _) {
          final tasks = provider
              .getTasks(project.id)
              .where((t) => !t.isArchived)
              .toList();
          final total = tasks.length;
          final done = tasks.where((t) => t.isDone).length;
          final progress = total == 0 ? 0.0 : done / total;
          var unpaid = 0.0;
          for (final task in tasks) {
            if (!task.isPaid) {
              unpaid += settings.convert(task.cost, task.currency);
            }
          }
          final now = DateTime.now();
          final overdue =
              project.endDate != null &&
              !isArchived &&
              progress < 1 &&
              project.endDate!.isBefore(DateTime(now.year, now.month, now.day));

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _cover(context),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(context).copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            height: 1.25,
                          ),
                        ),
                        if (project.customer != null &&
                            project.customer!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                CupertinoIcons.person_crop_circle,
                                size: 13,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  project.customer!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption(context).copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (project.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            project.description,
                            style: AppText.bodySecondary(context),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppBadge(
                    label: isArchived
                        ? 'archived'.tr()
                        : (total > 0 && progress >= 1
                              ? 'done'.tr()
                              : 'active'.tr()),
                    color: isArchived
                        ? AppColors.secondaryLabel(context)
                        : (total > 0 && progress >= 1
                              ? AppColors.success
                              : AppColors.info),
                    dot: true,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      total == 0
                          ? 'noTasksYet'.tr()
                          : '$done/$total ${'tasks'.tr()}',
                      style: AppText.caption(context),
                    ),
                  ),
                  if (total > 0)
                    Text(
                      '${(progress * 100).round()}%',
                      style: AppText.caption(context).copyWith(
                        fontWeight: FontWeight.w800,
                        color: progress >= 1
                            ? AppColors.success
                            : AppColors.primary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              AppProgressBar(value: progress, height: 6),
              if (project.endDate != null || unpaid > 0) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (project.endDate != null)
                      AppBadge(
                        icon: overdue
                            ? CupertinoIcons.exclamationmark_circle
                            : CupertinoIcons.calendar,
                        label:
                            '${(overdue ? 'overdue' : 'dueOn').tr()} · ${DateFormat.yMMMd(context.locale.toString()).format(project.endDate!)}',
                        color: overdue
                            ? AppColors.danger
                            : AppColors.secondaryLabel(context),
                      ),
                    if (unpaid > 0)
                      AppBadge(
                        icon: CupertinoIcons.clock,
                        label:
                            '${'unpaid'.tr()} · ${settings.formatMoney(unpaid)}',
                        color: AppColors.warning,
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _cover(BuildContext context) {
    if (project.usesIconCover) {
      return Container(
        width: _coverSize,
        height: _coverSize,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [AppColors.primaryLight, AppColors.primary],
          ),
          borderRadius: _coverRadius,
        ),
        child: Center(
          child: FaIcon(
            IconUtils.getIconData(project.icon ?? 0xe19f),
            color: CupertinoColors.white,
            size: 24,
          ),
        ),
      );
    }

    if (project.imagePath != null) {
      final px = (_coverSize * MediaQuery.devicePixelRatioOf(context)).round();
      return ClipRRect(
        borderRadius: _coverRadius,
        child: Image.file(
          File(project.imagePath!),
          width: _coverSize,
          height: _coverSize,
          cacheWidth: px,
          cacheHeight: px,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          fit: BoxFit.cover,
          errorBuilder: (_, e, s) => _placeholder(context),
        ),
      );
    }

    return _placeholder(context);
  }

  Widget _placeholder(BuildContext context) {
    return Container(
      width: _coverSize,
      height: _coverSize,
      decoration: BoxDecoration(
        color: AppColors.elevatedBackground(context),
        borderRadius: _coverRadius,
      ),
      child: const Center(
        child: FaIcon(
          FontAwesomeIcons.briefcase,
          size: 24,
          color: CupertinoColors.systemGrey,
        ),
      ),
    );
  }
}

/// Card surface with a desktop hover lift and a selected (split view) state.
class _HoverCard extends StatefulWidget {
  const _HoverCard({
    required this.child,
    required this.onTap,
    required this.selected,
  });

  final Widget child;
  final VoidCallback onTap;
  final bool selected;

  @override
  State<_HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<_HoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(
                    AppColors.primary.withValues(alpha: 0.06),
                    AppColors.cardBackground(context),
                  )
                : AppColors.cardBackground(context),
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : (_hovered
                        ? AppColors.primary.withValues(alpha: 0.35)
                        : AppColors.separator(context)),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: AppShadows.card(context),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
