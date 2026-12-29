import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../providers/account_provider.dart';
import '../../core/utils/app_layout.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_navigation_bar.dart';
import '../account/account_screen.dart';
import '../assistant/assistant_screen.dart';
import '../settings/archive_screen.dart';
import '../settings/payment_methods_screen.dart';
import '../settings/settings_screen.dart';

/// Everything that is not part of the daily pages.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
    navigationBar: AppNavigationBar(
      middle: Text('more'.tr()),
      trailing: const AppPrivacyButton(),
    ),
    child: SafeArea(
      child: AppLayout.constrain(
        ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          children: [
            for (final (name, icon, title, subtitle, page) in [
              (
                'assistant',
                CupertinoIcons.sparkles,
                'assistant',
                'assistantSubtitle',
                const AssistantScreen() as Widget,
              ),
              (
                'wallets',
                CupertinoIcons.creditcard,
                'paymentMethods',
                'paymentMethodsSubtitle',
                const PaymentMethodsScreen(),
              ),
              (
                'archive',
                CupertinoIcons.archivebox,
                'taskArchive',
                'taskArchiveSubtitle',
                const TaskArchiveScreen(),
              ),
              (
                'account',
                CupertinoIcons.person_crop_circle,
                'accountSync',
                'moreAccountSubtitle',
                const AccountScreen(),
              ),
              (
                'settings',
                CupertinoIcons.gear,
                'settings',
                'moreSettingsSubtitle',
                const SettingsScreen(),
              ),
            ])
              CupertinoButton(
                key: ValueKey('more-$name'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                onPressed: () => Navigator.of(
                  context,
                ).push(NoAnimationPageRoute(builder: (_) => page)),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 24,
                      color: AppColors.secondaryLabel(context),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title.tr(), style: AppText.cardTitle(context)),
                          const SizedBox(height: 2),
                          if (name == 'account')
                            _AccountMoreSubtitle(fallback: subtitle)
                          else
                            Text(
                              subtitle.tr(),
                              style: AppText.caption(context),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const CupertinoListTileChevron(),
                  ],
                ),
              ),
          ],
        ),
        maxWidth: 760,
      ),
    ),
  );
}

class _AccountMoreSubtitle extends StatelessWidget {
  const _AccountMoreSubtitle({required this.fallback});

  final String fallback;

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider?>();
    if (account == null) {
      return Text(fallback.tr(), style: AppText.caption(context));
    }
    final email = account.user?.email;
    final line = email ??
        (account.workingLocally
            ? 'accountWorkingLocally'.tr()
            : 'accountGuestInfo'.tr());
    return Text(line, style: AppText.caption(context));
  }
}
