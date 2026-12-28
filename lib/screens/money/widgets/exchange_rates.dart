import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../providers/settings_provider.dart';

/// The dollar rates on one line, with a refresh button and their source.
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
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      '1 USD = ${egp.toStringAsFixed(2)} EGP = '
                      '${sar.toStringAsFixed(2)} SAR',
                      textDirection: TextDirection.ltr,
                      style: AppText.body(context).copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                CupertinoButton(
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
              ],
            ),
            if (failed || (!fetching && updated.isEmpty))
              Text(
                (updated.isEmpty
                        ? 'ratesDefaultFallback'
                        : 'ratesSavedFallback')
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
        ),
      );
    },
  );
}
