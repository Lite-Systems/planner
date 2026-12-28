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
      builder: (context) {
        final keyboard = MediaQuery.viewInsetsOf(context).bottom;
        final limit = MediaQuery.sizeOf(context).height * 0.7 - keyboard;
        return Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: AppLayout.sheet(
            context,
            Container(
              width: double.infinity,
              constraints: BoxConstraints(
                maxHeight: limit.clamp(120.0, double.infinity),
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
      },
    );
