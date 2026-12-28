import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../core/utils/app_layout.dart';
import '../../core/widgets/app_navigation_bar.dart';
import 'widgets/settings_list.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(middle: Text('settings'.tr())),
      child: SafeArea(
        child: AppLayout.constrain(
          const RepaintBoundary(child: SettingsList()),
          maxWidth: 760,
        ),
      ),
    );
  }
}