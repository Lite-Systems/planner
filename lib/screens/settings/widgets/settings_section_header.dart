import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../../core/utils/app_tokens.dart';

Widget settingsSectionHeader(BuildContext context, String titleKey) =>
    Text(titleKey.tr(), style: AppText.sectionTitle(context));