import 'package:flutter/cupertino.dart';

import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_form.dart';

/// A setting with a few choices, all in view. They go under the text where
/// both do not fit on one line.
class SettingChoice extends StatelessWidget {
  const SettingChoice({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final String value;

  /// Labels by value.
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppText.body(context)),
            if (subtitle != null)
              Text(subtitle!, style: AppText.bodySecondary(context)),
          ],
        ),
        AppSegmented<String>(
          groupValue: value,
          children: {
            for (final MapEntry(:key, value: label) in options.entries)
              key: AppSegmentLabel(label, selected: key == value),
          },
          onValueChanged: onChanged,
        ),
      ],
    ),
  );
}
