import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_layout.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_navigation_bar.dart';
import '../../core/widgets/app_ui.dart';
import '../../providers/account_provider.dart';
import '../account/account_screen.dart';
import '../assistant/assistant_screen.dart';
import '../categories/categories_screen.dart';
import '../settings/archive_screen.dart';
import '../settings/payment_methods_screen.dart';
import '../settings/settings_screen.dart';
import '../shell/app_search.dart';
import 'more_page.dart';

typedef _Entry = ({
  String name,
  IconData icon,
  String title,
  String subtitle,
  Widget page,
});

/// Everything that is not part of the daily pages: a menu that opens its
/// pages, or shows them beside it where there is room.
class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  static const List<_Entry> _entries = [
    (
      name: 'wallets',
      icon: CupertinoIcons.creditcard,
      title: 'wallets',
      subtitle: 'moreWalletsSubtitle',
      page: PaymentMethodsScreen(),
    ),
    (
      name: 'categories',
      icon: CupertinoIcons.tag,
      title: 'categories',
      subtitle: 'moreCategoriesSubtitle',
      page: CategoriesScreen(),
    ),
    (
      name: 'archive',
      icon: CupertinoIcons.archivebox,
      title: 'taskArchive',
      subtitle: 'taskArchiveSubtitle',
      page: TaskArchiveScreen(),
    ),
    (
      name: 'assistant',
      icon: CupertinoIcons.sparkles,
      title: 'assistant',
      subtitle: 'assistantSubtitle',
      page: AssistantScreen(),
    ),
    (
      name: 'account',
      icon: CupertinoIcons.person_crop_circle,
      title: 'accountSync',
      subtitle: 'moreAccountSubtitle',
      page: AccountScreen(),
    ),
    (
      name: 'settings',
      icon: CupertinoIcons.gear,
      title: 'settings',
      subtitle: 'moreSettingsSubtitle',
      page: SettingsScreen(),
    ),
  ];

  /// What stands beside the menu.
  _Entry _shown = _entries.first;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = AppColumns(constraints.maxWidth);
      final gutter = columns.gutter;
      final split = columns.split;
      return CupertinoPageScaffold(
        navigationBar: AppNavigationBar(
          large: true,
          inset: gutter,
          middle: Text('more'.tr()),
          trailing: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [AppSearchButton(), AppPrivacyButton()],
          ),
        ),
        child: SafeArea(
          child: split
              ? Padding(
                  padding: EdgeInsetsDirectional.only(
                    // The chosen row's tint reaches past its text.
                    start: gutter - AppSpacing.md,
                    end: gutter,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: columns.width >= 960 ? 300 : 260,
                        child: _menu(context, split: true),
                      ),
                      SizedBox(width: columns.width >= 960 ? 48 : 32),
                      Expanded(child: _pane()),
                    ],
                  ),
                )
              : _menu(context, split: false, gutter: gutter),
        ),
      );
    },
  );

  Widget _pane() => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth.clamp(0.0, MorePage.maxWidth);
      return Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(
          width: width,
          child: MorePane(
            child: AppLayoutScope(
              layout: AppLayout(width),
              // Each page starts at its top.
              child: KeyedSubtree(
                key: ValueKey(_shown.name),
                child: _shown.page,
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _menu(BuildContext context, {required bool split, double? gutter}) =>
      ListView(
        padding: EdgeInsets.symmetric(
          horizontal: gutter ?? 0,
          vertical: AppSpacing.sm,
        ),
        children: [
          for (final entry in _entries)
            _MenuRow(
              key: ValueKey('more-${entry.name}'),
              entry: entry,
              selected: split ? entry.name == _shown.name : null,
              onTap: () => split
                  ? setState(() => _shown = entry)
                  : Navigator.of(
                      context,
                    ).push(NoAnimationPageRoute(builder: (_) => entry.page)),
            ),
        ],
      );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    super.key,
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final _Entry entry;

  /// Whether its page is shown, or null where rows open a page.
  final bool? selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final beside = selected != null;
    return Semantics(
      button: true,
      selected: selected,
      child: CupertinoButton(
        padding: EdgeInsets.symmetric(
          horizontal: beside ? AppSpacing.md : 0,
          vertical: AppSpacing.sm,
        ),
        minimumSize: const Size(44, 66),
        borderRadius: BorderRadius.circular(AppRadius.md),
        color: selected == true ? AppColors.selected(context) : null,
        onPressed: onTap,
        child: Row(
          children: [
            AppRowIcon(entry.icon),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title.tr(),
                    style: AppText.body(
                      context,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (entry.name == 'account')
                    _AccountSubtitle(fallback: entry.subtitle)
                  else
                    Text(
                      entry.subtitle.tr(),
                      style: AppText.bodySecondary(context),
                    ),
                ],
              ),
            ),
            if (!beside) const CupertinoListTileChevron(),
          ],
        ),
      ),
    );
  }
}

class _AccountSubtitle extends StatelessWidget {
  const _AccountSubtitle({required this.fallback});

  final String fallback;

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider?>();
    return Text(
      account?.user?.email ??
          (account?.workingLocally ?? false
                  ? 'accountWorkingLocally'
                  : fallback)
              .tr(),
      style: AppText.bodySecondary(context),
    );
  }
}
