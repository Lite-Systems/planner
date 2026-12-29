import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/utils/project_summary.dart';
import '../../../models/project.dart';
import '../../../models/project_task.dart';
import '../../home/widgets/day_items.dart' show TaskActionButton;
import 'project_card.dart';
import 'project_cover.dart';

/// The project's full name and client, with what is done most on its page.
class ProjectHeader extends StatelessWidget {
  const ProjectHeader({
    super.key,
    required this.project,
    required this.onAddTask,
    required this.onVoiceTask,
    required this.onEdit,
  });

  /// Whether the name and the buttons fit on one line of [width].
  static bool fitsOneLine(BuildContext context, double width) =>
      width >= MediaQuery.textScalerOf(context).scale(680);

  final Project project;
  final VoidCallback onAddTask;
  final VoidCallback onVoiceTask;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final customer = project.customer?.trim() ?? '';
    final facts = [
      if (customer.isNotEmpty) customer,
      if (project.status == 'archived') 'archived'.tr(),
    ];
    final quiet = AppColors.elevatedBackground(context);
    final label = AppColors.label.resolveFrom(context);
    final compact = AppLayout.of(context).isCompact;

    final title = Row(
      children: [
        ProjectCover(project: project, size: 56),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  project.name,
                  key: const ValueKey('project-title'),
                  style: AppText.pageTitle(context, wide: !compact),
                ),
              ),
              if (facts.isNotEmpty)
                Wrap(
                  spacing: 14,
                  children: [
                    for (final fact in facts)
                      Text(
                        fact,
                        style: AppText.body(
                          context,
                        ).copyWith(color: AppColors.secondaryLabel(context)),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
    final add = TaskActionButton(
      buttonKey: const ValueKey('project-add-task'),
      icon: CupertinoIcons.add,
      label: 'addTask'.tr(),
      background: AppColors.primary(context),
      foreground: AppColors.onPrimary(context),
      onTap: onAddTask,
    );
    final voice = TaskActionButton(
      buttonKey: const ValueKey('project-voice-task'),
      icon: CupertinoIcons.mic,
      label: 'voiceCreate'.tr(),
      background: quiet,
      foreground: label,
      onTap: onVoiceTask,
    );
    // Phones have it in the page's menu.
    final edit = TaskActionButton(
      buttonKey: const ValueKey('project-edit'),
      icon: CupertinoIcons.pencil,
      label: 'edit'.tr(),
      semanticLabel: 'editProject'.tr(),
      background: quiet,
      foreground: label,
      onTap: onEdit,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (fitsOneLine(context, constraints.maxWidth)) {
          return Row(
            children: [
              Expanded(child: title),
              const SizedBox(width: 24),
              Row(spacing: 10, children: [edit, voice, add]),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            const SizedBox(height: 16),
            if (compact)
              Row(
                spacing: 8,
                children: [
                  Expanded(child: add),
                  Expanded(child: voice),
                ],
              )
            else
              Wrap(spacing: 10, runSpacing: 10, children: [add, voice, edit]),
          ],
        );
      },
    );
  }
}

/// What the project costs, how much of it is paid, when it ends, and its
/// invoice.
class ProjectTotals extends StatelessWidget {
  const ProjectTotals({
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
    final end = project.endDate;
    final overdue = isProjectOverdue(project, summary, DateTime.now());
    final danger = AppColors.danger(context);
    final figures = [
      if (summary.cost > 0) ...[
        _Figure(
          key: const ValueKey('project-total-cost'),
          label: 'totalCost'.tr(),
          value: settings.formatMoney(summary.cost),
        ),
        _Figure(
          key: const ValueKey('project-total-paid'),
          label: 'paid'.tr(),
          value: settings.formatMoney(summary.paid),
        ),
        _Figure(
          key: const ValueKey('project-total-unpaid'),
          label: 'unpaid'.tr(),
          value: settings.formatMoney(summary.unpaid),
        ),
      ],
      if (end != null)
        _Figure(
          key: const ValueKey('project-total-due'),
          label: (overdue ? 'overdue' : 'dueOn').tr(),
          value: endDateText(context, end),
          color: overdue ? danger : null,
          isAmount: false,
        ),
    ];
    if (figures.isEmpty && summary.total == 0) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final least = MediaQuery.textScalerOf(context).scale(420);
            if (constraints.maxWidth >= least) {
              return Wrap(spacing: 28, runSpacing: 12, children: figures);
            }
            final half = (constraints.maxWidth - 16) / 2;
            return Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                for (final figure in figures)
                  SizedBox(width: half, child: figure),
              ],
            );
          },
        ),
        if (summary.cost > 0) ...[
          const SizedBox(height: 14),
          _PaidBar(share: summary.paid / summary.cost),
        ],
        if (summary.total > 0) ...[
          SizedBox(height: figures.isEmpty ? 0 : 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Builder(
                builder: (buttonContext) => _invoiceButton(
                  context,
                  key: 'share-invoice',
                  icon: CupertinoIcons.share,
                  label: 'shareInvoice',
                  onTap: () {
                    final box = buttonContext.findRenderObject() as RenderBox?;
                    onShare(
                      box == null || !box.hasSize
                          ? null
                          : box.localToGlobal(Offset.zero) & box.size,
                    );
                  },
                ),
              ),
              _invoiceButton(
                context,
                key: 'print-invoice',
                icon: CupertinoIcons.printer,
                label: 'printInvoice',
                onTap: onPrint,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _invoiceButton(
    BuildContext context, {
    required String key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) => TaskActionButton(
    buttonKey: ValueKey(key),
    icon: icon,
    label: label.tr(),
    background: AppColors.elevatedBackground(context),
    foreground: AppColors.label.resolveFrom(context),
    onTap: onTap,
  );
}

class _Figure extends StatelessWidget {
  const _Figure({
    super.key,
    required this.label,
    required this.value,
    this.color,
    this.isAmount = true,
  });

  final String label;
  final String value;
  final Color? color;
  final bool isAmount;

  @override
  Widget build(BuildContext context) {
    final wide = !AppLayout.of(context).isCompact;
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppText.body(
              context,
            ).copyWith(color: color ?? AppColors.secondaryLabel(context)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              textDirection: isAmount ? TextDirection.ltr : null,
              style: AppText.total(context).copyWith(
                fontSize: wide ? 26 : 22,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The paid part of the cost. The figures above say the same in words.
class _PaidBar extends StatelessWidget {
  const _PaidBar({required this.share});

  final double share;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      Widget part(Color color) => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const SizedBox(height: 12, width: double.infinity),
      );
      return Row(
        key: const ValueKey('project-paid-bar'),
        spacing: share <= 0 || share >= 1 ? 0 : 3,
        children: [
          if (share > 0)
            SizedBox(
              // The smallest payment still shows.
              width: share >= 1 ? width : (width * share).clamp(6.0, width - 9),
              child: part(AppColors.primary(context)),
            ),
          if (share < 1)
            Expanded(child: part(AppColors.elevatedBackground(context))),
        ],
      );
    },
  );
}
