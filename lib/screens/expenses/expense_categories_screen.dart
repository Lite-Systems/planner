import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../categories/category_section.dart';
import '../more/more_page.dart';

/// The expense categories alone, for the expense form.
class ExpenseCategoriesScreen extends StatelessWidget {
  const ExpenseCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => MorePage(
    title: 'expenseCategories'.tr(),
    showsAmounts: true,
    actions: [
      CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => ExpenseCategorySection.add(context),
        child: Icon(
          CupertinoIcons.add,
          size: 22,
          semanticLabel: 'addCategory'.tr(),
        ),
      ),
    ],
    children: const [ExpenseCategorySection()],
  );
}
