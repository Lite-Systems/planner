import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_layout.dart';
import '../utils/app_tokens.dart';

/// Shows [child] as a bottom sheet on phones and as a centred panel on wider
/// screens. The child scrolls itself when it can outgrow the sheet.
Future<T?> showAppSheet<T>(BuildContext context, Widget child) =>
    showCupertinoModalPopup<T>(
      useRootNavigator: false,
      context: context,
      builder: (context) => AppLayout.sheet(
        context,
        Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          decoration: BoxDecoration(
            color: AppColors.backgroundColor(context),
            borderRadius: AppLayout.of(context).isCompact
                ? const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.xxl),
                  )
                : BorderRadius.circular(AppRadius.xxl),
          ),
          child: SafeArea(top: false, child: child),
        ),
      ),
    );
