import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_animate/flutter_animate.dart';

class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({
    super.key,
    this.task,
    required this.projectId,
    this.initialType,
    this.initialDueDate,
  });
  final ProjectTask? task;
  final String projectId;

  /// Preset for new tasks opened from a dedicated entry point, e.g. the
  /// "Add Meeting" button opens this screen with type `'meeting'` so the
  /// meeting scheduling section shows immediately.
  final String? initialType;

  /// Preset for new tasks added to a chosen day on Today.
  final DateTime? initialDueDate;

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
      endDate = widget.initialDueDate;
      final preset = widget.initialType;
      if (preset != null && typeMap.containsKey(preset)) {
        type = preset;
      }
    }

    // Add listeners for auto-calculation
    estimatedTimeController.addListener(_updateCost);
    hourlyRateController.addListener(_updateCost);
    hoursController.addListener(_updateCost);
    minutesController.addListener(_updateCost);
  }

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
        return CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(36, 36),
          onPressed: () => _toggleFieldSpeech(controller, fieldName),
          child: isListening
              ? const Icon(
                      CupertinoIcons.mic_fill,
                      color: CupertinoColors.destructiveRed,
                      size: 18,
                    )
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scale(
                      duration: 400.ms,
                      begin: const Offset(0.85, 0.85),
                      end: const Offset(1.15, 1.15),
                    )
              : const Icon(
                  CupertinoIcons.mic,
                  color: CupertinoColors.systemGrey2,
                  size: 18,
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
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text(widget.task == null ? 'addTask'.tr() : 'editTask'.tr()),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          child: Text('cancel'.tr()),
          onPressed: () => Navigator.pop(context),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.task != null)
              CupertinoButton(
                padding: EdgeInsets.zero,
                child: const FaIcon(
                  FontAwesomeIcons.trashCan,
                  color: CupertinoColors.destructiveRed,
                  size: 20,
                ),
                onPressed: () => _confirmDeleteTask(context),
              ),
            CupertinoButton(
              padding: EdgeInsets.zero,
              child: Text('save'.tr()),
              onPressed: () async {
                if (nameController.text.isEmpty) return;

                final provider = Provider.of<ProjectProvider>(
                  context,
                  listen: false,
                );

                final hours = int.tryParse(hoursController.text) ?? 0;
                final minutes = int.tryParse(minutesController.text) ?? 0;
                final newTimeSpentSeconds =
                    widget.task?.recordedSecondsFor(hours, minutes) ??
                    (hours * 3600) + (minutes * 60);

                bool shouldSave = true;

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
                  if (confirmed != true) shouldSave = false;
                }

                if (!shouldSave) return;

                final newTask = ProjectTask(
                  id: widget.task?.id ?? const Uuid().v4(),
                  projectId: widget.projectId,
                  name: nameController.text,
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
                  estimatedTime:
                      double.tryParse(estimatedTimeController.text) ?? 0.0,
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
                if (context.mounted) {
                  Navigator.pop(context);
                }
              },
            ),
          ],
        ),
      ),
      child: SafeArea(
        child: StatefulBuilder(
          builder: (context, setState) => _buildForm(context, setState),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, StateSetter setState) {
    final sections = <Widget>[
      _sectionInfo(context),
      _sectionCostAndTime(context, setState),
      _sectionSchedule(context, setState),
      _sectionOrganization(context, setState),
      _sectionPayment(context, setState),
      _sectionChecklist(context, setState),
    ];

    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.lg),
          children[i],
        ],
      ],
    );

    final wide = AppLayout.of(context).width >= 900;
    final form = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: column(sections.sublist(0, 3))),
              const SizedBox(width: AppSpacing.xl),
              Expanded(child: column(sections.sublist(3))),
            ],
          )
        : column(sections);

    return AppLayout.constrain(
      SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        child: form,
      ),
      maxWidth: wide ? 980 : AppLayout.formMaxWidth,
    );
  }

  Widget _sectionInfo(BuildContext context) => _FormSection(
    title: 'sectionTaskInfo',
    children: [
      ValueListenableBuilder<String?>(
        valueListenable: _listeningFieldNotifier,
        builder: (context, listeningField, _) => CupertinoTextField(
          decoration: AppCard.container(context, radius: AppRadius.md),
          controller: nameController,
          placeholder: listeningField == 'name'
              ? 'listening'.tr()
              : 'taskName'.tr(),
          padding: const EdgeInsets.all(AppSpacing.md),
          suffix: _buildMicSuffix(nameController, 'name'),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      ValueListenableBuilder<String?>(
        valueListenable: _listeningFieldNotifier,
        builder: (context, listeningField, _) => CupertinoTextField(
          decoration: AppCard.container(context, radius: AppRadius.md),
          controller: detailsController,
          placeholder: listeningField == 'details'
              ? 'listening'.tr()
              : 'details'.tr(),
          padding: const EdgeInsets.all(AppSpacing.md),
          maxLines: 4,
          minLines: 2,
          suffix: _buildMicSuffix(detailsController, 'details'),
        ),
      ),
    ],
  );

  Widget _sectionCostAndTime(BuildContext context, StateSetter setState) =>
      _FormSection(
    title: 'sectionCostTime',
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
          _currencyChip(context, setState),
        ],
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
          style: TextStyle(
            fontSize: 13,
            color: AppColors.secondaryLabel(context),
          ),
        ),
        if (widget.task?.timerEndAt != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              '${'timerEnd'.tr()}: ${DateFormat('yyyy-MM-dd HH:mm', 'en').format(widget.task!.timerEndAt!)}',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.secondaryLabel(context),
              ),
            ),
          ),
      ],
      if (_expectedCost > 0) ...[
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              Text(
                '${'expectedCost'.tr()}: ',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.secondaryLabel(context),
                ),
              ),
              Text(
                '${_expectedCost.toStringAsFixed(2)} $_currency',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    ],
  );

  Widget _numberField(
    BuildContext context,
    TextEditingController controller,
    String placeholderKey, {
    String? suffix,
    bool decimal = true,
  }) => CupertinoTextField(
    decoration: AppCard.container(context, radius: AppRadius.md),
    controller: controller,
    placeholder: placeholderKey.tr(),
    keyboardType: TextInputType.numberWithOptions(
      decimal: decimal,
      signed: false,
    ),
    padding: const EdgeInsets.all(AppSpacing.md),
    suffix: suffix == null
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Text(
              suffix,
              style: TextStyle(color: AppColors.secondaryLabel(context)),
            ),
          ),
  );

  Widget _currencyChip(BuildContext context, StateSetter setState) =>
      CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    onPressed: () => _showCurrencyPicker(setState),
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

  void _showCurrencyPicker(StateSetter setState) {
    showCupertinoModalPopup(
      useRootNavigator: false,
      context: context,
      builder: (_) => CupertinoActionSheet(
        title: Text('selectCurrency'.tr()),
        actions: settingsProvider.listCurency.map((currency) {
          return CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _currency = currency;
              });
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

  Widget _sectionSchedule(BuildContext context, StateSetter setState) =>
      _FormSection(
    title: 'sectionSchedule',
    children: [
      Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.elevatedBackground(context),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('startDate'.tr()),
            CupertinoButton(
              padding: EdgeInsets.zero,
              child: Text(
                DateFormat('yyyy-MM-dd', 'en').format(startDate),
                style: TextStyle(color: AppColors.primaryText(context)),
              ),
              onPressed: () {
                showCupertinoModalPopup(
                  useRootNavigator: false,
                  context: context,
                  builder: (context) => Container(
                    height: 216,
                    padding: const EdgeInsets.only(top: 6.0),
                    margin: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom,
                    ),
                    color: AppColors.cardBackground(context),
                    child: SafeArea(
                      top: false,
                      child: CupertinoDatePicker(
                        initialDateTime: startDate,
                        mode: CupertinoDatePickerMode.date,
                        use24hFormat: true,
                        onDateTimeChanged: (DateTime newDate) {
                          setState(() => _applyStartDate(newDate));
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.elevatedBackground(context),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text('endDate'.tr())),
            if (endDate != null)
              CupertinoButton(
                key: const ValueKey('clear-end-date'),
                padding: EdgeInsets.zero,
                onPressed: () => setState(() => endDate = null),
                child: Icon(
                  CupertinoIcons.clear_circled_solid,
                  size: 18,
                  color: AppColors.secondaryLabel(context),
                  semanticLabel: 'clearEndDate'.tr(),
                ),
              ),
            CupertinoButton(
              key: const ValueKey('end-date'),
              padding: EdgeInsets.zero,
              child: Text(
                endDate != null
                    ? DateFormat('yyyy-MM-dd', 'en').format(endDate!)
                    : 'notSet'.tr(),
                style: TextStyle(color: AppColors.primaryText(context)),
              ),
              onPressed: () {
                final firstDay = DateUtils.dateOnly(startDate);
                final current = DateUtils.dateOnly(endDate ?? startDate);
                final initial = current.isBefore(firstDay) ? firstDay : current;
                // The picker reports only scrolls, so select its first value.
                setState(() => endDate = initial);
                showCupertinoModalPopup(
                  useRootNavigator: false,
                  context: context,
                  builder: (context) => Container(
                    height: 216,
                    padding: const EdgeInsets.only(top: 6.0),
                    margin: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom,
                    ),
                    color: AppColors.cardBackground(context),
                    child: SafeArea(
                      top: false,
                      child: CupertinoDatePicker(
                        initialDateTime: initial,
                        mode: CupertinoDatePickerMode.date,
                        use24hFormat: true,
                        minimumDate: firstDay,
                        onDateTimeChanged: (DateTime newDate) {
                          setState(() {
                            endDate = newDate;
                          });
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
      if (type == 'meeting') ...[
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.elevatedBackground(context),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'meetingSchedule'.tr(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('meetingTime'.tr()),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: Text(
                      DateFormat('HH:mm', 'en').format(startDate),
                      style: TextStyle(
                        color: AppColors.primaryText(context),
                      ),
                    ),
                    onPressed: () {
                      showCupertinoModalPopup(
                        useRootNavigator: false,
                        context: context,
                        builder: (context) => Container(
                          height: 216,
                          padding: const EdgeInsets.only(top: 6.0),
                          margin: EdgeInsets.only(
                            bottom: MediaQuery.viewInsetsOf(context).bottom,
                          ),
                          color: AppColors.cardBackground(context),
                          child: SafeArea(
                            top: false,
                            child: CupertinoDatePicker(
                              initialDateTime: startDate,
                              mode: CupertinoDatePickerMode.time,
                              use24hFormat: true,
                              onDateTimeChanged: _applyMeetingTime,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'notifyBeforeMeeting'.tr(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _offsetLabel(_reminderOffsetMinutes),
                          style: TextStyle(
                            color: AppColors.primaryText(context),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const FaIcon(
                          FontAwesomeIcons.chevronDown,
                          size: 12,
                        ),
                      ],
                    ),
                    onPressed: () {
                      showCupertinoModalPopup(
                        useRootNavigator: false,
                        context: context,
                        builder: (context) => CupertinoActionSheet(
                          title: Text('notifyBeforeMeeting'.tr()),
                          actions: _offsetOptions.keys.map((minutes) {
                            return CupertinoActionSheetAction(
                              onPressed: () {
                                setState(() {
                                  _reminderOffsetMinutes = minutes;
                                });
                                Navigator.pop(context);
                              },
                              child: Text(_offsetLabel(minutes)),
                            );
                          }).toList(),
                          cancelButton: CupertinoActionSheetAction(
                            onPressed: () => Navigator.pop(context),
                            child: Text('cancel'.tr()),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'meetingReminderHint'.tr(),
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryLabel(context),
                ),
              ),
            ],
          ),
        ),
      ],
    ],
  );

  Widget _sectionOrganization(BuildContext context, StateSetter setState) =>
      _FormSection(
    title: 'sectionOrganization',
    children: [
      Text('status'.tr(), style: AppText.bodySecondary(context)),
      const SizedBox(height: AppSpacing.sm),
      CupertinoSlidingSegmentedControl<String>(
        backgroundColor: AppColors.elevatedBackground(context),
        thumbColor: AppColors.cardBackground(context),
        groupValue: status,
        children: statusMap.map(
          (key, value) => MapEntry(
            key,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(value),
            ),
          ),
        ),
        onValueChanged: (value) {
          if (value == null) return;
          setState(() {
            status = value;
          });
        },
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
      Text('assignees'.tr(), style: AppText.bodySecondary(context)),
      const SizedBox(height: AppSpacing.sm),
      Consumer<ProjectProvider>(
        builder: (context, projectProvider, _) {
          final members = projectProvider.getMembers(widget.projectId);
          if (members.isEmpty) {
            return Text(
              'addMembersFirst'.tr(),
              style: TextStyle(
                fontSize: 13,
                color: AppColors.secondaryLabel(context),
              ),
            );
          }
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: members.map((m) {
              final selected = selectedAssigneeIds.contains(m.id);
              final color = Color(m.color);
              return GestureDetector(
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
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
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        m.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    ],
  );

  Widget _sectionPayment(BuildContext context, StateSetter setState) =>
      _FormSection(
    title: 'sectionPayment',
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('isPaid'.tr()),
          CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: isPaid,
            onChanged: (value) {
              setState(() {
                isPaid = value;
              });
            },
          ),
        ],
      ),
      if (isPaid) ...[
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Divider(height: 1),
        ),
        Consumer<WalletProvider>(
          builder: (context, walletProvider, _) {
            final method = walletProvider.paymentMethods
                .where((m) => m.id == selectedPaymentMethodId)
                .firstOrNull;

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('paymentMethod'.tr()),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  child: Text(
                    method?.name ?? 'select'.tr(),
                    style: TextStyle(
                      color: AppColors.primaryText(context),
                    ),
                  ),
                  onPressed: () {
                    showCupertinoModalPopup(
                      useRootNavigator: false,
                      context: context,
                      builder: (context) => CupertinoActionSheet(
                        title: Text('selectPaymentMethod'.tr()),
                        actions: walletProvider.paymentMethods
                            .map((m) {
                          return CupertinoActionSheetAction(
                            onPressed: () {
                              setState(() {
                                selectedPaymentMethodId = m.id;
                              });
                              Navigator.pop(context);
                            },
                            child: Text(m.name),
                          );
                        }).toList(),
                        cancelButton: CupertinoActionSheetAction(
                          onPressed: () => Navigator.pop(context),
                          child: Text('cancel'.tr()),
                        ),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    ],
  );

  Widget _sectionChecklist(BuildContext context, StateSetter setState) =>
      _FormSection(
    title: 'todoList',
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'todoList'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Row(
            children: [
              CupertinoButton(
                padding: EdgeInsets.zero,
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
          padding: const EdgeInsets.all(10),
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
              style: TextStyle(
                color: AppColors.secondaryLabel(context),
                fontSize: 14,
              ),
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
                              ? CupertinoColors.activeGreen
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
                        child: const FaIcon(
                          FontAwesomeIcons.trashCan,
                          color: CupertinoColors.systemRed,
                          size: 18,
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

class _FormSection extends StatelessWidget {
  const _FormSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: AppCard.container(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.tr(),
          style: AppText.body(context).copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        ...children,
      ],
    ),
  );
}
