import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/widgets/app_form.dart';
import 'package:planner/core/widgets/app_pickers.dart';
import 'package:planner/screens/projects/widgets/task_form/task_form_fold.dart';
import 'package:planner/screens/projects/widgets/task_form/task_form_payment_section.dart';
import 'package:planner/models/project_member.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../../../core/widgets/app_alert.dart';
class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({
    super.key,
    this.task,
    required this.projectId,
    this.initialType,
    this.initialDueDate,
    this.draft,
  });
  final ProjectTask? task;
  final String projectId;

  /// Preset for new tasks opened from a dedicated entry point, e.g. the
  /// "Add Meeting" button opens this screen with type `'meeting'` so the
  /// meeting scheduling section shows immediately.
  final String? initialType;

  /// Preset for new tasks added to a chosen day on Today.
  final DateTime? initialDueDate;

  /// A new task to start from, such as a suggestion of the assistant. It is
  /// saved under the same id.
  final ProjectTask? draft;

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final nameController = TextEditingController(text: '');
  final detailsController = TextEditingController(text: '');
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechInitialized = false;
  final ValueNotifier<String?> _listeningFieldNotifier = ValueNotifier<String?>(
    null,
  );
  String? get _listeningFieldName => _listeningFieldNotifier.value;
  final costController = TextEditingController(text: '');
  final estimatedTimeController = TextEditingController(text: '');
  final hourlyRateController = TextEditingController(text: '');
  final hoursController = TextEditingController(text: '');
  final minutesController = TextEditingController(text: '');
  DateTime startDate = DateTime.now();
  DateTime? endDate;
  String status = 'toDo';
  String type = 'newFeature';
  late String _projectId = widget.projectId;
  String _currency = "EGP";
  List<Map<String, dynamic>> subTasks = [];
  bool isPaid = false;
  bool isArchived = false;
  String? selectedPaymentMethodId;
  double _expectedCost = 0.0;
  final Set<String> selectedAssigneeIds = {};
  final todoController = TextEditingController();
  final statusMap = {
    'toDo': 'toDo'.tr(),
    'inProgress': 'inProgress'.tr(),
    'done': 'done'.tr(),
  };
  final typeMap = {
    'newFeature': 'newFeature'.tr(),
    'bug': 'bug'.tr(),
    'enhancement': 'enhancement'.tr(),
    'meeting': 'meeting'.tr(),
  };

  /// Reminder schedules are expressed as "N minutes before the meeting
  /// starts". The selected minutes persist on the task so the notification
  /// service can rebuild the alert at [start - offset].
  static const _offsetOptions = <int, String>{
    0: 'atMeetingTime',
    15: 'beforeMinutes',
    30: 'beforeMinutes',
    60: 'beforeHours',
    120: 'beforeHours',
    1440: 'beforeOneDay',
  };
  int _reminderOffsetMinutes = 60;
  late SettingsProvider settingsProvider;
  String _snapshot = '';
  bool _isSaving = false;
  String? _nameError;
  String? _paymentError;
  final _paymentKey = GlobalKey();
  bool _openSchedule = false;
  bool _openRecorded = false;
  bool _openPeople = false;
  bool _openPayment = false;
  final _scrollController = ScrollController();
  final _nameKey = GlobalKey();
  final _nameFocus = FocusNode();
  final _paymentFocus = FocusNode();
  late final Listenable _changes;

  @override
  void initState() {
    super.initState();
    settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
    _currency = settingsProvider.currency;
    if (widget.task != null) {
      _currency = widget.task!.currency;
      type = widget.task?.type ?? 'newFeature';
      status = widget.task?.status ?? 'toDo';
      startDate = widget.task!.startDate;
      endDate = widget.task!.endDate;
      nameController.text = widget.task!.name;
      detailsController.text = widget.task!.details;
      costController.text = widget.task!.cost.toString();
      estimatedTimeController.text = widget.task!.estimatedTime.toString();
      hourlyRateController.text = widget.task!.hourlyRate == 0
          ? settingsProvider.hourCost.toString()
          : widget.task!.hourlyRate.toString();
      final hours = widget.task!.timeSpentInSeconds ~/ 3600;
      final minutes = (widget.task!.timeSpentInSeconds % 3600) ~/ 60;
      hoursController.text = hours.toString();
      minutesController.text = minutes.toString();
      // Copy each item: ticking one must not change the task until it is saved.
      subTasks = [
        for (final item in widget.task!.subTasks)
          Map<String, dynamic>.from(item),
      ];
      isPaid = widget.task!.isPaid;
      selectedPaymentMethodId = widget.task!.paymentMethodId;
      isArchived = widget.task!.isArchived;
      _reminderOffsetMinutes = widget.task!.reminderOffsetMinutes;
      selectedAssigneeIds.addAll(widget.task!.assigneeIds);
      // Initialize expected cost for existing tasks
      final rate = double.tryParse(hourlyRateController.text) ?? 0.0;
      _expectedCost = widget.task!.estimatedTime * rate;

      // Auto-fill cost if it is 0 and we have a calculated expected cost
      if (widget.task!.cost == 0 && _expectedCost > 0) {
        costController.text = _expectedCost.toStringAsFixed(2);
      }
    } else {
      hourlyRateController.text = settingsProvider.hourCost.toString();
      endDate = widget.draft?.endDate ?? widget.initialDueDate;
      nameController.text = widget.draft?.name ?? '';
      detailsController.text = widget.draft?.details ?? '';
      final preset = widget.initialType;
      if (preset != null && typeMap.containsKey(preset)) {
        type = preset;
      }
    }

    _initFoldOpenFromSavedTask();

    _changes = Listenable.merge([
      nameController,
      detailsController,
      costController,
      estimatedTimeController,
      hourlyRateController,
      hoursController,
      minutesController,
      todoController,
      _listeningFieldNotifier,
    ]);

    // Add listeners for auto-calculation
    estimatedTimeController.addListener(_updateCost);
    hourlyRateController.addListener(_updateCost);
    hoursController.addListener(_updateCost);
    minutesController.addListener(_updateCost);
    _snapshot = _serialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _snapshot = _serialize());
      }
    });
  }

  void _initFoldOpenFromSavedTask() {
    final t = widget.task;
    if (t == null) return;
    if (t.type != 'meeting') {
      _openSchedule =
          t.startDate.hour != 0 || t.startDate.minute != 0;
    }
    _openRecorded = t.timeSpentInSeconds > 0;
    _openPeople = t.assigneeIds.isNotEmpty;
    _openPayment = t.isPaid;
  }

  bool get _costIsAutoCalculated {
    final rate = double.tryParse(hourlyRateController.text) ?? 0;
    if (rate <= 0 || _expectedCost <= 0) return false;
    final cost = double.tryParse(costController.text);
    if (cost == null) return false;
    return (cost - _expectedCost).abs() < 0.02;
  }

  String _serialize() {
    final subJson = jsonEncode(subTasks);
    return [
      nameController.text,
      detailsController.text,
      type,
      _projectId,
      status,
      startDate.toIso8601String(),
      endDate?.toIso8601String() ?? '',
      costController.text,
      estimatedTimeController.text,
      hourlyRateController.text,
      hoursController.text,
      minutesController.text,
      _currency,
      isPaid,
      selectedPaymentMethodId ?? '',
      isArchived,
      '$_reminderOffsetMinutes',
      selectedAssigneeIds.join(','),
      subJson,
    ].join('\x1e');
  }

  bool _isDirty() => _serialize() != _snapshot;

  void _updateCost() {
    final rate = double.tryParse(hourlyRateController.text) ?? 0.0;
    final estimatedTime = double.tryParse(estimatedTimeController.text) ?? 0.0;

    final hours = int.tryParse(hoursController.text) ?? 0;
    final minutes = int.tryParse(minutesController.text) ?? 0;
    final recordedTimeInHours = hours + (minutes / 60.0);

    if (rate > 0) {
      double calculated;
      // Prioritize recorded time if it exists (greater than 0)
      if (recordedTimeInHours > 0) {
        calculated = recordedTimeInHours * rate;
      } else {
        calculated = estimatedTime * rate;
      }

      setState(() {
        _expectedCost = calculated;
      });

      // Update the actual cost field if we have a valid rate (Hourly Model)
      costController.text = calculated.toStringAsFixed(2);
    } else {
      setState(() {
        _expectedCost = 0.0;
      });
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _listeningFieldNotifier.dispose();
    estimatedTimeController.removeListener(_updateCost);
    hourlyRateController.removeListener(_updateCost);
    hoursController.removeListener(_updateCost);
    minutesController.removeListener(_updateCost);
    nameController.dispose();
    detailsController.dispose();
    costController.dispose();
    estimatedTimeController.dispose();
    hourlyRateController.dispose();
    hoursController.dispose();
    minutesController.dispose();
    todoController.dispose();
    _scrollController.dispose();
    _nameFocus.dispose();
    _paymentFocus.dispose();
    super.dispose();
  }

  Future<void> _toggleFieldSpeech(
    TextEditingController controller,
    String fieldName,
  ) async {
    final lang = context.locale.languageCode;

    if (_listeningFieldName == fieldName) {
      await _speech.stop();
      _listeningFieldNotifier.value = null;
      return;
    }

    if (_listeningFieldName != null) {
      await _speech.stop();
      _listeningFieldNotifier.value = null;
    }

    if (!_speechInitialized) {
      try {
        _speechInitialized = await _speech.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              if (mounted && _listeningFieldName == fieldName) {
                _listeningFieldNotifier.value = null;
              }
            }
          },
          onError: (_) {
            _listeningFieldNotifier.value = null;
          },
        );
      } catch (_) {
        _speechInitialized = false;
      }
    }

    if (!_speechInitialized) return;

    _listeningFieldNotifier.value = fieldName;

    final localeId = lang == 'ar' ? 'ar-EG' : 'en-US';

    await _speech.listen(
      onResult: (result) {
        if (result.recognizedWords.isNotEmpty) {
          controller.text = result.recognizedWords;
        }
      },
      listenOptions: stt.SpeechListenOptions(
        localeId: localeId,
        cancelOnError: true,
        partialResults: true,
      ),
    );
  }

  Widget _buildMicSuffix(TextEditingController controller, String fieldName) {
    return ValueListenableBuilder<String?>(
      valueListenable: _listeningFieldNotifier,
      builder: (context, listeningField, _) {
        final isListening = listeningField == fieldName;
        return Semantics(
          button: true,
          label: isListening ? 'listening'.tr() : 'tapMicToSpeak'.tr(),
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            minimumSize: const Size(44, 44),
            onPressed: () => _toggleFieldSpeech(controller, fieldName),
            child: Icon(
              isListening ? CupertinoIcons.mic_fill : CupertinoIcons.mic,
              size: 20,
              color: isListening
                  ? AppColors.primary(context)
                  : AppColors.secondaryLabel(context),
            ),
          ),
        );
      },
    );
  }

  String _offsetLabel(int minutes) {
    final key = _offsetOptions[minutes] ?? 'beforeHours';
    if (key == 'beforeMinutes') {
      return 'beforeMinutes'.tr(namedArgs: {'n': '$minutes'});
    }
    if (key == 'beforeHours') {
      final hours = minutes ~/ 60;
      return 'beforeHours'.tr(namedArgs: {'n': '$hours'});
    }
    return key.tr();
  }

  /// Applies the picked day to [startDate], keeping its time of day because the
  /// date picker reports midnight. The end date never precedes the start.
  void _applyStartDate(DateTime picked) {
    startDate = DateTime(
      picked.year,
      picked.month,
      picked.day,
      startDate.hour,
      startDate.minute,
    );
    final firstDay = DateUtils.dateOnly(startDate);
    if (endDate != null && endDate!.isBefore(firstDay)) endDate = firstDay;
  }

  /// Applies the picked time of day to [startDate], keeping its date part.
  void _applyMeetingTime(DateTime picked) {
    setState(() {
      startDate = DateTime(
        startDate.year,
        startDate.month,
        startDate.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _nameError = null);
    if (nameController.text.trim().isEmpty) {
      setState(() => _nameError = 'taskName'.tr());
      await focusFirstInvalidField(
        context,
        _scrollController,
        _nameKey,
        _nameFocus,
      );
      return;
    }

    final wallets = Provider.of<WalletProvider>(context, listen: false);
    if (isPaid &&
        selectedPaymentMethodId == null &&
        wallets.paymentMethods.isNotEmpty) {
      setState(() {
        _paymentError = 'selectPaymentMethod'.tr();
        _openPayment = true;
      });
      await focusFirstInvalidField(
        context,
        _scrollController,
        _paymentKey,
        _paymentFocus,
      );
      return;
    }
    setState(() => _paymentError = null);

    final hours = int.tryParse(hoursController.text) ?? 0;
    final minutes = int.tryParse(minutesController.text) ?? 0;
    final newTimeSpentSeconds =
        widget.task?.recordedSecondsFor(hours, minutes) ??
        (hours * 3600) + (minutes * 60);

    if (widget.task != null &&
        newTimeSpentSeconds != widget.task!.timeSpentInSeconds) {
      final confirmed = await showCupertinoDialog<bool>(
        useRootNavigator: false,
        context: context,
        builder: (context) => AppAlert(
          title: Text('recordedTime'.tr()),
          content: Text('timeOverrideWarning'.tr()),
          actions: [
            AppAlertAction(
              child: Text('cancel'.tr()),
              onPressed: () => Navigator.pop(context, false),
            ),
            AppAlertAction(
              isDestructiveAction: true,
              child: Text('override'.tr()),
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isSaving = true);
    try {
      if (!mounted) return;
      final provider = Provider.of<ProjectProvider>(context, listen: false);
      final newTask = ProjectTask(
        id: widget.task?.id ?? widget.draft?.id ?? const Uuid().v4(),
        projectId: _projectId,
        name: nameController.text.trim(),
        details: detailsController.text,
        attachments: widget.task?.attachments ?? const [],
        startDate: startDate,
        endDate: endDate,
        cost: double.tryParse(costController.text) ?? 0.0,
        currency: _currency,
        isCompleted: status == 'done',
        status: status,
        type: type,
        subTasks: subTasks,
        isPaid: isPaid,
        paymentMethodId: selectedPaymentMethodId,
        timeSpentInSeconds: newTimeSpentSeconds,
        isTimerRunning: widget.task?.isTimerRunning ?? false,
        lastStartTime: widget.task?.lastStartTime,
        timerStartAt: widget.task?.timerStartAt,
        timerEndAt: widget.task?.timerEndAt,
        estimatedTime: double.tryParse(estimatedTimeController.text) ?? 0.0,
        hourlyRate: double.tryParse(hourlyRateController.text) ?? 0.0,
        reminderOffsetMinutes: _reminderOffsetMinutes,
        isArchived: isArchived,
        assigneeIds: selectedAssigneeIds.toList(),
      );

      if (widget.task == null) {
        await provider.addTask(newTask);
      } else {
        await provider.updateTask(newTask);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        showCupertinoDialog(
          useRootNavigator: false,
          context: context,
          builder: (context) => AppAlert(
            title: Text('saveFailed'.tr()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _scheduleSummary() {
    if (type == 'meeting') {
      return _offsetLabel(_reminderOffsetMinutes);
    }
    return DateFormat('yyyy-MM-dd', 'en').format(startDate);
  }

  String _recordedSummary() {
    final h = hoursController.text.trim();
    final m = minutesController.text.trim();
    final parts = [
      if (h.isNotEmpty && h != '0') '$h ${'hours'.tr()}',
      if (m.isNotEmpty && m != '0') '$m ${'minutes'.tr()}',
    ];
    return parts.isEmpty ? 'notSet'.tr() : parts.join(' ');
  }

  String _peopleSummary(BuildContext context) {
    if (selectedAssigneeIds.isEmpty) return 'notSet'.tr();
    final projectProvider = Provider.of<ProjectProvider>(context, listen: false);
    final names = projectProvider
        .getMembers(_projectId)
        .where((m) => selectedAssigneeIds.contains(m.id))
        .map((m) => m.name)
        .toList();
    return names.isEmpty ? 'notSet'.tr() : names.join(', ');
  }

  String _paymentSummary() => isPaid ? 'isPaid'.tr() : 'unpaid'.tr();

  void _confirmDeleteTask(BuildContext context) {
    showCupertinoDialog(
      useRootNavigator: false,
      context: context,
      builder: (context) => AppAlert(
        title: Text('deleteTask'.tr()),
        content: Text('deleteTaskConfirm'.tr()),
        actions: [
          AppAlertAction(
            child: Text('cancel'.tr()),
            onPressed: () => Navigator.pop(context),
          ),
          AppAlertAction(
            isDestructiveAction: true,
            child: Text('delete'.tr()),
            onPressed: () {
              Provider.of<ProjectProvider>(
                context,
                listen: false,
              ).deleteTask(widget.task!.id, widget.projectId);
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Go back to previous screen
            },
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return AppFormPage(
      title: widget.task == null ? 'addTask'.tr() : 'editTask'.tr(),
      scrollController: _scrollController,
      changes: _changes,
      isDirty: _isDirty,
      isSaving: _isSaving,
      onSave: _save,
      onDelete:
          widget.task != null ? () => _confirmDeleteTask(context) : null,
      child: _buildFormBody(context),
    );
  }

  /// What a task cannot do without comes first; the rest folds away under it.
  Widget _buildFormBody(BuildContext context) {
    final members = context.select<ProjectProvider, int>(
      (p) => p.getMembers(_projectId).length,
    );
    final meeting = type == 'meeting';
    final folds = <Widget>[
      if (!meeting)
        TaskFormFold(
          title: 'taskFoldStartReminder'.tr(),
          summary: _scheduleSummary(),
          expanded: _openSchedule,
          onToggle: () => setState(() => _openSchedule = !_openSchedule),
          child: _startDateField(context),
        ),
      TaskFormFold(
        title: 'recordedTime'.tr(),
        summary: _recordedSummary(),
        expanded: _openRecorded,
        onToggle: () => setState(() => _openRecorded = !_openRecorded),
        child: _sectionRecorded(context),
      ),
      TaskFormFold(
        title: 'taskFoldPeople'.tr(),
        summary: members == 0 ? 'notSet'.tr() : _peopleSummary(context),
        expanded: _openPeople,
        onToggle: () => setState(() => _openPeople = !_openPeople),
        child: _sectionAssignees(context),
      ),
      TaskFormFold(
        title: 'taskFoldPayment'.tr(),
        summary: _paymentSummary(),
        expanded: _openPayment,
        onToggle: () => setState(() => _openPayment = !_openPayment),
        child: _sectionPayment(context),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyedSubtree(
          key: _nameKey,
          child: AppField(
            label: 'taskName'.tr(),
            error: _nameError,
            child: ValueListenableBuilder<String?>(
              valueListenable: _listeningFieldNotifier,
              builder: (context, listeningField, _) => AppTextField(
                controller: nameController,
                focusNode: _nameFocus,
                placeholder: listeningField == 'name'
                    ? 'listening'.tr()
                    : 'taskName'.tr(),
                suffix: _buildMicSuffix(nameController, 'name'),
                error: _nameError != null,
              ),
            ),
          ),
        ),
        _projectField(context),
        if (meeting) ...[
          _pair(_startDateField(context), _meetingTimeField(context)),
          _meetingReminderField(context),
          _pair(_estimateField(), _rateField()),
          _costField(),
        ] else ...[
          _pair(_buildDueField(context), _estimateField()),
          _pair(_rateField(), _costField()),
        ],
        if (_costIsAutoCalculated || _expectedCost > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: Text(
              _costIsAutoCalculated
                  ? 'costCalculatedHint'.tr()
                  : '${'expectedCost'.tr()}: ${_expectedCost.toStringAsFixed(2)} $_currency',
              style: AppText.bodySecondary(context),
            ),
          ),
        Text('type'.tr(), style: AppText.bodySecondary(context)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final entry in typeMap.entries)
              AppFilterChip(
                key: ValueKey('task-type-${entry.key}'),
                label: entry.value,
                selected: type == entry.key,
                onTap: () => setState(() => type = entry.key),
                icon: _typeIcons[entry.key],
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('status'.tr(), style: AppText.bodySecondary(context)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final entry in statusMap.entries)
              AppFilterChip(
                label: entry.value,
                selected: status == entry.key,
                onTap: () => setState(() => status = entry.key),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppField(
          label: 'details'.tr(),
          child: ValueListenableBuilder<String?>(
            valueListenable: _listeningFieldNotifier,
            builder: (context, listeningField, _) => AppTextField(
              controller: detailsController,
              placeholder: listeningField == 'details'
                  ? 'listening'.tr()
                  : 'details'.tr(),
              maxLines: 4,
              suffix: _buildMicSuffix(detailsController, 'details'),
            ),
          ),
        ),
        _sectionChecklist(context),
        const SizedBox(height: AppSpacing.lg),
        for (final (index, fold) in folds.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.md),
          fold,
        ],
      ],
    );
  }

  /// Two short fields on one line, or under each other where they don't fit.
  Widget _pair(Widget first, Widget second) => LayoutBuilder(
    builder: (context, constraints) {
      final needed = 300 * MediaQuery.textScalerOf(context).scale(1);
      if (constraints.maxWidth < needed) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, second],
        );
      }
      return Row(
        // A label on two lines does not push its field out of line.
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: first),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: second),
        ],
      );
    },
  );

  /// A new task can still go to another project. A saved one stays where its
  /// invoices and income are.
  Widget _projectField(BuildContext context) {
    final projects = context.read<ProjectProvider>().projects;
    final name =
        projects.where((p) => p.id == _projectId).firstOrNull?.name ?? '';
    return AppField(
      label: 'project'.tr(),
      child: widget.task != null
          ? Text(name, style: AppText.cardTitle(context))
          : AppPickerField(
              key: const ValueKey('task-project'),
              value: name,
              placeholder: 'selectProject'.tr(),
              onTap: () async {
                final picked = await showAppPicker<String>(
                  context: context,
                  title: 'selectProject'.tr(),
                  options: [
                    for (final project in projects)
                      if (project.status != 'archived' ||
                          project.id == _projectId)
                        project.id,
                  ],
                  current: _projectId,
                  label: (id) => projects.firstWhere((p) => p.id == id).name,
                );
                if (!mounted || picked is! String || picked == _projectId) {
                  return;
                }
                setState(() {
                  _projectId = picked;
                  // Members belong to one project.
                  selectedAssigneeIds.clear();
                });
              },
            ),
    );
  }

  Widget _estimateField() => AppField(
    label: 'estimatedTimePlaceholder'.tr(),
    child: _numberField(estimatedTimeController, key: 'task-estimate'),
  );

  Widget _rateField() => AppField(
    label: 'hourCost'.tr(),
    child: _numberField(hourlyRateController, key: 'task-rate'),
  );

  Widget _costField() => AppField(
    label: 'cost'.tr(),
    child: AppAmountField(
      key: const ValueKey('task-cost'),
      controller: costController,
      currencyLabel: _currency,
      onPickCurrency: _pickCurrency,
    ),
  );

  Widget _buildDueField(BuildContext context) {
    return AppField(
      label: 'taskDue'.tr(),
      child: AppPickerField(
        key: const ValueKey('end-date'),
        value: endDate == null
            ? null
            : DateFormat('yyyy-MM-dd', 'en').format(endDate!),
        placeholder: 'notSet'.tr(),
        onTap: () async {
          final firstDay = DateUtils.dateOnly(startDate);
          final current = DateUtils.dateOnly(endDate ?? startDate);
          final initial = current.isBefore(firstDay) ? firstDay : current;
          final picked = await showAppDatePicker(
            context,
            initial: initial,
            min: firstDay,
          );
          if (!mounted || picked == null) return;
          setState(() => endDate = DateUtils.dateOnly(picked));
        },
        onClear: endDate != null
            ? () => setState(() => endDate = null)
            : null,
        clearButtonKey: const ValueKey('clear-end-date'),
      ),
    );
  }

  Widget _startDateField(BuildContext context) => AppField(
    label: 'startDate'.tr(),
    child: AppPickerField(
      value: DateFormat(
        'd MMM yyyy',
        context.locale.toString(),
      ).format(startDate),
      placeholder: 'startDate'.tr(),
      onTap: () async {
        final picked = await showAppDatePicker(context, initial: startDate);
        if (!mounted || picked == null) return;
        setState(() => _applyStartDate(picked));
      },
    ),
  );

  Widget _meetingTimeField(BuildContext context) => AppField(
    label: 'meetingTime'.tr(),
    child: AppPickerField(
      value: DateFormat('HH:mm', 'en').format(startDate),
      placeholder: 'meetingTime'.tr(),
      onTap: () async {
        final picked = await showAppDatePicker(
          context,
          initial: startDate,
          mode: CupertinoDatePickerMode.time,
        );
        if (!mounted || picked == null) return;
        _applyMeetingTime(picked);
      },
    ),
  );

  Widget _meetingReminderField(BuildContext context) => AppField(
    label: 'notifyBeforeMeeting'.tr(),
    hint: 'meetingReminderHint'.tr(),
    child: AppPickerField(
      value: _offsetLabel(_reminderOffsetMinutes),
      placeholder: 'select'.tr(),
      onTap: () async {
        final picked = await showAppPicker<int>(
          context: context,
          title: 'notifyBeforeMeeting'.tr(),
          options: _offsetOptions.keys.toList(),
          current: _reminderOffsetMinutes,
          label: _offsetLabel,
        );
        if (!mounted || picked == null || picked is! int) return;
        setState(() => _reminderOffsetMinutes = picked);
      },
    ),
  );

  Widget _sectionRecorded(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _pair(
        AppField(
          label: 'hours'.tr(),
          child: _numberField(hoursController, decimal: false),
        ),
        AppField(
          label: 'minutes'.tr(),
          child: _numberField(minutesController, decimal: false),
        ),
      ),
      for (final (label, time) in [
        ('timerStart', widget.task?.timerStartAt),
        if (widget.task?.timerStartAt != null)
          ('timerEnd', widget.task?.timerEndAt),
      ])
        if (time != null)
          Text(
            '${label.tr()}: ${DateFormat('yyyy-MM-dd HH:mm', 'en').format(time)}',
            style: AppText.bodySecondary(context),
          ),
    ],
  );

      Widget _sectionAssignees(BuildContext context) =>
          Selector<ProjectProvider, List<ProjectMember>>(
            selector: (_, p) => p.getMembers(_projectId),
            builder: (context, members, _) {
              if (members.isEmpty) {
                return Text(
                  'addMembersFirst'.tr(),
                  style: AppText.caption(context),
                );
              }
              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: members.map((m) {
                  final selected = selectedAssigneeIds.contains(m.id);
                  final color = Color(m.color);
                  return AppClickable(
                    onTap: () {
                      setState(() {
                        if (selected) {
                          selectedAssigneeIds.remove(m.id);
                        } else {
                          selectedAssigneeIds.add(m.id);
                        }
                      });
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? color.withValues(alpha: 0.2)
                            : AppColors.elevatedBackground(context),
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                        border: Border.all(
                          color: selected
                              ? color
                              : AppColors.separator(context),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.25),
                              shape: BoxShape.circle,
                            ),
                          child: Text(
                            m.initials,
                            style: AppText.caption(context).copyWith(
                              fontWeight: FontWeight.w600,
                              color: color,
                            ),
                          ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            m.name,
                            style: AppText.body(context).copyWith(
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          );
  
  Widget _numberField(
    TextEditingController controller, {
    String? key,
    bool decimal = true,
  }) => AppTextField(
    key: key == null ? null : ValueKey(key),
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
  );

  Future<void> _pickCurrency() async {
    final picked = await showAppPicker<String>(
      context: context,
      title: 'selectCurrency'.tr(),
      options: settingsProvider.listCurency,
      current: _currency,
      label: (currency) => currency.tr(),
    );
    if (!mounted || picked is! String) return;
    setState(() => _currency = picked);
  }

      Widget _sectionPayment(BuildContext context) => TaskFormPaymentSection(
        sectionKey: _paymentKey,
        isPaid: isPaid,
        paymentError: _paymentError,
        selectedPaymentMethodId: selectedPaymentMethodId,
        onPaidChanged: (value) {
          setState(() {
            isPaid = value;
            if (!value) _paymentError = null;
          });
        },
        onMethodSelected: (id) {
          setState(() {
            selectedPaymentMethodId = id;
            _paymentError = null;
          });
        },
      );
  
      Widget _sectionChecklist(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'todoList'.tr(),
                style: AppText.body(context).copyWith(fontWeight: FontWeight.w600),
              ),
              Row(
                children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  child: const FaIcon(
                    FontAwesomeIcons.arrowDownShortWide,
                    size: 20,
                  ),
                    onPressed: () {
                      setState(() {
                        subTasks.sort((a, b) {
                          if (a['isDone'] == b['isDone']) return 0;
                          return a['isDone'] ? 1 : -1;
                        });
                      });
                    },
                  ),
                  const SizedBox(width: AppSpacing.lg),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  child: const FaIcon(
                    FontAwesomeIcons.circlePlus,
                    size: 20,
                  ),
                    onPressed: () {
                      if (todoController.text.isNotEmpty) {
                        setState(() {
                          subTasks.add({
                            'title': todoController.text,
                            'isDone': false,
                          });
                          todoController.clear();
                        });
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ValueListenableBuilder<String?>(
            valueListenable: _listeningFieldNotifier,
            builder: (context, listeningField, _) => CupertinoTextField(
              decoration: AppCard.container(context, radius: AppRadius.md),
              controller: todoController,
              placeholderStyle: AppText.placeholder(context),
              placeholder: listeningField == 'todo'
                  ? 'listening'.tr()
                  : 'todoPlaceholder'.tr(),
              padding: const EdgeInsets.all(AppSpacing.md),
              suffix: _buildMicSuffix(todoController, 'todo'),
              onSubmitted: (value) {
                if (value.isNotEmpty) {
                  setState(() {
                    subTasks.add({
                      'title': value,
                      'isDone': false,
                    });
                    todoController.clear();
                  });
                }
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (subTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: Text(
                  'noTasksYet'.tr(),
                style: AppText.bodySecondary(context),
                ),
              ),
            )
          else
            Theme(
              data: CupertinoTheme.brightnessOf(context) == Brightness.dark
                  ? ThemeData.dark()
                  : ThemeData.light(),
              child: Material(
                color: Colors.transparent,
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: subTasks.length,
                  onReorderItem: (oldIndex, newIndex) {
                    setState(() {
                      final item = subTasks.removeAt(oldIndex);
                      subTasks.insert(newIndex, item);
                    });
                  },
                  itemBuilder: (context, index) {
                    final todo = subTasks[index];
                    return Container(
                      key: ObjectKey(todo),
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      color: Colors.transparent,
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                subTasks[index]['isDone'] =
                                    !subTasks[index]['isDone'];
                              });
                            },
                            child: FaIcon(
                              todo['isDone']
                                  ? FontAwesomeIcons.solidCircleCheck
                                  : FontAwesomeIcons.circle,
                            color: todo['isDone']
                                ? AppColors.success(context)
                                : AppColors.secondaryLabel(context),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              todo['title'],
                              style: TextStyle(
                                decoration: todo['isDone']
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: todo['isDone']
                                    ? AppColors.secondaryLabel(context)
                                    : null,
                              ),
                            ),
                          ),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(44, 44),
                          child: FaIcon(
                            FontAwesomeIcons.trashCan,
                            color: AppColors.secondaryLabel(context),
                            size: 18,
                            semanticLabel: 'delete'.tr(),
                          ),
                            onPressed: () {
                              setState(() {
                                subTasks.removeAt(index);
                              });
                            },
                          ),
                          ReorderableDragStartListener(
                            index: index,
                            child: Container(
                              padding: EdgeInsets.only(left: AppSpacing.sm),
                              child: FaIcon(
                                FontAwesomeIcons.gripLines,
                                color: AppColors.secondaryLabel(context),
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      );
  
  static const Map<String, IconData> _typeIcons = {
    'newFeature': CupertinoIcons.sparkles,
    'bug': CupertinoIcons.ant,
    'enhancement': CupertinoIcons.arrow_up_right,
    'meeting': CupertinoIcons.calendar,
  };
}
