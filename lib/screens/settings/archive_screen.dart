import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/widgets/app_list_section.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/screens/more/more_page.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:planner/core/services/pdf_service.dart';
import 'package:planner/core/utils/invoice_totals.dart';
import 'package:planner/core/utils/form_route.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/screens/projects/screens/add_task_screen.dart';
import 'package:provider/provider.dart';

class TaskArchiveScreen extends StatelessWidget {
  const TaskArchiveScreen({super.key});

  Future<void> _print(
    BuildContext context,
    Project project,
    List<ProjectTask> tasks, {
    required bool share,
  }) async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final pdf = PdfService();
    final name = 'Archive_${project.name}';
    if (share) {
      final box = context.findRenderObject() as RenderBox?;
      await pdf.shareProjectInvoice(
        project,
        tasks,
        context.locale,
        currency: settings.currency,
        convert: settings.convert,
        showHourCost: settings.showHourCostInPrint,
        showTaskType: settings.showTaskTypeInPrint,
        showTaskTime: settings.showTaskTimeInPrint,
        showSubtasks: settings.showSubtasksInPrint,
        documentName: name,
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      );
    } else {
      await pdf.printProjectInvoice(
        project,
        tasks,
        context.locale,
        currency: settings.currency,
        convert: settings.convert,
        showHourCost: settings.showHourCostInPrint,
        showTaskType: settings.showTaskTypeInPrint,
        showTaskTime: settings.showTaskTimeInPrint,
        showSubtasks: settings.showSubtasksInPrint,
        documentName: name,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = context.watch<ProjectProvider>();
    final settings = context.watch<SettingsProvider>();
    final grouped = <String, List<ProjectTask>>{};
    for (final task in projects.archivedTasks()) {
      grouped.putIfAbsent(task.projectId, () => []).add(task);
    }
    return MorePage(
      title: 'taskArchive'.tr(),
      showsAmounts: true,
      child: grouped.isEmpty
          ? Center(
              child: AppEmptyState(
                icon: CupertinoIcons.archivebox,
                title: 'noArchivedTasks'.tr(),
              ),
            )
          : null,
      children: [
        for (final MapEntry(key: id, value: tasks) in grouped.entries)
          _ProjectArchiveSection(
            project:
                projects.projects.where((p) => p.id == id).firstOrNull ??
                Project(id: id, name: id, description: ''),
            tasks: tasks,
            settings: settings,
            onPrint: (project, tasks) =>
                _print(context, project, tasks, share: false),
            onShare: (project, tasks) =>
                _print(context, project, tasks, share: true),
          ),
      ],
    );
  }
}

/// The finished and paid tasks of one project, with their invoice.
class _ProjectArchiveSection extends StatelessWidget {
  const _ProjectArchiveSection({
    required this.project,
    required this.tasks,
    required this.settings,
    required this.onPrint,
    required this.onShare,
  });

  final Project project;
  final List<ProjectTask> tasks;
  final SettingsProvider settings;
  final void Function(Project project, List<ProjectTask> tasks) onPrint;
  final void Function(Project project, List<ProjectTask> tasks) onShare;

  @override
  Widget build(BuildContext context) {
    final totals = TaskTotals.of(
      tasks,
      fallbackCurrency: settings.currency,
      convert: settings.convert,
    );
    return AppListSection(
      title: project.name,
      trailing: Text(
        settings.formatMoney(totals.cost, totals.currency),
        textDirection: TextDirection.ltr,
        style: AppText.cardTitle(context),
      ),
      children: [
        for (final task in tasks)
          AppRow(
            title: task.name,
            subtitle: Text(
              settings.formatMoney(task.cost, task.currency),
              textDirection: TextDirection.ltr,
            ),
            trailing: AppTextButton(
              label: 'restoreTask'.tr(),
              onPressed: () =>
                  context.read<ProjectProvider>().restoreArchivedTask(task),
            ),
            divider: false,
            onTap: () => openForm<void>(
              context,
              AddTaskScreen(projectId: project.id, task: task),
            ),
          ),
        Wrap(
          spacing: AppSpacing.xxl,
          children: [
            AppTextButton(
              label: 'printArchive'.tr(),
              icon: CupertinoIcons.printer,
              onPressed: () => onPrint(project, tasks),
            ),
            AppTextButton(
              label: 'shareArchive'.tr(),
              icon: CupertinoIcons.share,
              onPressed: () => onShare(project, tasks),
            ),
          ],
        ),
      ],
    );
  }
}
