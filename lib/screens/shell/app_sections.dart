import 'package:flutter/cupertino.dart';

/// The main pages, in navigation order. Phones have no room for [tasks] in
/// their bar and open it from [home].
enum AppSection { home, tasks, projects, money, more }

enum MoneyTab { income, expenses }

typedef AppLocation = ({AppSection section, MoneyTab moneyTab});

/// Reads a saved section name. Names written by earlier versions, which had
/// one page per module, open the page that now holds that module. Without
/// [showsTasks], for its module or on phones, the tasks page opens Today.
AppLocation locationFromSaved(
  String saved, {
  required bool expensesEnabled,
  required bool showsTasks,
}) => switch (saved) {
  'todos' when showsTasks => (
    section: AppSection.tasks,
    moneyTab: MoneyTab.income,
  ),
  'projects' => (section: AppSection.projects, moneyTab: MoneyTab.income),
  'income' => (section: AppSection.money, moneyTab: MoneyTab.income),
  'expenses' => (
    section: AppSection.money,
    moneyTab: expensesEnabled ? MoneyTab.expenses : MoneyTab.income,
  ),
  'settings' => (section: AppSection.more, moneyTab: MoneyTab.income),
  _ => (section: AppSection.home, moneyTab: MoneyTab.income),
};

/// The name to save. It reuses the earlier names, so nothing has to migrate.
String savedNameOf(AppLocation location) => switch (location.section) {
  AppSection.home => 'home',
  AppSection.tasks => 'todos',
  AppSection.projects => 'projects',
  AppSection.money => location.moneyTab.name,
  AppSection.more => 'settings',
};

/// Whether an open form has unsaved edits.
typedef AppFormDirty = bool Function();

class AppShellScope extends InheritedWidget {
  const AppShellScope({
    super.key,
    required this.location,
    required this.goTo,
    required this.listsTasks,
    required this.openSearch,
    required this.registerForm,
    required this.unregisterForm,
    required super.child,
  });

  final AppLocation location;
  final Future<void> Function(AppSection section, {MoneyTab? moneyTab}) goTo;

  /// Whether the navigation beside the page has its own item for tasks.
  final bool listsTasks;

  /// Finds projects and tasks from any page.
  final VoidCallback openSearch;
  final void Function(AppFormDirty isDirty) registerForm;
  final void Function(AppFormDirty isDirty) unregisterForm;

  static AppShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppShellScope>();

  /// For callbacks: finds the shell without rebuilding when the page changes.
  static AppShellScope? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppShellScope>();

  @override
  bool updateShouldNotify(AppShellScope oldWidget) =>
      location != oldWidget.location;
}
