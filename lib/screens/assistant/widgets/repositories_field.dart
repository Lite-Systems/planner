import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/services/agent_service.dart';
import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/repositories.dart';
import '../../../core/widgets/app_form.dart';
import '../../../providers/agent_provider.dart';

/// The GitHub repositories of a project, for the assistant's status summary.
class RepositoriesField extends StatefulWidget {
  const RepositoriesField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.error,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final FocusNode? focusNode;
  final String? error;

  @override
  State<RepositoriesField> createState() => _RepositoriesFieldState();
}

class _RepositoriesFieldState extends State<RepositoriesField> {
  bool _busy = false;
  String? _result;
  String? _error;

  Future<void> _check() async {
    final names = parseRepositories(widget.controller.text);
    if (names == null || names.isEmpty) {
      setState(() => _error = 'repositoriesInvalid'.tr());
      return;
    }
    setState(() {
      _busy = true;
      _error = _result = null;
    });
    final checked = widget.controller.text;
    final service = context.read<AgentProvider>().service;
    final problems = <String>[];
    try {
      for (final name in names) {
        final result = await service.checkRepository(name);
        if (result == 'found') continue;
        problems.add(
          switch (result) {
            'notFound' => 'repositoryNotFound',
            'signedOut' => 'repositorySignedOut',
            _ => 'repositoryUnavailable',
          }.tr(namedArgs: {'name': name}),
        );
      }
    } on HelperOffline {
      problems.add('assistantErrorOffline'.tr());
    } on HelperRefused {
      problems.add('assistantErrorOffline'.tr());
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      // The text changed meanwhile, so the answer is about something else.
      if (checked != widget.controller.text) return;
      problems.isEmpty
          ? _result = 'repositoriesFound'.tr()
          : _error = problems.toSet().join('\n');
    });
  }

  @override
  Widget build(BuildContext context) {
    final ready = context.select<AgentProvider, bool>((p) => p.isReady);
    final error = widget.error ?? _error;
    return AppField(
      label: 'repositories'.tr(),
      error: error,
      hint: _result ?? 'repositoriesHint'.tr(),
      child: AppTextField(
        key: const ValueKey('project-repositories'),
        controller: widget.controller,
        focusNode: widget.focusNode,
        maxLines: 2,
        placeholder: 'owner/name',
        keyboardType: TextInputType.multiline,
        error: error != null,
        onChanged: (_) {
          setState(() => _error = _result = null);
          widget.onChanged();
        },
        suffix: ready
            ? CupertinoButton(
                key: const ValueKey('project-repositories-check'),
                padding: EdgeInsets.zero,
                minimumSize: const Size(56, 48),
                onPressed: _busy ? null : _check,
                child: _busy
                    ? const CupertinoActivityIndicator()
                    : Text(
                        'repositoriesCheck'.tr(),
                        style: AppText.body(context).copyWith(
                          color: AppColors.primaryText(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              )
            : null,
      ),
    );
  }
}
