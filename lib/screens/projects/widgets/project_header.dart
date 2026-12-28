import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/utils/project_summary.dart';
import '../../../core/widgets/amount_tiles.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../models/project.dart';
import '../../../models/project_task.dart';
import 'project_cover.dart';

/// The project page's one header: full name, client, progress and invoice
/// actions on plum, with the totals below. It scrolls away with the tasks.
class ProjectHeader extends StatelessWidget {
  const ProjectHeader({
    super.key,
    required this.project,
    required this.tasks,
    required this.onShare,
    required this.onPrint,
  });

  final Project project;
  final List<ProjectTask> tasks;

  /// Gets the button's place on screen, where the share sheet opens from.
  final ValueChanged<Rect?> onShare;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    final summary = summarizeTasks(tasks, settings.convert);
    final locale = context.locale.toString();
    final muted = AppText.bodySecondary(
      context,
    ).copyWith(color: AppColors.onPlumMuted);
    final customer = project.customer?.trim() ?? '';
    final description = project.description.trim();
    final facts = [
      if (customer.isNotEmpty) customer,
      if (project.endDate != null)
        '${'dueOn'.tr()}: ${DateFormat.yMMMd(locale).format(project.endDate!)}',
      if (project.status == 'archived') 'archived'.tr(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: AppColors.plum,
          child: AppLayout.constrain(
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProjectCover(project: project, size: 52),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                project.name,
                                key: const ValueKey('project-title'),
                                style: AppText.sectionTitle(context).copyWith(
                                  color: AppColors.onPlum,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            if (facts.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Wrap(
                                  spacing: 14,
                                  children: [
                                    for (final fact in facts)
                                      Text(fact, style: muted),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (summary.total == 0)
                    Text('noTasksYet'.tr(), style: muted)
                  else ...[
                    AppProgressBar(
                      value: summary.progress,
                      track: AppColors.onPlum.withValues(alpha: 0.2),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'doneOfTotal'.tr(
                        args: ['${summary.done}', '${summary.total}'],
                      ),
                      style: muted,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Builder(
                          builder: (buttonContext) => _HeaderAction(
                            buttonKey: const ValueKey('share-invoice'),
                            icon: CupertinoIcons.share,
                            label: 'shareInvoice'.tr(),
                            onTap: () {
                              final box =
                                  buttonContext.findRenderObject()
                                      as RenderBox?;
                              onShare(
                                box == null || !box.hasSize
                                    ? null
                                    : box.localToGlobal(Offset.zero) & box.size,
                              );
                            },
                          ),
                        ),
                        _HeaderAction(
                          buttonKey: const ValueKey('print-invoice'),
                          icon: CupertinoIcons.printer,
                          label: 'printInvoice'.tr(),
                          onTap: onPrint,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            maxWidth: 880,
          ),
        ),
        if (summary.cost > 0)
          AppLayout.constrain(
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: AmountTiles(
                keyPrefix: 'project-total',
                minTileWidth: 104,
                tiles: [
                  AmountTile(
                    id: 'cost',
                    label: 'totalCost'.tr(),
                    amount: settings.formatMoney(summary.cost),
                  ),
                  AmountTile(
                    id: 'paid',
                    label: 'paid'.tr(),
                    amount: settings.formatMoney(summary.paid),
                    color: AppColors.success,
                  ),
                  AmountTile(
                    id: 'unpaid',
                    label: 'unpaid'.tr(),
                    amount: settings.formatMoney(summary.unpaid),
                  ),
                ],
              ),
            ),
            maxWidth: 880,
          ),
      ],
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    key: buttonKey,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    minimumSize: const Size(44, 44),
    color: AppColors.onPlum.withValues(alpha: 0.14),
    borderRadius: BorderRadius.circular(AppRadius.md),
    onPressed: onTap,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: AppColors.onPlum),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: AppText.body(
              context,
            ).copyWith(color: AppColors.onPlum, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
