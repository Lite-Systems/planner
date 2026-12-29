import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_layout.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/kept_pages.dart';
import '../../models/project.dart';
import '../../providers/settings_provider.dart';
import '../home/home_screen.dart';
import '../home/widgets/task_details.dart';
import '../money/money_screen.dart';
import '../more/more_screen.dart';
import '../projects/screens/project_detail_screen.dart';
import '../projects/screens/projects_screen.dart';
import '../todos/todos_screen.dart';
import 'add_sheet.dart';
import 'app_navigation.dart';
import 'app_search.dart';
import 'app_sections.dart';

export 'app_sections.dart';

/// Hosts the main pages with a bottom bar on phones, a rail from 600px and a
/// labelled sidebar from 1024px. Navigation stays visible above every detail page and editor.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final List<AppFormDirty> _forms = [];

  /// Keeps the pages and their back handling when resizing swaps one kind of
  /// navigation for another.
  final _pagesKey = GlobalKey();
  AppLocation _location = (section: AppSection.home, moneyTab: MoneyTab.income);
  bool _didRestoreSection = false;

  /// Whether the add sheet or the search is open, so that neither opens twice.
  bool _asking = false;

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
        showsTasks: settings.isTodosEnabled && AppLayout.of(context).isDesktop,
      );
    }
  }

  /// Changing page closes every open form, so one question covers them all.
  Future<bool> _requestLeave() async {
    final navigator = _navigatorKey.currentState;
    if (navigator == null || !_forms.any((isDirty) => isDirty())) return true;
    return showDiscardChangesDialog(navigator.context);
  }

  /// Returns false when the user stays to keep editing.
  Future<bool> _goTo(AppSection section, {MoneyTab? moneyTab}) async {
    if (!await _requestLeave()) return false;
    if (!mounted) return false;
    // Changing page closes details and editors, not the shell itself.
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    final next = (section: section, moneyTab: moneyTab ?? _location.moneyTab);
    if (_location == next) return true;
    setState(() => _location = next);
    context.read<SettingsProvider>().setLastSection(savedNameOf(next));
    return true;
  }

  Future<void> _openProject(Project project) async {
    if (!await _goTo(AppSection.projects)) return;
    _navigatorKey.currentState?.push(
      NoAnimationPageRoute<void>(
        builder: (_) => ProjectDetailScreen(project: project),
      ),
    );
  }

  Future<void> _add() async {
    final pageContext = _navigatorKey.currentState?.overlay?.context;
    if (pageContext == null || _asking) return;
    _asking = true;
    try {
      await showAddSheet(pageContext);
    } finally {
      _asking = false;
    }
  }

  /// Does nothing over a form, where leaving would lose what is typed, or over
  /// another sheet or question.
  Future<void> _search() async {
    final navigator = _navigatorKey.currentState;
    final pageContext = navigator?.overlay?.context;
    if (navigator == null || pageContext == null || _asking) return;
    if (_forms.isNotEmpty) return;
    var covered = false;
    navigator.popUntil((route) {
      covered = route is PopupRoute;
      return true;
    });
    if (covered) return;
    _asking = true;
    final SearchResult? found;
    try {
      found = await showAppSearch(pageContext);
    } finally {
      _asking = false;
    }
    if (found == null || !mounted || !pageContext.mounted) return;
    if (found.project case final project?) {
      await _openProject(project);
    } else if (found.task case final task?) {
      await showTaskDetails(pageContext, task);
    }
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts(List<AppSection> sections) {
    const digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
    ];
    return {
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          _navigatorKey.currentState?.maybePop(),
      SingleActivator(
        LogicalKeyboardKey.keyK,
        meta: searchUsesMeta,
        control: !searchUsesMeta,
      ): _search,
      for (final (meta, control) in const [(true, false), (false, true)]) ...{
        SingleActivator(LogicalKeyboardKey.keyN, meta: meta, control: control):
            _add,
        for (final (index, section) in sections.indexed)
          SingleActivator(digits[index], meta: meta, control: control): () =>
              _goTo(section),
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final shortcuts = context.select<SettingsProvider, bool>(
      (s) => s.keyboardShortcuts,
    );
    final showsTasks = context.select<SettingsProvider, bool>(
      (s) => s.isTodosEnabled,
    );
    final compact = context.select<SettingsProvider, bool>(
      (s) => s.compactDensity,
    );
    final sections = [
      for (final section in AppSection.values)
        if (section != AppSection.tasks || showsTasks) section,
    ];
    final layout = AppLayout.of(context);
    final side = layout.isDesktop;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final pages = MediaQuery.removePadding(
      key: _pagesKey,
      context: context,
      removeBottom: !side,
      removeLeft: side && !rtl,
      removeRight: side && rtl,
      // Pages lay out for the space beside the navigation, not the whole window.
      child: Semantics(
        // Without its own container the navigator hides the side navigation,
        // which is painted first, from screen readers.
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
      listsTasks: side && showsTasks,
      openSearch: _search,
      registerForm: _forms.add,
      unregisterForm: _forms.remove,
      child: side
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (layout.isExpanded)
                  AppSidebar(
                    sections: sections,
                    section: _location.section,
                    onSelect: _goTo,
                    onAdd: _add,
                    onOpenProject: _openProject,
                  )
                else
                  AppNavigationRail(
                    sections: sections,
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
        bindings: _shortcuts(sections),
        child: Focus(autofocus: true, child: shell),
      );
    }
    return AppDensity(compact: compact, child: shell);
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
        (_) => const TodosScreen(key: ValueKey(AppSection.tasks)),
        (_) => const ProjectsScreen(key: ValueKey(AppSection.projects)),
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
