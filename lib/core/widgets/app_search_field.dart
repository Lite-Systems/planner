import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_tokens.dart';
import 'app_form.dart';

/// The search box above lists of tasks, projects and records.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.placeholder,
    required this.onChanged,
    this.onTap,
    this.onSubmitted,
    this.focusNode,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String placeholder;
  final ValueChanged<String> onChanged;
  final VoidCallback? onTap;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => AppFocusRing(
    child: CupertinoSearchTextField(
      controller: controller,
      placeholder: placeholder,
      style: AppText.body(context),
      placeholderStyle: AppText.placeholder(context),
      itemColor: AppColors.secondaryLabel(context),
      backgroundColor: AppColors.cardBackground(context),
      borderRadius: BorderRadius.circular(AppRadius.md),
      padding: const EdgeInsetsDirectional.fromSTEB(6, 11, 6, 11),
      onChanged: onChanged,
      onTap: onTap,
      onSubmitted: onSubmitted,
      focusNode: focusNode,
      autofocus: autofocus,
    ),
  );
}
