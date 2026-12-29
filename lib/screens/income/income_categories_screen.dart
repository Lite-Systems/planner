import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../categories/category_section.dart';
import '../more/more_page.dart';

/// The income categories alone, for the income form.
class IncomeCategoriesScreen extends StatelessWidget {
  const IncomeCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => MorePage(
    title: 'incomeCategories'.tr(),
    showsAmounts: true,
    actions: [
      CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => IncomeCategorySection.add(context),
        child: Icon(
          CupertinoIcons.add,
          size: 22,
          semanticLabel: 'addCategory'.tr(),
        ),
      ),
    ],
    children: const [IncomeCategorySection()],
  );
}
