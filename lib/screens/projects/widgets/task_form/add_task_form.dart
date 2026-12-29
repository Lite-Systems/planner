import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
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
  bool _openCost = false;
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
    _openCost =
        t.estimatedTime > 0 || t.timeSpentInSeconds > 0 || t.cost > 0;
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
                  ? AppColors.primary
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
        builder: (context) => CupertinoAlertDialog(
          title: Text('recordedTime'.tr()),
          content: Text('timeOverrideWarning'.tr()),
          actions: [
            CupertinoDialogAction(
              child: Text('cancel'.tr()),
              onPressed: () => Navigator.pop(context, false),
            ),
            CupertinoDialogAction(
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
        projectId: widget.projectId,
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
          builder: (context) => CupertinoAlertDialog(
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

  String _costSummary() {
    final cost = costController.text.trim();
    final est = estimatedTimeController.text.trim();
    final h = hoursController.text.trim();
    final m = minutesController.text.trim();
    final parts = <String>[];
    if (cost.isNotEmpty) parts.add('$cost $_currency');
    final recorded = <String>[];
    if (h.isNotEmpty && h != '0') recorded.add('$h ${'hours'.tr()}');
    if (m.isNotEmpty && m != '0') recorded.add('$m ${'minutes'.tr()}');
    if (recorded.isNotEmpty && est.isNotEmpty) {
      parts.add('${recorded.join(' ')} / $est ${'hours'.tr()}');
    } else if (est.isNotEmpty) {
      parts.add('$est ${'hours'.tr()}');
    }
    return parts.isEmpty ? 'notSet'.tr() : parts.join(', ');
  }

  String _peopleSummary(BuildContext context) {
    if (selectedAssigneeIds.isEmpty) return 'notSet'.tr();
    final projectProvider = Provider.of<ProjectProvider>(context, listen: false);
    final names = projectProvider
        .getMembers(widget.projectId)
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
      builder: (context) => CupertinoAlertDialog(
        title: Text('deleteTask'.tr()),
        content: Text('deleteTaskConfirm'.tr()),
        actions: [
          CupertinoDialogAction(
            child: Text('cancel'.tr()),
            onPressed: () => Navigator.pop(context),
          ),
          CupertinoDialogAction(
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
      child: _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    final wide = AppLayout.of(context).width >= 900;
    return _buildFormBody(context, wide: wide);
  }

  Widget _buildFormBody(BuildContext context, {required bool wide}) {
    final members = context.select<ProjectProvider, int>(
      (p) => p.getMembers(widget.projectId).length,
    );

    final mainColumn = Column(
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
        const SizedBox(height: AppSpacing.md),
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
        const SizedBox(height: AppSpacing.lg),
        Text('type'.tr(), style: AppText.bodySecondary(context)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: typeMap.entries.map((entry) {
            return AppFilterChip(
              key: ValueKey('task-type-${entry.key}'),
              label: entry.value,
              selected: type == entry.key,
              onTap: () => setState(() => type = entry.key),
              icon: _typeIcons[entry.key],
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (type == 'meeting')
          _buildMeetingFields(context)
        else
          _buildDueField(context),
        const SizedBox(height: AppSpacing.lg),
        Text('status'.tr(), style: AppText.bodySecondary(context)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: statusMap.entries.map((entry) {
            return AppFilterChip(
              label: entry.value,
              selected: status == entry.key,
              onTap: () => setState(() => status = entry.key),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.lg),
        _sectionChecklist(context),
      ],
    );

    final foldWidgets = <Widget>[
      if (type != 'meeting')
        TaskFormFold(
          title: 'taskFoldStartReminder'.tr(),
          summary: _scheduleSummary(),
          expanded: _openSchedule,
          forceOpen: wide,
          onToggle: () => setState(() => _openSchedule = !_openSchedule),
          child: _scheduleFoldBody(context),
        ),
      TaskFormFold(
        title: 'taskFoldCostTime'.tr(),
        summary: _costSummary(),
        expanded: _openCost,
        forceOpen: wide,
        onToggle: () => setState(() => _openCost = !_openCost),
        child: _costFoldBody(context),
      ),
      TaskFormFold(
        title: 'taskFoldPeople'.tr(),
        summary: members == 0
            ? 'notSet'.tr()
            : _peopleSummary(context),
        expanded: _openPeople,
        forceOpen: wide,
        onToggle: () => setState(() => _openPeople = !_openPeople),
        child: _peopleFoldBody(context),
      ),
      TaskFormFold(
        title: 'taskFoldPayment'.tr(),
        summary: _paymentSummary(),
        expanded: _openPayment,
        forceOpen: wide,
        onToggle: () => setState(() => _openPayment = !_openPayment),
        child: _paymentFoldBody(context),
      ),
    ];
    final folds = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < foldWidgets.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          foldWidgets[i],
        ],
      ],
    );

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: mainColumn),
          const SizedBox(width: AppSpacing.xl),
          Expanded(child: folds),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        mainColumn,
        const SizedBox(height: AppSpacing.lg),
        folds,
      ],
    );
  }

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

  Widget _buildMeetingFields(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppField(
          label: 'startDate'.tr(),
          child: AppPickerField(
            value: DateFormat('d MMM yyyy', context.locale.toString())
                .format(startDate),
            placeholder: 'startDate'.tr(),
            onTap: () async {
              final picked = await showAppDatePicker(
                context,
                initial: startDate,
              );
              if (!mounted || picked == null) return;
              setState(() => _applyStartDate(picked));
            },
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppField(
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
        ),
        const SizedBox(height: AppSpacing.md),
        AppField(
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
        ),
      ],
    );
  }

  Widget _scheduleFoldBody(BuildContext context) {
    return AppField(
      label: 'startDate'.tr(),
      child: AppPickerField(
        value: DateFormat('d MMM yyyy', context.locale.toString())
            .format(startDate),
        placeholder: 'startDate'.tr(),
        onTap: () async {
          final picked = await showAppDatePicker(
            context,
            initial: startDate,
          );
          if (!mounted || picked == null) return;
          setState(() => _applyStartDate(picked));
        },
      ),
    );
  }

  Widget _costFoldBody(BuildContext context) =>
      _sectionCostAndTime(context);

  Widget _peopleFoldBody(BuildContext context) =>
      _sectionAssignees(context);

  Widget _paymentFoldBody(BuildContext context) => _sectionPayment(context);


  Widget _sectionCostAndTime(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: CupertinoTextField(
                  decoration: AppCard.container(context, radius: AppRadius.md),
                  controller: costController,
                  placeholder: 'cost'.tr(),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  padding: const EdgeInsets.all(AppSpacing.md),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _currencyChip(context),
            ],
          ),
          if (_costIsAutoCalculated)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                'costCalculatedHint'.tr(),
                style: AppText.caption(context),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _numberField(
                  context,
                  estimatedTimeController,
                  'estimatedTimePlaceholder',
                  suffix: 'hours'.tr(),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _numberField(
                  context,
                  hourlyRateController,
                  'hourCost',
                  suffix: '/ ${'hours'.tr()}',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text('recordedTime'.tr(), style: AppText.bodySecondary(context)),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _numberField(
                  context,
                  hoursController,
                  'hours',
                  suffix: 'hours'.tr(),
                  decimal: false,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _numberField(
                  context,
                  minutesController,
                  'minutes',
                  suffix: 'minutes'.tr(),
                  decimal: false,
                ),
              ),
            ],
          ),
          if (widget.task?.timerStartAt != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${'timerStart'.tr()}: ${DateFormat('yyyy-MM-dd HH:mm', 'en').format(widget.task!.timerStartAt!)}',
              style: AppText.caption(context),
            ),
            if (widget.task?.timerEndAt != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  '${'timerEnd'.tr()}: ${DateFormat('yyyy-MM-dd HH:mm', 'en').format(widget.task!.timerEndAt!)}',
                  style: AppText.caption(context),
                ),
              ),
          ],
          if (_expectedCost > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text(
                '${'expectedCost'.tr()}: ${_expectedCost.toStringAsFixed(2)} $_currency',
                style: AppText.caption(context).copyWith(
                  color: AppColors.primaryText(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      );
  
      Widget _sectionAssignees(BuildContext context) =>
          Selector<ProjectProvider, List<ProjectMember>>(
            selector: (_, p) => p.getMembers(widget.projectId),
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
                              fontWeight: FontWeight.bold,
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
        BuildContext context,
        TextEditingController controller,
        String placeholderKey, {
        String? suffix,
        bool decimal = true,
      }) {
        final field = CupertinoTextField(
          decoration: AppCard.container(context, radius: AppRadius.md),
          controller: controller,
          placeholder: placeholderKey.tr(),
          keyboardType: TextInputType.numberWithOptions(
            decimal: decimal,
            signed: false,
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
        );
        if (suffix == null) return field;
        return Row(
          children: [
            Expanded(child: field),
            const SizedBox(width: AppSpacing.xs),
            Text(suffix, style: AppText.caption(context)),
          ],
        );
      }
  
      Widget _currencyChip(BuildContext context) =>
          CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: _showCurrencyPicker,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: AppColors.elevatedBackground(context),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.separator(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _currency,
                style: AppText.body(context).copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              FaIcon(
                FontAwesomeIcons.chevronDown,
                size: 12,
                color: AppColors.secondaryLabel(context),
              ),
            ],
          ),
        ),
      );
  
      void _showCurrencyPicker() {
        showCupertinoModalPopup(
          useRootNavigator: false,
          context: context,
          builder: (_) => CupertinoActionSheet(
            title: Text('selectCurrency'.tr()),
            actions: settingsProvider.listCurency.map((currency) {
              return CupertinoActionSheetAction(
                onPressed: () {
                  setState(() => _currency = currency);
                  Navigator.pop(context);
                },
                child: Text(currency.tr()),
              );
            }).toList(),
            cancelButton: CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.tr()),
            ),
          ),
        );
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
                style: AppText.body(context).copyWith(fontWeight: FontWeight.w700),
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
                  ? ThemeData.dark().copyWith(
                      scaffoldBackgroundColor: AppColors.surfaceDarkAlt,
                    )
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
                                ? AppColors.success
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
