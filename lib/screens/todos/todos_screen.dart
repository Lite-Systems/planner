import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planner/core/services/pdf_service.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/no_animation_route.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/screens/projects/screens/add_task_screen.dart';
import 'package:planner/screens/projects/widgets/task_card.dart';
import 'package:provider/provider.dart';

class TodosScreen extends StatefulWidget {
  const TodosScreen({super.key});

  @override
  State<TodosScreen> createState() => _TodosScreenState();
}

class _TodosScreenState extends State<TodosScreen> {
  String _statusFilter = 'all';
  bool _generatingReport = false;

  List<ProjectTask> _filtered(List<ProjectTask> tasks) {
    if (_statusFilter == 'all') return tasks;
    return tasks.where((t) => t.status == _statusFilter).toList();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text('todos'.tr()),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          child: _generatingReport
              ? const CupertinoActivityIndicator()
              : const FaIcon(FontAwesomeIcons.filePdf, size: 19),
          onPressed: () => _openWeeklyReportSheet(context),
        ),
      ),
      child: SafeArea(
        child: Consumer<ProjectProvider>(
          builder: (context, provider, _) {
            final allTasks =
                provider.projects
                    .expand((p) => provider.activeTasks(p.id))
                    .toList()
                  ..sort((a, b) => b.startDate.compareTo(a.startDate));
            final tasks = _filtered(allTasks);
            final projectName = {
              for (final p in provider.projects) p.id: p.name,
            };

            return AppLayout.constrain(
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: CupertinoSlidingSegmentedControl<String>(
                      backgroundColor: AppColors.elevatedBackground(context),
                      thumbColor: AppColors.cardBackground(context),
                      groupValue: _statusFilter,
                      children: {
                        'all': Text('allStatuses'.tr()),
                        'toDo': Text('toDo'.tr()),
                        'inProgress': Text('inProgress'.tr()),
                        'done': Text('done'.tr()),
                      },
                      onValueChanged: (value) {
                        if (value == null) return;
                        setState(() => _statusFilter = value);
                      },
                    ),
                  ),
                  Expanded(
                    child: tasks.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FaIcon(
                                  FontAwesomeIcons.listCheck,
                                  size: 40,
                                  color: AppColors.secondaryLabel(context),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'noTodos'.tr(),
                                  style: TextStyle(
                                    color: AppColors.secondaryLabel(context),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 24),
                            itemCount: tasks.length,
                            itemBuilder: (context, index) {
                              final task = tasks[index];
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      24,
                                      8,
                                      24,
                                      0,
                                    ),
                                    child: Text(
                                      projectName[task.projectId] ?? '',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.secondaryLabel(
                                          context,
                                        ),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  TaskCard(
                                    task: task,
                                    onTap: () {
                                      Navigator.of(context).push(
                                        NoAnimationPageRoute(
                                          builder: (_) => AddTaskScreen(
                                            task: task,
                                            projectId: task.projectId,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
                ],
              ),
              maxWidth: 880,
            );
          },
        ),
      ),
    );
  }

  /// Entry point for the printable weekly schedule: the user first picks the
  /// week, then "Print" (system print dialog) or "Share" (share sheet).
  void _openWeeklyReportSheet(BuildContext context) {
    showCupertinoModalPopup(
      useRootNavigator: false,
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text('weeklyTasksReport'.tr()),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetContext);
              _pickWeekAndExport(context, DateTime.now());
            },
            child: Text('thisWeek'.tr()),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetContext);
              _pickWeekAndExport(
                context,
                DateTime.now().subtract(const Duration(days: 7)),
              );
            },
            child: Text('lastWeek'.tr()),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheetContext),
          child: Text('cancel'.tr()),
        ),
      ),
    );
  }

  void _pickWeekAndExport(BuildContext context, DateTime weekAnchor) {
    final monday = PdfService.weekStartOf(weekAnchor);
    final entries = _completedTasksOfWeek(context, monday);
    if (entries.isEmpty) {
      showCupertinoDialog(
        useRootNavigator: false,
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: Text('weeklySchedule'.tr()),
          content: Text('noCompletedTasksOfWeek'.tr()),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: Navigator.of(dialogContext).pop,
              child: Text('ok'.tr()),
            ),
          ],
        ),
      );
      return;
    }
    showCupertinoModalPopup(
      useRootNavigator: false,
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text('weeklySchedule'.tr()),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetContext);
              _exportWeeklyTasks(context, entries, monday, print: true);
            },
            child: Text('printAction'.tr()),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetContext);
              _exportWeeklyTasks(context, entries, monday, print: false);
            },
            child: Text('share'.tr()),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheetContext),
          child: Text('cancel'.tr()),
        ),
      ),
    );
  }

  /// All tasks completed inside `[monday, monday + 7)`, prepared as report
  /// entries with their project names.
  List<WeeklyTaskEntry> _completedTasksOfWeek(
    BuildContext context,
    DateTime monday,
  ) {
    final provider = Provider.of<ProjectProvider>(context, listen: false);
    final projectNames = {
      for (final p in provider.projects) p.id: p.name,
    };
    final nextMonday = monday.add(const Duration(days: 7));
    return provider.projects
        .expand((p) => provider.activeTasks(p.id))
        .where((t) => t.isDone)
        .where((t) {
          final doneOn = t.timerEndAt ?? t.endDate ?? t.startDate;
          return !doneOn.isBefore(monday) && doneOn.isBefore(nextMonday);
        })
        .map(
          (t) => WeeklyTaskEntry(
            task: t,
            projectName: projectNames[t.projectId] ?? '',
          ),
        )
        .toList();
  }

  Future<void> _exportWeeklyTasks(
    BuildContext context,
    List<WeeklyTaskEntry> entries,
    DateTime monday, {
    required bool print,
  }) async {
    final navigator = Navigator.of(context);
    void setGenerating(bool value) {
      if (!navigator.mounted) return;
      if (mounted) {
        setState(() => _generatingReport = value);
      }
    }

    final pdfService = PdfService();
    setGenerating(true);
    try {
      if (print) {
        await pdfService.printWeeklyTasksReport(
          entries: entries,
          weekStart: monday,
          locale: context.locale,
          onGenerating: setGenerating,
        );
      } else {
        await pdfService.shareWeeklyTasksReport(
          entries: entries,
          weekStart: monday,
          locale: context.locale,
          onGenerating: setGenerating,
        );
      }
    } finally {
      setGenerating(false);
    }
  }
}
