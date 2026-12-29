import 'package:flutter/cupertino.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:planner/core/utils/no_animation_route.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/screens/settings/auth_screen.dart';
import 'package:provider/provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _navigateToNext());
  }

  Future<void> _navigateToNext() async {
    if (!mounted) return;
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final localeProvider = Provider.of<LocaleProvider>(context, listen: false);
    final currentLocale = context.locale;
    final navigator = Navigator.of(context);
    final started = DateTime.now();
    while (!settings.areSettingsLoaded &&
        DateTime.now().difference(started) < const Duration(seconds: 3)) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    final nextLocale = localeProvider.locale;
    if (mounted && nextLocale != null && nextLocale != currentLocale) {
      await context.setLocale(nextLocale);
    }
    if (!mounted) return;
    navigator.pushReplacement(
      NoAnimationPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) =>
      AppOpeningPage(title: 'appName'.tr(), message: 'trackYourWealth'.tr());
}
