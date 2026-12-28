import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';

extension MoneyContext on BuildContext {
  /// The settings, rebuilding only when shown amounts would change: another
  /// currency, new rates, or amounts being hidden. Call it while building.
  SettingsProvider watchMoney() {
    select<SettingsProvider, (String, bool, double, double)>(
      (s) => (s.currency, s.hideAmounts, s.usdToEgp, s.usdToSar),
    );
    return read<SettingsProvider>();
  }
}
