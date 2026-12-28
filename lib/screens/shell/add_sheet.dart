import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_sheet.dart';
import '../../models/project.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../expenses/add_expense_screen.dart';
import '../income/add_income_screen.dart';
import '../projects/screens/add_task_screen.dart';
import '../projects/widgets/project_dialog.dart';
import '../projects/widgets/voice_task_sheet.dart';

enum AddKind {
  task('addTask', CupertinoIcons.checkmark_square),
  meeting('addMeeting', CupertinoIcons.person_2),
  voiceTask('voiceCreate', CupertinoIcons.mic),
  project('addProject', CupertinoIcons.briefcase),
  income('addIncome', CupertinoIcons.arrow_down_left),
  expense('addExpense', CupertinoIcons.arrow_up_right);

  const AddKind(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Tasks always belong to a project, so these ask for one first.
  bool get needsProject => this == task || this == meeting || this == voiceTask;
}

/// Asks what to add, then opens the matching editor.
Future<void> showAddSheet(BuildContext context) async {
  final kind = await showAppSheet<AddKind>(context, const _AddSheet());
  if (kind == null || !context.mounted) return;
  await addEntry(context, kind);
}

/// Opens the editor for a new [kind], asking for a project where one is
/// needed. [dueDate] presets the day of a new task.
Future<void> addEntry(
  BuildContext context,
  AddKind kind, {
  DateTime? dueDate,
}) async {
  Project? project;
  if (kind.needsProject) {
    final projects = context.read<ProjectProvider>().projects;
    if (projects.isEmpty) {
      await showCupertinoDialog<void>(
        useRootNavigator: false,
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: Text('noProjectsYet'.tr()),
          content: Text('taskNeedsProject'.tr()),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.tr()),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                Navigator.pop(dialogContext);
                ProjectDialog.show(context);
              },
              child: Text('addProject'.tr()),
            ),
          ],
        ),
      );
      return;
    }
    project = projects.length == 1
        ? projects.single
        : await showAppSheet<Project>(context, _ProjectSheet(projects));
    if (project == null || !context.mounted) return;
  }

  void open(Widget page) =>
      Navigator.of(context).push(NoAnimationPageRoute(builder: (_) => page));

  switch (kind) {
    case AddKind.task:
      open(AddTaskScreen(projectId: project!.id, initialDueDate: dueDate));
    case AddKind.meeting:
      open(AddTaskScreen(projectId: project!.id, initialType: 'meeting'));
    case AddKind.voiceTask:
      await showCupertinoModalPopup<void>(
        useRootNavigator: false,
        context: context,
        builder: (_) => VoiceTaskSheet(projectId: project!.id),
      );
    case AddKind.project:
      ProjectDialog.show(context);
    case AddKind.income:
      open(const AddIncomeScreen());
    case AddKind.expense:
      open(const AddExpenseScreen());
  }
}

class _AddSheet extends StatelessWidget {
  const _AddSheet();

  @override
  Widget build(BuildContext context) {
    final expenses = context.select<SettingsProvider, bool>(
      (s) => s.isExpensesEnabled,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final kind in AddKind.values)
            if (expenses || kind != AddKind.expense)
              _SheetRow(
                key: ValueKey('add-${kind.name}'),
                icon: kind.icon,
                label: kind.label.tr(),
                onTap: () => Navigator.pop(context, kind),
              ),
        ],
      ),
    );
  }
}

class _ProjectSheet extends StatelessWidget {
  const _ProjectSheet(this.projects);

  final List<Project> projects;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: Text('selectProject'.tr(), style: AppText.sectionTitle(context)),
      ),
      Flexible(
        child: ListView.builder(
          shrinkWrap: true,
          primary: false,
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          itemCount: projects.length,
          itemBuilder: (context, index) => _SheetRow(
            key: ValueKey('add-to-${projects[index].id}'),
            icon: CupertinoIcons.briefcase,
            label: projects[index].name,
            onTap: () => Navigator.pop(context, projects[index]),
          ),
        ),
      ),
    ],
  );
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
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
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    minimumSize: const Size(44, 52),
    onPressed: onTap,
    child: Row(
      children: [
        Icon(icon, size: 22, color: AppColors.secondaryLabel(context)),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(context).copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
