import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_layout.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/kept_pages.dart';
import '../../providers/settings_provider.dart';
import '../home/home_screen.dart';
import '../money/money_screen.dart';
import '../more/more_screen.dart';
import '../projects/screens/projects_screen.dart';
import 'add_sheet.dart';
import 'app_navigation.dart';
import 'app_sections.dart';

export 'app_sections.dart';

/// Hosts the main pages with a bottom bar on phones and a side rail from
/// 600px. Navigation stays visible above every detail page and editor.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final List<AppFormDirty> _forms = [];

  /// Keeps the pages and their back handling when resizing swaps the rail
  /// for the bottom bar.
  final _pagesKey = GlobalKey();
  AppLocation _location = (section: AppSection.home, moneyTab: MoneyTab.income);
  bool _didRestoreSection = false;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    // Amounts are converted on several pages, so rates refresh at start.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SettingsProvider>().refreshRatesIfNeeded();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = context.watch<SettingsProvider>();
    if (_didRestoreSection || !settings.areSettingsLoaded) return;
    _didRestoreSection = true;
    if (settings.rememberLastSection) {
      _location = locationFromSaved(
        settings.lastSection,
        expensesEnabled: settings.isExpensesEnabled,
      );
    }
  }

  /// Changing page closes every open form, so one question covers them all.
  Future<bool> _requestLeave() async {
    final navigator = _navigatorKey.currentState;
    if (navigator == null || !_forms.any((isDirty) => isDirty())) return true;
    return showDiscardChangesDialog(navigator.context);
  }

  Future<void> _goTo(AppSection section, {MoneyTab? moneyTab}) async {
    if (!await _requestLeave()) return;
    if (!mounted) return;
    // Changing page closes details and editors, not the shell itself.
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    final next = (section: section, moneyTab: moneyTab ?? _location.moneyTab);
    if (_location == next) return;
    setState(() => _location = next);
    context.read<SettingsProvider>().setLastSection(savedNameOf(next));
  }

  Future<void> _add() async {
    final pageContext = _navigatorKey.currentState?.overlay?.context;
    if (pageContext == null || _adding) return;
    _adding = true;
    try {
      await showAddSheet(pageContext);
    } finally {
      _adding = false;
    }
  }

  Map<ShortcutActivator, VoidCallback> get _shortcuts {
    const digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ];
    return {
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          _navigatorKey.currentState?.maybePop(),
      for (final (meta, control) in const [(true, false), (false, true)]) ...{
        SingleActivator(LogicalKeyboardKey.keyN, meta: meta, control: control):
            _add,
        for (final section in AppSection.values)
          SingleActivator(
            digits[section.index],
            meta: meta,
            control: control,
          ): () =>
              _goTo(section),
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final shortcuts = context.select<SettingsProvider, bool>(
      (s) => s.keyboardShortcuts,
    );
    final rail = AppLayout.of(context).isDesktop;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final pages = MediaQuery.removePadding(
      key: _pagesKey,
      context: context,
      removeBottom: !rail,
      removeLeft: rail && !rtl,
      removeRight: rail && rtl,
      // Pages lay out for the space beside the rail, not the whole window.
      child: Semantics(
        // Without its own container the navigator hides the rail, which is
        // painted first, from screen readers.
        container: true,
        child: LayoutBuilder(
          builder: (context, constraints) => AppLayoutScope(
            layout: AppLayout(constraints.maxWidth),
            child: NavigatorPopHandler(
              // Not pop(), which would skip a form's unsaved-changes question.
              onPopWithResult: (_) => _navigatorKey.currentState!.maybePop(),
              child: Navigator(
                key: _navigatorKey,
                onGenerateRoute: (_) =>
                    NoAnimationPageRoute(builder: (_) => const _MainPages()),
              ),
            ),
          ),
        ),
      ),
    );

    Widget shell = AppShellScope(
      location: _location,
      goTo: _goTo,
      registerForm: _forms.add,
      unregisterForm: _forms.remove,
      child: rail
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppNavigationRail(
                  section: _location.section,
                  onSelect: _goTo,
                  onAdd: _add,
                ),
                Expanded(child: pages),
              ],
            )
          : Column(
              children: [
                Expanded(child: pages),
                AppBottomBar(
                  section: _location.section,
                  onSelect: _goTo,
                  onAdd: _add,
                ),
              ],
            ),
    );
    if (shortcuts) {
      shell = CallbackShortcuts(
        bindings: _shortcuts,
        child: Focus(autofocus: true, child: shell),
      );
    }
    return shell;
  }
}

class _MainPages extends StatelessWidget {
  const _MainPages();

  @override
  Widget build(BuildContext context) {
    final shell = AppShellScope.maybeOf(context)!;
    return KeptPages(
      index: shell.location.section.index,
      builders: [
        (_) => const HomeScreen(key: ValueKey(AppSection.home)),
        (context) => ProjectsScreen(
          key: const ValueKey(AppSection.projects),
          embedded: AppLayout.of(context).isExpanded,
        ),
        (_) => MoneyScreen(
          key: const ValueKey(AppSection.money),
          tab: shell.location.moneyTab,
          onTab: (tab) => shell.goTo(AppSection.money, moneyTab: tab),
        ),
        (_) => const MoreScreen(key: ValueKey(AppSection.more)),
      ],
    );
  }
}
