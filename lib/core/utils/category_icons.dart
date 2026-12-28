import 'package:flutter/cupertino.dart';

/// Shared category icon lookup for income and expense editors.
abstract final class CategoryIcons {
  static const incomePickerIcons = [
    CupertinoIcons.tag,
    CupertinoIcons.briefcase,
    CupertinoIcons.chart_bar,
    CupertinoIcons.gift,
    CupertinoIcons.house,
    CupertinoIcons.car,
  ];

  static const expensePickerIcons = [
    CupertinoIcons.tag,
    CupertinoIcons.wrench,
    CupertinoIcons.briefcase,
    CupertinoIcons.airplane,
    CupertinoIcons.repeat,
    CupertinoIcons.cart,
    CupertinoIcons.flame,
    CupertinoIcons.heart_circle,
    CupertinoIcons.heart,
    CupertinoIcons.house,
    CupertinoIcons.car,
    CupertinoIcons.creditcard,
  ];

  static IconData iconForCode(int code) {
    const iconMap = {
      0xe8b8: CupertinoIcons.tag,
      0xe3b7: CupertinoIcons.wrench,
      0xe0af: CupertinoIcons.briefcase,
      0xe1d5: CupertinoIcons.airplane,
      0xe8f0: CupertinoIcons.repeat,
      0xe862: CupertinoIcons.cart,
      0xe226: CupertinoIcons.flame,
      0xe531: CupertinoIcons.heart_circle,
      0xe80b: CupertinoIcons.heart,
      0xe87f: CupertinoIcons.house,
      0xe559: CupertinoIcons.car,
      0xe8cc: CupertinoIcons.creditcard,
    };
    return iconMap[code] ?? CupertinoIcons.tag;
  }
}