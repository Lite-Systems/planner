import 'package:planner/core/utils/app_colors.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Colors, Material, Theme, ThemeData;
import 'package:planner/core/widgets/app_form.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:uuid/uuid.dart';

import '../../../../models/project_task.dart';
import '../../../../providers/project_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/speech_parser.dart';

class VoiceTaskSheet extends StatefulWidget {
  final String projectId;

  const VoiceTaskSheet({super.key, required this.projectId});

  @override
  State<VoiceTaskSheet> createState() => _VoiceTaskSheetState();
}

class _VoiceTaskSheetState extends State<VoiceTaskSheet> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _speechEnabled = false;
  String _wordsSpoken = "";

  final TextEditingController _taskNameController = TextEditingController();
  final List<String> _subtasks = [];
  final TextEditingController _newSubtaskController = TextEditingController();
  String? _snapshot;

  bool _hasDraft() {
    return _taskNameController.text.trim().isNotEmpty ||
        _newSubtaskController.text.trim().isNotEmpty ||
        _subtasks.isNotEmpty ||
        _wordsSpoken.isNotEmpty;
  }

  Future<void> _maybeClose() async {
    if (!_hasDraft()) {
      Navigator.pop(context);
      return;
    }
    if (await showDiscardChangesDialog(context) && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  @override
  void dispose() {
    _speech.stop();
    _taskNameController.dispose();
    _newSubtaskController.dispose();
    super.dispose();
  }

  /// Initialize speech recognition
  Future<void> _initSpeech() async {
    try {
      _speechEnabled = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            setState(() => _isListening = false);
          }
        },
        onError: (val) {
          setState(() {
            _isListening = false;
          });
        },
      );
      if (_speechEnabled) {
        _startListening();
      }
    } catch (e) {
      setState(() {
        _speechEnabled = false;
      });
    }
  }

  /// Start speech listening
  void _startListening() async {
    if (!_speechEnabled) return;
    _wordsSpoken = "";
    setState(() {
      _isListening = true;
    });

    final locale = context.locale.languageCode; // 'ar' or 'en'
    final localeId = locale == 'ar' ? 'ar-EG' : 'en-US';

    await _speech.listen(
      onResult: (result) {
        setState(() {
          _wordsSpoken = result.recognizedWords;
          if (_wordsSpoken.isNotEmpty) {
            _parseWords(_wordsSpoken);
          }
        });
      },
      listenOptions: stt.SpeechListenOptions(
        localeId: localeId,
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 4),
        cancelOnError: true,
        partialResults: true,
      ),
    );
  }

  /// Stop speech listening
  void _stopListening() async {
    await _speech.stop();
    setState(() {
      _isListening = false;
    });
  }

  /// Parse the recognized words and populate task & subtasks
  void _parseWords(String speechText) {
    final parsed = SpeechParser.parse(speechText);
    _taskNameController.text = parsed['taskName'] ?? '';

    final List<dynamic> parsedSubs = parsed['subtasks'] ?? [];
    _subtasks.clear();
    for (final sub in parsedSubs) {
      if (sub.toString().isNotEmpty) {
        _subtasks.add(sub.toString());
      }
    }
  }

  /// Save task and subtasks
  void _saveTask() {
    final taskName = _taskNameController.text.trim();
    if (taskName.isEmpty) return;

    final projectProvider = Provider.of<ProjectProvider>(
      context,
      listen: false,
    );
    final settingsProvider = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );

    // Map subtasks to DB format: List<Map<String, dynamic>>
    final formattedSubtasks = _subtasks
        .map((title) => {'title': title, 'isDone': false})
        .toList();

    final newTask = ProjectTask(
      id: const Uuid().v4(),
      projectId: widget.projectId,
      name: taskName,
      details: _wordsSpoken.isNotEmpty ? 'Spoken input: "$_wordsSpoken"' : '',
      startDate: DateTime.now(),
      currency: settingsProvider.currency,
      subTasks: formattedSubtasks,
      status: 'toDo',
      type: 'newFeature',
      attachments: const [],
      cost: 0.0,
    );

    projectProvider.addTask(newTask);
    _snapshot = '';
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    _snapshot ??= '';

    return AppLayout.sheet(
      context,
      Container(
        height: MediaQuery.sizeOf(context).height * 0.85,
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.surfaceDarkAlt
              : AppColors.elevatedBackground(context),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.xxl),
          ),
        ),
        child: Theme(
          data: isDark ? ThemeData.dark() : ThemeData.light(),
          child: Material(
            color: Colors.transparent,
            child: Column(
              children: [
                // ── Drag Handle ──────────────────────────────────────────
                const SizedBox(height: 8),
                Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.separator(context),
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                ),
                const SizedBox(height: 12),

                // ── Header ────────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  key: const ValueKey('header'),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 44),
                        onPressed: _maybeClose,
                        child: Text('cancel'.tr()),
                      ),
                      Flexible(
                        child: Text(
                          'voiceSheetTitle'.tr(),
                          textAlign: TextAlign.center,
                          style: AppText.body(
                            context,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _taskNameController,
                        builder: (context, value, _) {
                          final canSave = value.text.trim().isNotEmpty;
                          return CupertinoButton(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(44, 44),
                            onPressed: canSave ? _saveTask : null,
                            child: Text(
                              'save'.tr(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Container(height: 0.8, color: AppColors.separator(context)),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    children: [
                      // ── Visual Sound Wave / Mic Button ──────────────────────
                      Center(
                        child: Column(
                          children: [
                            Semantics(
                              button: true,
                              label: _isListening
                                  ? 'listening'.tr()
                                  : 'tapMicToSpeak'.tr(),
                              child: CupertinoButton(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(44, 44),
                                onPressed: () {
                                  if (_isListening) {
                                    _stopListening();
                                  } else {
                                    _startListening();
                                  }
                                },
                                child: Container(
                                  width: 72,
                                  height: 72,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppColors.primary,
                                  ),
                                  child: Icon(
                                    _isListening
                                        ? CupertinoIcons.stop_fill
                                        : CupertinoIcons.mic_fill,
                                    color: AppColors.onPrimary,
                                    size: 32,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _isListening
                                  ? 'listening'.tr()
                                  : 'tapMicToSpeak'.tr(),
                              style: AppText.body(
                                context,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            if (_isListening)
                              _buildWaveform()
                            else
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: Text(
                                  'speechTip'.tr(),
                                  textAlign: TextAlign.center,
                                  style: AppText.caption(
                                    context,
                                  ).copyWith(fontStyle: FontStyle.italic),
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // ── Realtime speech text area ─────────────────────────────
                      if (_wordsSpoken.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.cardBackground(context),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: AppColors.separator(context),
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            '"$_wordsSpoken"',
                            style: AppText.caption(
                              context,
                            ).copyWith(fontStyle: FontStyle.italic),
                          ),
                        ),

                      const SizedBox(height: 20),

                      // ── Parsed Result Preview Card ────────────────────────────
                      Text(
                        'voiceParsingPreview'.tr().toUpperCase(),
                        style: AppText.caption(context).copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 8),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardBackground(context),
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(
                            color: AppColors.separator(context),
                            width: 0.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Main Task Name Input
                            Text(
                              'taskNamePlaceholder'.tr(),
                              style: AppText.bodySecondary(context),
                            ),
                            const SizedBox(height: 6),
                            CupertinoTextField(
                              controller: _taskNameController,
                              placeholder: 'taskNamePlaceholder'.tr(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.surfaceDarkAlt
                                    : AppColors.elevatedBackground(context),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                              style: AppText.body(
                                context,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 16),

                            // Subtasks list header
                            Row(
                              children: [
                                Icon(
                                  CupertinoIcons.list_bullet,
                                  size: 14,
                                  color: AppColors.secondaryLabel(context),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'subtasksList'.tr(),
                                  style: AppText.bodySecondary(context),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // Subtasks list items
                            if (_subtasks.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8.0,
                                ),
                                child: Text(
                                  'noTasksYet'.tr(),
                                  style: AppText.caption(context),
                                ),
                              )
                            else
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _subtasks.length,
                                itemBuilder: (context, idx) {
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.surfaceDarkAlt
                                          : AppColors.elevatedBackground(
                                              context,
                                            ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          CupertinoIcons.circle,
                                          size: 14,
                                          color: AppColors.secondaryLabel(
                                            context,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _subtasks[idx],
                                            style: AppText.body(context),
                                          ),
                                        ),
                                        CupertinoButton(
                                          padding: EdgeInsets.zero,
                                          minimumSize: const Size(44, 44),
                                          onPressed: () {
                                            setState(() {
                                              _subtasks.removeAt(idx);
                                            });
                                          },
                                          child: Icon(
                                            CupertinoIcons.xmark_circle_fill,
                                            size: 20,
                                            color: AppColors.secondaryLabel(
                                              context,
                                            ),
                                            semanticLabel: 'delete'.tr(),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),

                            const SizedBox(height: 10),

                            // Quick subtask entry row
                            Row(
                              children: [
                                Expanded(
                                  child: CupertinoTextField(
                                    controller: _newSubtaskController,
                                    placeholder: 'subtaskNamePlaceholder'.tr(),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.surfaceDarkAlt
                                          : AppColors.elevatedBackground(
                                              context,
                                            ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
                                    ),
                                    onSubmitted: (val) {
                                      _addSubtask();
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                CupertinoButton(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(44, 44),
                                  onPressed: _addSubtask,
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: AppColors.elevatedBackground(
                                        context,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.md,
                                      ),
                                      border: Border.all(
                                        color: AppColors.separator(context),
                                      ),
                                    ),
                                    child: Icon(
                                      CupertinoIcons.plus,
                                      color: AppColors.primaryText(context),
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Permission/Initialization error warning
                      if (!_speechEnabled && !_isListening)
                        Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.elevatedBackground(context),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(
                                color: AppColors.separator(context),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  CupertinoIcons.exclamationmark_triangle_fill,
                                  color: AppColors.primaryText(context),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'permissionDenied'.tr(),
                                    style: AppText.caption(
                                      context,
                                    ).copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                CupertinoButton(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(44, 44),
                                  onPressed: _initSpeech,
                                  child: Text(
                                    'retry'.tr(),
                                    style: AppText.caption(context).copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryText(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Add a subtask manually
  void _addSubtask() {
    final val = _newSubtaskController.text.trim();
    if (val.isNotEmpty) {
      setState(() {
        _subtasks.add(val);
        _newSubtaskController.clear();
      });
    }
  }

  /// Builds a beautiful pulsing equalizer animation row
  Widget _buildWaveform() {
    final barColor = AppColors.primaryText(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(7, (index) {
        return Container(
          width: 4,
          height: 12 + (index % 3 == 0 ? 12 : 6),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: barColor,
            borderRadius: BorderRadius.circular(AppRadius.xs),
          ),
        );
      }),
    );
  }
}
