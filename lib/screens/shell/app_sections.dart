import 'package:flutter/cupertino.dart';

/// The main pages, in navigation order.
enum AppSection { home, projects, money, more }

enum MoneyTab { income, expenses }

typedef AppLocation = ({AppSection section, MoneyTab moneyTab});

/// Reads a saved section name. Names written by earlier versions, which had
/// one page per module, open the page that now holds that module.
AppLocation locationFromSaved(String saved, {required bool expensesEnabled}) =>
    switch (saved) {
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
    required this.registerForm,
    required this.unregisterForm,
    required super.child,
  });

  final AppLocation location;
  final Future<void> Function(AppSection section, {MoneyTab? moneyTab}) goTo;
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
