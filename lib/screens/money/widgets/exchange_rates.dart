import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../providers/settings_provider.dart';

/// The dollar rates, with a refresh button and their source.
class ExchangeRates extends StatelessWidget {
  const ExchangeRates({super.key});

  /// The saved value carries microseconds nobody needs to read.
  static String _shortTime(BuildContext context, String saved) {
    final time = DateTime.tryParse(saved);
    if (time == null) return saved;
    final day = DateFormat.MMMd(context.locale.toString()).format(time);
    return '$day \u2066${DateFormat('HH:mm', 'en').format(time)}\u2069';
  }

  static Future<void> _openSource() async {
    try {
      await launchUrl(Uri.parse('https://www.exchangerate-api.com'));
    } catch (_) {
      // Opening attribution is optional; rate data stays available.
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => Selector<SettingsProvider, (double, double, bool, String, bool)>(
    selector: (_, s) => (
      s.usdToEgp,
      s.usdToSar,
      s.isFetchingRates,
      s.lastRatesUpdate,
      s.ratesRefreshFailed,
    ),
    builder: (context, value, _) {
      final (egp, sar, fetching, updated, failed) = value;
      final small = AppText.bodySecondary(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            title: 'exchangeRates'.tr(),
            trailing: CupertinoButton(
              key: const ValueKey('refresh-rates'),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: fetching
                  ? null
                  : context.read<SettingsProvider>().fetchAndSaveRates,
              child: fetching
                  ? const CupertinoActivityIndicator(radius: 8)
                  : Icon(
                      CupertinoIcons.arrow_2_circlepath,
                      size: 18,
                      color: AppColors.primaryText(context),
                      semanticLabel: 'dashboardRefreshRates'.tr(),
                    ),
            ),
          ),
          for (final (rate, currency) in [(egp, 'EGP'), (sar, 'SAR')])
            Text(
              '1 USD = ${rate.toStringAsFixed(2)} $currency',
              textDirection: TextDirection.ltr,
              style: AppText.body(context).copyWith(
                height: 1.6,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          const SizedBox(height: 4),
          if (failed || (!fetching && updated.isEmpty))
            Text(
              (updated.isEmpty ? 'ratesDefaultFallback' : 'ratesSavedFallback')
                  .tr(),
              key: const ValueKey('rates-fallback-message'),
              style: small,
            ),
          Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('ratesDailyReference'.tr(), style: small),
              if (updated.isNotEmpty)
                Text(
                  '${'lastUpdated'.tr()}: ${_shortTime(context, updated)}',
                  style: small,
                ),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 32),
                onPressed: _openSource,
                child: Text(
                  'ExchangeRate-API',
                  style: small.copyWith(decoration: TextDecoration.underline),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}
