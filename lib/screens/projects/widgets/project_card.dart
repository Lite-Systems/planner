import 'dart:io';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/icon_utils.dart';
import 'package:planner/models/project.dart';
import 'package:planner/providers/project_provider.dart';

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

  static const _coverSize = 56.0;
  static const _coverRadius = BorderRadius.all(Radius.circular(14));

  @override
  Widget build(BuildContext context) {
    final isArchived = project.status == 'archived';
    final border = selected
        ? Border.all(color: AppColors.primary, width: 1.5)
        : Border.all(color: AppColors.separator(context));
    final background = selected
        ? AppColors.primary.withValues(alpha: 0.06)
        : AppColors.cardBackground(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: border,
            boxShadow: AppShadows.card(context),
          ),
          child: Row(
            children: [
              _cover(context),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            project.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(context).copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (isArchived) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.muted.resolveFrom(context)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppRadius.xl),
                            ),
                            child: Text(
                              'archived'.tr(),
                              style: AppText.micro(context).copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.secondaryLabel(context),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (project.customer != null &&
                        project.customer!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        project.customer!,
                        style: AppText.bodySecondary(context).copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                    const SizedBox(height: 10),
                    Consumer<ProjectProvider>(
                      builder: (context, provider, _) {
                        final tasks = provider.getTasks(project.id);
                        final total = tasks.where((t) => !t.isArchived).length;
                        final done = tasks
                            .where((t) => !t.isArchived && t.isDone)
                            .length;
                        final progress = total == 0 ? 0.0 : done / total;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  total == 0
                                      ? 'noTasksYet'.tr()
                                      : '$done/$total ${'tasks'.tr()}',
                                  style: AppText.caption(context),
                                ),
                                const Spacer(),
                                if (project.endDate != null)
                                  Text(
                                    DateFormat('yyyy-MM-dd', 'en')
                                        .format(project.endDate!),
                                    style: AppText.micro(context),
                                  ),
                              ],
                            ),
                            if (total > 0) ...[
                              const SizedBox(height: 4),
                              Container(
                                height: 4,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: AppColors.elevatedBackground(context),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                child: FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: progress.clamp(0.0, 1.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: progress >= 1.0
                                          ? AppColors.success
                                          : AppColors.primary,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        );
                      },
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

  Widget _cover(BuildContext context) {
    if (project.usesIconCover) {
      return Container(
        width: _coverSize,
        height: _coverSize,
        decoration: const BoxDecoration(
          color: AppColors.primary,
          borderRadius: _coverRadius,
        ),
        child: Center(
          child: FaIcon(
            IconUtils.getIconData(project.icon ?? 0xe19f),
            color: CupertinoColors.white,
            size: 26,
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
