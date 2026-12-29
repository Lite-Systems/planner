import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../more/more_page.dart';
import 'category_section.dart';

/// Income and expense categories together, with their totals.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final expenses = context.select<SettingsProvider, bool>(
      (s) => s.isExpensesEnabled,
    );
    return MorePage(
      title: 'categories'.tr(),
      showsAmounts: true,
      children: [
        IncomeCategorySection(title: 'income'.tr()),
        if (expenses) ExpenseCategorySection(title: 'expenses'.tr()),
      ],
    );
  }
}
