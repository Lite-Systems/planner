import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/file_persist.dart';
import 'package:planner/core/utils/form_route.dart';
import 'package:planner/core/utils/icon_utils.dart';
import 'package:planner/core/utils/project_colors.dart';
import 'package:planner/core/utils/repositories.dart';
import 'package:planner/core/widgets/app_form.dart';
import 'package:planner/core/widgets/app_pickers.dart';
import 'package:planner/models/project.dart';
import 'package:planner/providers/agent_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/screens/assistant/widgets/repositories_field.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/utils/app_colors.dart';
import 'project_cover.dart';
import '../../../core/widgets/app_alert.dart';

const _projectIcons = [
  0xe19f,
  0xe30a,
  0xe8d0,
  0xe1b1,
  0xeacc,
  0xe8cc,
  0xe406,
  0xeb3f,
  0xe0b0,
  0xe54c,
  0xe838,
  0xe8f6,
  0xe84f,
  0xe8f0,
];

class ProjectDialog {
  static void show(BuildContext context, {Project? project}) =>
      openForm<void>(context, _ProjectDialogSheet(project: project));
}

class _ProjectDialogSheet extends StatefulWidget {
  const _ProjectDialogSheet({this.project});

  final Project? project;

  @override
  State<_ProjectDialogSheet> createState() => _ProjectDialogSheetState();
}

class _ProjectDialogSheetState extends State<_ProjectDialogSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _customerController;
  late final TextEditingController _repositoriesController;
  final _scrollController = ScrollController();
  final _nameFocus = FocusNode();
  final _nameKey = GlobalKey();
  final _repositoriesFocus = FocusNode();
  final _repositoriesKey = GlobalKey();
  DateTime? _endDate;
  String? _imagePath;
  late String _coverType;
  late int _icon;

  /// Known before saving, because the colour is stored under it.
  late final String _id;
  late int _color;
  bool _isSaving = false;
  String? _nameError;
  String? _repositoriesError;
  late final String _snapshot;
  late final _changes = Listenable.merge([
    _nameController,
    _descriptionController,
    _customerController,
    _repositoriesController,
  ]);

  @override
  void initState() {
    super.initState();
    final project = widget.project;
    _nameController = TextEditingController(text: project?.name ?? '');
    _descriptionController = TextEditingController(
      text: project?.description ?? '',
    );
    _customerController = TextEditingController(text: project?.customer ?? '');
    _repositoriesController = TextEditingController(
      text: project == null
          ? ''
          : context
                    .read<AgentProvider?>()
                    ?.repositoriesOf(project.id)
                    .join('\n') ??
                '',
    );
    _endDate = project?.endDate;
    _imagePath = project?.imagePath;
    _coverType = project?.coverType ?? Project.coverImage;
    _icon = project?.icon ?? _projectIcons.first;
    _id = project?.id ?? const Uuid().v4();
    final provider = context.read<ProjectProvider>();
    _color = project == null
        ? _leastUsedColor(provider)
        : provider.projectColor(_id);
    _snapshot = _serialize();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _customerController.dispose();
    _repositoriesController.dispose();
    _scrollController.dispose();
    _nameFocus.dispose();
    _repositoriesFocus.dispose();
    super.dispose();
  }

  /// Keeps new projects apart from those already on the page.
  static int _leastUsedColor(ProjectProvider provider) {
    final used = List.filled(ProjectColors.hues.length, 0);
    for (final project in provider.projects) {
      if (project.status != 'archived') {
        used[provider.projectColor(project.id)]++;
      }
    }
    var least = 0;
    for (var i = 1; i < used.length; i++) {
      if (used[i] < used[least]) least = i;
    }
    return least;
  }

  String _serialize() => [
    _nameController.text,
    _descriptionController.text,
    _customerController.text,
    _repositoriesController.text,
    _endDate?.toIso8601String() ?? '',
    _coverType,
    _imagePath ?? '',
    '$_icon',
    '$_color',
  ].join('\u0001');

  bool _isDirty() => _serialize() != _snapshot;

  Future<void> _pickEndDate() async {
    final initial = _endDate ?? DateTime.now();
    final picked = await showAppDatePicker(context, initial: initial);
    if (picked != null) setState(() => _endDate = picked);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_nameController.text.trim().isEmpty) {
      setState(() => _nameError = 'pleaseEnterName'.tr());
      await focusFirstInvalidField(
        context,
        _scrollController,
        _nameKey,
        _nameFocus,
      );
      return;
    }
    final repositories = parseRepositories(_repositoriesController.text);
    if (repositories == null) {
      setState(() => _repositoriesError = 'repositoriesInvalid'.tr());
      await focusFirstInvalidField(
        context,
        _scrollController,
        _repositoriesKey,
        _repositoriesFocus,
      );
      return;
    }
    setState(() {
      _nameError = null;
      _isSaving = true;
    });

    try {
      var persistedImage = _imagePath;
      if (persistedImage != null &&
          persistedImage != widget.project?.imagePath) {
        persistedImage = await FilePersist.copyToDocuments(persistedImage);
      }

      final customer = _customerController.text.trim();
      final newProject = Project(
        id: _id,
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        endDate: _endDate,
        status: widget.project?.status ?? 'active',
        imagePath: persistedImage,
        customer: customer.isEmpty ? null : customer,
        coverType: _coverType,
        icon: _icon,
      );

      if (!mounted) return;
      final provider = Provider.of<ProjectProvider>(context, listen: false);
      // Untouched, a project keeps following its automatic colour.
      if (_color != provider.projectColor(_id)) {
        await provider.setProjectColor(_id, _color);
      }
      if (widget.project == null) {
        await provider.addProject(newProject);
      } else {
        await provider.updateProject(newProject);
      }
      if (!mounted) return;
      await context.read<AgentProvider?>()?.setRepositories(
        newProject.id,
        repositories,
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
        await showCupertinoDialog<void>(
          useRootNavigator: false,
          context: context,
          builder: (context) => AppAlert(
            content: Text('saveFailed'.tr()),
            actions: [
              AppAlertAction(
                onPressed: () => Navigator.pop(context),
                child: Text('confirm'.tr()),
              ),
            ],
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final endLabel = _endDate == null
        ? null
        : DateFormat.yMMMd(locale).format(_endDate!);

    return AppFormPage(
      title: widget.project == null ? 'addProject'.tr() : 'editProject'.tr(),
      changes: _changes,
      isDirty: _isDirty,
      isSaving: _isSaving,
      onSave: _save,
      scrollController: _scrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KeyedSubtree(
            key: _nameKey,
            child: AppField(
              label: 'projectName'.tr(),
              error: _nameError,
              child: AppTextField(
                controller: _nameController,
                focusNode: _nameFocus,
                error: _nameError != null,
                onChanged: (_) => setState(() => _nameError = null),
              ),
            ),
          ),
          AppField(
            label: 'projectCustomer'.tr(),
            child: AppTextField(controller: _customerController),
          ),
          AppField(
            label: 'endDate'.tr(),
            child: AppPickerField(
              value: endLabel,
              placeholder: 'notSet'.tr(),
              onTap: _pickEndDate,
              onClear: _endDate == null
                  ? null
                  : () => setState(() => _endDate = null),
            ),
          ),
          AppField(
            label: 'description'.tr(),
            child: AppTextField(
              controller: _descriptionController,
              maxLines: 3,
            ),
          ),
          if (context.read<AgentProvider?>() != null)
            RepositoriesField(
              key: _repositoriesKey,
              focusNode: _repositoriesFocus,
              controller: _repositoriesController,
              error: _repositoriesError,
              onChanged: () => setState(() => _repositoriesError = null),
            ),
          AppField(
            label: 'projectColor'.tr(),
            child: ProjectColorPicker(
              selected: _color,
              onSelected: (color) => setState(() => _color = color),
            ),
          ),
          AppField(
            label: 'coverImage'.tr(),
            child: AppSegmented<String>(
              groupValue: _coverType,
              children: {
                Project.coverImage: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Text('coverImage'.tr()),
                ),
                Project.coverIcon: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Text('coverIcon'.tr()),
                ),
              },
              onValueChanged: (value) => setState(() => _coverType = value),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_coverType == Project.coverImage)
            _ImagePickerBox(
              imagePath: _imagePath,
              onPick: () async {
                final picker = ImagePicker();
                final pickedFile = await picker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 1600,
                  maxHeight: 1600,
                  imageQuality: 85,
                );
                if (pickedFile != null) {
                  setState(() => _imagePath = pickedFile.path);
                }
              },
            )
          else
            _IconPicker(
              selectedIcon: _icon,
              color: _color,
              onSelected: (code) => setState(() => _icon = code),
            ),
        ],
      ),
    );
  }
}

/// The colours a project can have. Each has a spoken name, and the chosen one
/// a mark, so that they can be told apart without seeing colour.
class ProjectColorPicker extends StatelessWidget {
  const ProjectColorPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  /// Index in [ProjectColors.hues].
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (i, name) in ProjectColors.names.indexed)
        Tooltip(
          message: name.tr(),
          excludeFromSemantics: true,
          child: Semantics(
            label: name.tr(),
            inMutuallyExclusiveGroup: true,
            checked: i == selected,
            enabled: true,
            child: CupertinoButton(
              key: ValueKey('project-color-$i'),
              padding: EdgeInsets.zero,
              minimumSize: const Size(46, 46),
              onPressed: () => onSelected(i),
              child: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == selected
                      ? AppColors.selected(context)
                      : AppColors.cardBackground(context),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    width: 2,
                    color: i == selected
                        ? AppColors.primary(context)
                        : AppColors.cardBackground(context),
                  ),
                ),
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: ProjectColors.hue(context, i),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: i == selected
                      ? Icon(
                          CupertinoIcons.checkmark,
                          size: 14,
                          color: AppColors.backgroundColor(context),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _ImagePickerBox extends StatelessWidget {
  final String? imagePath;
  final VoidCallback onPick;

  const _ImagePickerBox({required this.imagePath, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'tapToAddImage'.tr(),
      child: AppClickable(
        onTap: onPick,
        child: Container(
          key: const ValueKey('project-image'),
          height: 160,
          width: double.infinity,
          decoration: AppCard.container(context, radius: AppRadius.md),
          child: imagePath != null
              ? LayoutBuilder(
                  builder: (context, constraints) {
                    final dpr = MediaQuery.devicePixelRatioOf(context);
                    final cacheWidth = constraints.maxWidth.isFinite
                        ? (constraints.maxWidth * dpr).round()
                        : null;
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: Image.file(
                        File(imagePath!),
                        fit: BoxFit.cover,
                        cacheWidth: cacheWidth,
                      ),
                    );
                  },
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FaIcon(
                      FontAwesomeIcons.image,
                      size: 50,
                      color: AppColors.secondaryLabel(context),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'tapToAddImage'.tr(),
                      style: AppText.bodySecondary(context),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _IconPicker extends StatelessWidget {
  final int selectedIcon;
  final int color;
  final ValueChanged<int> onSelected;

  const _IconPicker({
    required this.selectedIcon,
    required this.color,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // As it will look on the project's card.
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: IconBanner(color: color, icon: selectedIcon, height: 104),
        ),
        const SizedBox(height: AppSpacing.md),
        AppIconPicker(
          icons: _projectIcons,
          selected: selectedIcon,
          onSelected: onSelected,
          iconBuilder: (code, selected) => Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary(context)
                  : AppColors.elevatedBackground(context),
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? AppColors.label.resolveFrom(context)
                    : AppColors.separator(context),
              ),
            ),
            child: Center(
              child: FaIcon(
                IconUtils.getIconData(code),
                color: selected
                    ? AppColors.onPrimary(context)
                    : AppColors.secondaryLabel(context),
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
