import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/form_route.dart';
import '../../core/widgets/app_chips.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/app_list_section.dart';
import '../../core/widgets/app_pickers.dart';
import '../../core/widgets/app_ui.dart';
import '../../models/agent_run.dart';
import '../../providers/agent_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../more/more_page.dart';
import 'assistant_actions.dart';

String _time(int minutes) =>
    '${'${minutes ~/ 60}'.padLeft(2, '0')}:'
    '${'${minutes % 60}'.padLeft(2, '0')}';

String _days(BuildContext context, Set<int> days) {
  if (days.length == 7) return 'everyDay'.tr();
  final format = DateFormat.E(context.locale.toString());
  return [
    for (var day = DateTime.monday; day <= DateTime.sunday; day++)
      if (days.contains(day)) format.format(DateTime(2024, 1, day)),
  ].join(' ');
}

/// What the assistant does by itself, and when.
class AssistantSchedulesScreen extends StatelessWidget {
  const AssistantSchedulesScreen({super.key});

  void _edit(BuildContext context, [AgentSchedule? schedule]) =>
      openForm<void>(context, _ScheduleForm(schedule: schedule));

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgentProvider>();
    final settings = context.watch<SettingsProvider>();
    final projects = context.watch<ProjectProvider>().projects;

    String title(AgentSchedule schedule) => switch (schedule.kind) {
      AgentRunKind.ask => schedule.question,
      AgentRunKind.brief => agentRunKindLabel(schedule.kind),
      AgentRunKind.project => [
        for (final project in projects)
          if (schedule.projectIds.contains(project.id)) project.name,
      ].join(context.locale.languageCode == 'ar' ? '، ' : ', '),
    };

    return MorePage(
      title: 'assistantSchedules'.tr(),
      actions: [
        CupertinoButton(
          key: const ValueKey('schedule-add'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: () => _edit(context),
          child: Icon(
            CupertinoIcons.add,
            size: 24,
            color: AppColors.primaryText(context),
            semanticLabel: 'add'.tr(),
          ),
        ),
      ],
      children: [
        AppListSection(
          children: [
            _ScheduleRow(
              title: 'morningBrief'.tr(),
              details: settings.morningBriefEnabled
                  ? [
                      _days(context, settings.morningBriefDays),
                      _time(settings.morningBriefMinutes),
                    ]
                  : ['assistantBriefOff'.tr()],
              switchKey: const ValueKey('schedule-brief'),
              value: settings.morningBriefEnabled && provider.writesBrief,
              onChanged: settings.morningBriefEnabled
                  ? provider.setWritesBrief
                  : null,
            ),
            for (final schedule in provider.schedules)
              _ScheduleRow(
                key: ValueKey('schedule-${schedule.id}'),
                title: title(schedule).isEmpty
                    ? agentRunKindLabel(schedule.kind)
                    : title(schedule),
                details: [
                  _days(context, schedule.days),
                  _time(schedule.minutes),
                ],
                onTap: () => _edit(context, schedule),
                value: schedule.enabled,
                onChanged: (value) =>
                    provider.saveSchedule(schedule.withEnabled(value)),
              ),
          ],
        ),
        Text(
          'assistantSchedulesInfo'.tr(),
          style: AppText.bodySecondary(context).copyWith(height: 1.45),
        ),
      ],
    );
  }
}

/// A schedule with its days and time, and a switch that pauses it.
class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({
    super.key,
    required this.title,
    required this.details,
    this.switchKey,
    required this.value,
    required this.onChanged,
    this.onTap,
  });

  final String title;
  final List<String> details;
  final Key? switchKey;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppRow(
    title: title,
    subtitle: Wrap(
      spacing: AppSpacing.md,
      children: [for (final text in details) Text(text)],
    ),
    trailing: CupertinoSwitch(
      key: switchKey,
      activeTrackColor: AppColors.primary(context),
      value: value,
      onChanged: onChanged,
    ),
    divider: false,
    onTap: onTap,
  );
}

class _ScheduleForm extends StatefulWidget {
  const _ScheduleForm({this.schedule});

  final AgentSchedule? schedule;

  @override
  State<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends State<_ScheduleForm> {
  late final _question = TextEditingController(
    text: widget.schedule?.question ?? '',
  );
  late AgentRunKind _kind = widget.schedule?.kind ?? AgentRunKind.project;
  late Set<int> _daysChosen = {
    ...widget.schedule?.days ??
        context.read<SettingsProvider>().morningBriefDays,
  };
  late int _minutes = widget.schedule?.minutes ?? 9 * 60;
  late final Set<String> _projects = {...?widget.schedule?.projectIds};
  late String? _agent = widget.schedule?.agent;
  late final String _before = _serialize();
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _before;
  }

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  String _serialize() => [
    _kind.name,
    _question.text,
    (_daysChosen.toList()..sort()).join(','),
    _minutes,
    _projects.join(','),
    _agent,
  ].join('\u0001');

  Future<void> _save() async {
    if (_saving) return;
    final error = switch (_kind) {
      AgentRunKind.ask when _question.text.trim().isEmpty =>
        'scheduleNeedsQuestion',
      AgentRunKind.project when _projects.isEmpty => 'scheduleNeedsProject',
      _ when _daysChosen.isEmpty => 'scheduleNeedsDay',
      _ => null,
    };
    setState(() => _error = error?.tr());
    if (error != null) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    try {
      await context.read<AgentProvider>().saveSchedule(
        AgentSchedule(
          id: widget.schedule?.id ?? AgentProvider.newScheduleId(),
          kind: _kind,
          agent: _agent,
          days: _daysChosen,
          minutes: _minutes,
          projectIds: _kind == AgentRunKind.project ? _projects.toList() : [],
          question: _kind == AgentRunKind.ask ? _question.text.trim() : '',
          enabled: widget.schedule?.enabled ?? true,
        ),
      );
      if (mounted) navigator.pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'saveFailed'.tr();
        });
      }
    }
  }

  Future<void> _delete() async {
    final provider = context.read<AgentProvider>();
    final navigator = Navigator.of(context);
    final sure = await confirmAssistantAction(
      context,
      title: 'scheduleDelete'.tr(),
      message: 'scheduleDeleteInfo'.tr(),
      action: 'delete'.tr(),
    );
    if (!sure) return;
    await provider.deleteSchedule(widget.schedule!.id);
    if (mounted) navigator.pop();
  }

  Future<void> _pickTime() async {
    final picked = await showAppDatePicker(
      context,
      initial: DateTime(2024, 1, 1, _minutes ~/ 60, _minutes % 60),
      mode: CupertinoDatePickerMode.time,
    );
    if (picked != null) {
      setState(() => _minutes = picked.hour * 60 + picked.minute);
    }
  }

  Future<void> _pickAgent() async {
    final provider = context.read<AgentProvider>();
    final picked = await showAppPicker<String>(
      context: context,
      title: 'assistantAgent'.tr(),
      options: [
        for (final agent in provider.agents)
          if (agent.installed) agent.id,
      ],
      current: _agent,
      label: provider.agentName,
      allowNone: true,
      noneLabel: 'assistantDefaultAgent'.tr(),
    );
    if (picked == null) return;
    setState(() => _agent = picked is String ? picked : null);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgentProvider>();
    final projects = context.watch<ProjectProvider>().projects;
    return AppFormPage(
      title: (widget.schedule == null ? 'scheduleNew' : 'scheduleEdit').tr(),
      changes: _question,
      isDirty: () => _serialize() != _before,
      isSaving: _saving,
      onSave: _save,
      onDelete: widget.schedule == null ? null : _delete,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Text(
                _error!,
                style: AppText.body(
                  context,
                ).copyWith(color: AppColors.danger(context)),
              ),
            ),
          AppField(
            label: 'scheduleWhat'.tr(),
            child: Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final kind in const [
                  AgentRunKind.project,
                  AgentRunKind.ask,
                  AgentRunKind.brief,
                ])
                  AppFilterChip(
                    key: ValueKey('schedule-kind-${kind.name}'),
                    label: agentRunKindLabel(kind),
                    selected: _kind == kind,
                    onTap: () => setState(() => _kind = kind),
                  ),
              ],
            ),
          ),
          if (_kind == AgentRunKind.project)
            AppField(
              label: 'projects'.tr(),
              child: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final project in projects)
                    if (project.status != 'archived')
                      AppFilterChip(
                        key: ValueKey('schedule-project-${project.id}'),
                        label: project.name,
                        selected: _projects.contains(project.id),
                        onTap: () => setState(
                          () => _projects.remove(project.id)
                              ? null
                              : _projects.add(project.id),
                        ),
                      ),
                ],
              ),
            ),
          if (_kind == AgentRunKind.ask)
            AppField(
              label: 'assistantQuestion'.tr(),
              child: AppTextField(
                key: const ValueKey('schedule-question'),
                controller: _question,
                maxLines: 3,
                placeholder: 'assistantAskHint'.tr(),
              ),
            ),
          AppField(
            label: 'scheduleDays'.tr(),
            child: Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                  AppFilterChip(
                    key: ValueKey('schedule-day-$day'),
                    label: DateFormat.E(
                      context.locale.toString(),
                    ).format(DateTime(2024, 1, day)),
                    selected: _daysChosen.contains(day),
                    onTap: () => setState(
                      () => _daysChosen = _daysChosen.contains(day)
                          ? _daysChosen.difference({day})
                          : {..._daysChosen, day},
                    ),
                  ),
              ],
            ),
          ),
          AppField(
            label: 'scheduleTime'.tr(),
            child: AppPickerField(
              value: _time(_minutes),
              placeholder: '',
              icon: CupertinoIcons.clock,
              onTap: _pickTime,
            ),
          ),
          AppField(
            label: 'assistantAgent'.tr(),
            child: AppPickerField(
              value: _agent == null
                  ? 'assistantDefaultAgent'.tr()
                  : provider.agentName(_agent!),
              placeholder: '',
              onTap: _pickAgent,
            ),
          ),
        ],
      ),
    );
  }
}
