---
name: Day line for forms, Settings and Tasks
overview: Today, Projects and Money already use the Day line design. This plan brings the editors, Settings, wallets, categories, Tasks and sticky notes to the same design, and fixes the form gaps found on the way (no way to set a project's end date or an income's date, silent save failures, lost edits). Four stages, with a review stop after each.
todos:
  - id: s1-safe-sample
    content: "Stage 1, first: point the sample-data run at a temporary database so testing forms cannot touch real data"
    status: completed
  - id: s1-form-kit
    content: "Stage 1: build the shared form kit and the unsaved-changes guard"
    status: completed
  - id: s1-editors
    content: "Stage 1: move the income, expense and project editors onto it; add the income date and project end date"
    status: completed
  - id: s1-review
    content: "Stage 1: checks, screenshots, then STOP for review"
    status: pending
  - id: s2-task-editor
    content: "Stage 2: reorder the task editor, fold optional sections, move logic out of build"
    status: pending
  - id: s2-voice
    content: "Stage 2: restyle the voice task sheet and translate its text"
    status: pending
  - id: s2-review
    content: "Stage 2: checks, screenshots, then STOP for review"
    status: pending
  - id: s3-settings
    content: "Stage 3: group Settings under headings and remove the rows More already has"
    status: pending
  - id: s3-wallets-categories
    content: "Stage 3: wallets, one category editor for income and expenses, project members"
    status: pending
  - id: s3-review
    content: "Stage 3: checks, screenshots, then STOP for review"
    status: pending
  - id: s4-tasks-notes
    content: "Stage 4: Tasks page rows and wide layout; flat sticky notes"
    status: pending
  - id: s4-cleanup
    content: "Stage 4: remove unused styles, honour reduced motion, update README, run the benchmark"
    status: pending
  - id: s4-review
    content: "Stage 4: checks, screenshots, then STOP for review"
    status: pending
isProject: false
---

# Day line for forms, Settings and Tasks

## Before you start

- The direction is decided: **Day line** (plum surfaces, flat panels, orange only for the main action and "now"). Do not propose a new palette, font or navigation.
- PRs 6 (Projects and Money) and 7 (finish date and invoice fixes) are merged; `master` is at `d75bbd6`. Run `git fetch origin`, then `git switch --no-track -c feature/forms-and-more origin/master`. The user's uncommitted `docs/` changes come along; leave them as they are.
- The working tree has the user's uncommitted changes in `docs/` (edits, and deletions under `docs/picalica-publish/`). Do not stage, restore or edit them. Always stage files by name.
- Commit, push or open a PR only when the user asks.
- **Stop after each stage** with screenshots and wait for the user's review.

Baseline on Flutter 3.50.0, measured 2026-12-28: **190 tests pass**. `flutter analyze` reports 103 issues: 99 `deprecated_member_use`, 2 `avoid_print`, 2 `use_build_context_synchronously`. The ones inspected are the `flutter/cupertino.dart` deprecation. Do not migrate to `cupertino_ui` here.

## What is wrong today

Found by reading the code, not by using the app. Confirm each one before fixing it.

| # | Problem | Where |
|---|---|---|
| 1 | A project's end date cannot be set. The editor keeps an old value but has no field, yet the Projects line sorts by it, so new projects always land in "no end date" | `lib/screens/projects/widgets/project_dialog.dart` |
| 2 | An income's date cannot be seen or changed; new income is always dated now | `lib/screens/income/add_income_screen.dart` |
| 3 | Save does nothing, with no message, when a required field is missing | income, task and project editors |
| 4 | Cancel, back, Esc and the navigation bar all discard edits without asking (no `PopScope` in the app) | all editors |
| 5 | Income categories can be added and deleted but not edited; every one gets the same colour and icon; delete does not confirm | `lib/screens/income/income_categories_screen.dart` |
| 6 | Opening the end-date picker sets a date even if the user only looks; date pickers in the task editor have no Done or Cancel | `lib/screens/projects/screens/add_task_screen.dart` |
| 7 | White on saturated colours: 2.8:1 on orange (note editor Save, bold toggle), 2.0–4.8:1 across the category palette | expense editor and categories, wallets, sticky notes, voice sheet |
| 8 | Small targets: 24–36px in the voice sheet, task mic, note close and expense row; the note delete icon is about 21px | see files in each stage |
| 9 | "Tap mic to speak" is hard-coded English | `voice_task_sheet.dart:332` |
| 10 | Wallets, Archive and Account appear in both More and Settings | `settings_screen.dart` |
| 11 | Nothing honours the system's reduced-motion setting | mic pulse, waveform, progress bars |
| 12 | The same field, picker and segmented control are rebuilt by hand in each editor, with 8, 10 and 12px corners | all editors |

## Rules for every stage

**Look**
- Use `AppColors`, `AppText`, `AppSpacing`, `AppRadius` and `AppCard`. No `Color(0x…)`, `CupertinoColors.white/black`, raw `fontSize` or numeric radius in screen files. User-chosen colours (wallets, categories, notes) are the exception.
- Orange fill (`AppColors.primary` with `onPrimary` text) appears once per screen, on the main action. Selected chips use the existing `AppFilterChip` style. Orange text uses `AppColors.primaryText(context)`.
- User-chosen colours are only a dot or an `AppIconTile` tint beside a name in normal text colour. Never put text on them.
- No gradients, shadows, blur, rotation or entrance animation.
- Text at least 12px. Contrast 4.5:1 for text, 3:1 for icons and field borders that carry meaning. Targets at least 44×44.

**Behaviour**
- Arabic is the fallback language and is right-to-left. Use directional padding and alignment. Keep amounts in Latin digits. Dates with month or day names already use Arabic digits across the app; do not change that on single screens.
- New text goes in **both** `assets/translations/ar.json` and `en.json` (538 keys each now), then regenerate `lib/core/locale_keys.g.dart`. Write natural Arabic, not a word-for-word copy.
- Icon-only buttons have a `semanticLabel`; selected state is exposed through `Semantics`, not colour alone.
- Hidden amounts (`hideAmounts`) stay hidden everywhere they are now.
- Use `select` or `Selector` for the data a widget needs, not a page-wide `Consumer`.
- Popups keep `useRootNavigator: false` so the navigation stays visible.

**Limits**
- No new packages. No database, sync, PDF, backup or notification changes.
- Keep constructor parameters and existing `ValueKey`s; tests and `add_sheet.dart` rely on them. If a key's control really moves, update its test and keep the same assertion.

---

## Stage 1: form kit, money and project editors

### First: make the sample run safe

`tool/frame_bench.dart` replaces only some provider methods with in-memory ones. In `BROWSE` mode, saving an income, expense, project, wallet, category or note still goes through `DatabaseHelper` to a persistent `planner.db`, which may be the user's real one. **Reset** in Settings deletes that file.

Before running any form in it, point the database at a new temporary folder at the start of `main()`: `sqfliteFfiInit()`, `databaseFactory = databaseFactoryFfi`, then `setDatabasesPath` on a fresh `Directory.systemTemp.createTemp(...)`, as the tests do. Print the path, save one sample income, and confirm that the file in the temporary folder changed. Correct the "never opens the planner database" comment at the top of the file. Do not test import, export or account actions there.

### Form kit

New `lib/core/widgets/app_form.dart`:

| Widget | Job |
|---|---|
| `AppFormPage` | Scaffold with Cancel, title, optional delete and Save. Save is a small orange pill, shows a spinner while saving, and cannot run twice. Content is limited to `AppLayout.formMaxWidth` |
| `AppField` | Label above, control, then error or hint below. A placeholder never replaces the label |
| `AppTextField` | One text field style: panel fill, `AppRadius.md`, 48px minimum, red border on error, optional suffix |
| `AppPickerField` | Looks like a field: value or placeholder, icon, optional clear button |
| `AppAmountField` | Number plus currency button, tabular figures |
| `AppSegmented<T>` | The one wrapper for `CupertinoSlidingSegmentedControl`, replacing the copied white/black label styling |

New `lib/core/widgets/app_pickers.dart`:

- `showAppDatePicker(context, {initial, min, max, mode})` returns `DateTime?`. It has Cancel and Done, and **nothing changes until Done**. This fixes problem 6.
- `showAppPicker<T>` lists options in an `showAppSheet`, with a check on the current one. Its result must tell "None" apart from "cancelled".
- `AppColorPicker` and `AppIconPicker`: wrapping grids with 44px targets, a ring in the text colour plus a check, and semantic labels.

Extend `showAppSheet` in `lib/core/widgets/app_sheet.dart` to stay above the keyboard, and subtract the keyboard from its height limit.

### Unsaved changes

- `AppFormPage` compares the current values with a snapshot taken **after `initState` finishes**. The task editor fills in cost and hourly rate there, and that must not count as an edit.
- If something changed, leaving asks: "Discard changes?" with Keep editing and Discard. If nothing changed, it closes at once, and swipe-back still works.
- Use `PopScope` for back, swipe and Esc. Cancel must call `maybePop`, because `pop` skips `PopScope`.
- **`PopScope` does not cover the navigation bar.** `_goTo` in `lib/screens/shell/app_shell.dart` calls `popUntil`, which skips it. Let open editors register a "may I leave?" callback through `AppShellScope`, have `_goTo` await it before `popUntil`, and unregister on dispose. Ctrl/Cmd+1–4 use `_goTo`, so they are covered too.
- Closing the whole app window is not covered.

### Editors

- **Income and expense** use the same order: amount, title, date, category, wallet, note. Amount is focused when adding. Income gains the date field, with today as the latest date, like expenses. Categories use `AppFilterChip`.
- **Project** (`project_dialog.dart`): name, client, **end date** (optional, clearable), description, then cover. Turn the static function's local controllers into a `StatefulWidget` that disposes them; keep `ProjectDialog.show` as the entry point.
- A linked task shows as one quiet line. Keep the existing message for expenses.
- On Save with missing values: show an error under each field, then scroll to and focus the first one. If saving throws, stop the spinner, keep the input and show a message.
- `ExpensesProvider.addExpense` and `updateExpense` catch and only log errors, so today a failed save closes the editor as if it worked. Let them rethrow after logging, and check their other callers.

### Tests: `test/forms_test.dart`

- An income keeps its original date when edited, and saves a newly picked one
- A project's end date can be set, changed and cleared, and the project moves on the Projects line
- Each editor shows errors for missing fields and saves nothing
- Unchanged editor closes at once; changed editor asks on Cancel, Esc, back **and** a navigation tap; both answers work
- Date picker: Cancel changes nothing, Done applies
- Double tap on Save creates one record
- A failed save keeps the editor open with its input, for expenses too

---

## Stage 2: task editor and voice

### Task editor (`add_task_screen.dart`, 1,421 lines)

Split it into a page and section files under `lib/screens/projects/widgets/task_form/`. Replace the nested `StatefulBuilder` with normal state, and move saving out of the button's inline callback.

```
Cancel          Add task            [Save]
------------------------------------------
Name                                 (mic)
Details                              (mic)
Type     [Feature] [Bug] [Enhance] [Meeting]
Due      12 Jan 2027                   (x)
Status   [ To do | In progress | Done ]
Checklist   + add item
------------------------------------------
> Start date and reminder
> Cost and time          500 EGP, 3h of 5h
> People                 Sara, Omar
> Payment                Unpaid
```

- The lower four rows are folded, and each shows a one-line summary. When editing, a section starts open if the **saved task** has its own value there. Do not judge by the hourly rate, which is prefilled from Settings.
- When the type is Meeting, date, time and reminder move up in place of Due and are always open.
- An error inside a folded section opens it.
- From 900px wide, keep two columns: the main fields, and the four sections open beside them.
- Marking already finished work as paid must not change its finish time (`ProjectProvider.updateTask`, covered by `task_completion_test.dart`).
- Keep all rules as they are: `_applyStartDate`, `_applyMeetingTime`, end not before start, the time override warning, reminders, attachments, and cost calculated from the rate. Add a hint under cost when it is calculated, because later rate or time changes replace a typed cost.

### Voice sheet (`voice_task_sheet.dart`)

- One flat orange mic button with `onPrimary` icon. While listening it becomes a stop button with the "Listening" label. Remove the purple and pink gradient, glow and rings; keep the waveform, in the text colour.
- Translate "Tap mic to speak". Make every small button 44px.
- Ask before discarding a transcript or typed subtasks.
- Parsing and speech recognition do not change.

### Tests

- Saving an existing task with no edits leaves every field equal
- Folded sections: right summary, right ones open, an error opens its section
- Meeting preset from Add still shows time and reminder at once
- `initialDueDate` from Today still arrives
- Voice sheet has no untranslated text in Arabic

---

## Stage 3: Settings, wallets, categories, members

### Settings (`settings_screen.dart`, 1,160 lines)

One scrolling page, 760px at most, with a visible heading per group. Move each group into its own file under `lib/screens/settings/widgets/`.

1. **General:** language, dark mode
2. **Money:** currency, expenses currency, hourly cost
3. **Privacy:** app lock, hide amounts
4. **Reminders:** morning brief with days and time, on-time reminders
5. **Modules:** expenses, tasks
6. **Invoices:** the four print options
7. **Desktop:** density, last section, shortcuts, macOS widget (same conditions as now)
8. **Backup:** export, save, import
9. **Reset**, alone at the end in red

- Remove the Wallets, Archive and Account rows; More has them. The Account row also shows the signed-in email or "working locally", which More does not, so move that line to More first.
- Neutral icons instead of a different system colour per row.
- One helper for the repeated success and error dialogs. Keep the messages, the account checks around backup and reset, and the restart after import and reset.

### Wallets (`payment_methods_screen.dart`)

- Total at the top, then one row per wallet: tinted icon, name and type, balance at the end. Tapping a row opens the editor; delete moves inside it. Update the `delete-wallet-bank` test to follow, and keep its "wallet in use" assertion.
- The editor uses `AppFormPage`. Type picks a default icon, but must not replace one the user chose.

### Categories

- One `CategoryEditorSheet` for income and expenses: name, colour, icon and a live preview row. It replaces both alert dialogs.
- Income categories become editable through the existing `IncomeProvider.updateCategory`. Do not call `addCategory` for an edit: its insert ignores existing ids. Preserve `isDefault`.
- Both lists confirm before deleting and keep the "in use" notice.

### Members, account, archive, lock

- `project_members_sheet.dart`: use `showAppSheet`, tap to edit, member form as a sheet with the shared fields.
- `account_screen.dart`, `archive_screen.dart`, `auth_screen.dart`: tokens and shared fields only. **Do not change sign-in, sync, conflict or lock logic.**

### Tests

- Every setting is still reachable and saves; module and platform conditions still hold
- Editing an income category keeps its id, its default flag and the incomes that use it
- Deleting a used wallet or category is still refused
- `macos_widget_settings_test`, `on_time_reminders_test`, `morning_brief_test` and `account_screen_test` pass

---

## Stage 4: Tasks, sticky notes, cleanup

### Tasks (`lib/screens/todos/`)

- **List:** use Today's row style (`DayTaskRow` in `home/widgets/day_items.dart`), with the project name on the second line instead of a caption above each card. Extend the row if it lacks something `TaskCard` offers here; do not copy it. `TaskCard` stays on the project page.
- Tapping a task opens `TaskDetails`, as Today does: a sheet on phones, beside the list from 1024px. Edit opens the editor.
- **Header:** search on its own row on phones, then the view switch with text labels, then status chips. Status stays hidden on the Board.
- **Board and Calendar:** flat columns and cells with the same row text. Keep long-press drag on phones, and add a "Move to" choice so drag is not the only way.
- The page is one `Consumer<ProjectProvider>`. Select only the needed data so a timer tick or an unrelated change does not rebuild the list.

### Sticky notes (`sticky_notes_section.dart`)

- Keep the paper colours, formatting and position at the end of Today. Remove rotation, tape and shadows. Text is 14px, not scaled down to 11px.
- Tapping opens the editor through `showAppSheet`; delete moves inside it. Save uses `onPrimary` text.

### Cleanup

- Delete unused items from `app_colors.dart`: the seven `*Gradient` lists, `shadowColor`, `cardShadow`, the `*Light` variants, `primaryDark`, `expenseSecondary`. Check again with a search first; `expensePrimary` is only used by a gradient.
- Replace `DashboardStyle` and `DashboardPanel` (used only by sticky notes and `cash_flow_chart.dart`) with the tokens, then delete `dashboard_style.dart`. Remove `AppShadows` once nothing uses it.
- Reduced motion: when `MediaQuery.disableAnimationsOf(context)` is true, progress bars jump to their value and the mic and waveform stay still.
- README: version is 1.4.0+14 (it says 1.3.0+12), the "top-bar icons" line is out of date, and the Settings, Tasks and wallet sections need the new layout.

### Tests

- Update `todos_screen_test.dart`, keeping list, search, complete, board drop and calendar coverage; add "Move to" and the wide details panel
- Reduced motion shows final values at once

---

## Checks for every stage

1. `fvm flutter analyze`: no errors or warnings, and no new rule beyond the baseline. New files may add the known `cupertino.dart` deprecation.
2. `fvm flutter test`: all pass. Never delete a test to make it pass.
3. Add changed screens to the size test in `test/home_dashboard_test.dart` ("secondary screens and editors fit"). It covers phone to desktop widths, both languages and larger text. Include a light theme run.
4. Run the app with **sample data only**, after the safety step in stage 1: `fvm flutter run -d macos -t tool/frame_bench.dart --dart-define=BROWSE=true`. Never test against the user's real planner data.
5. Screenshots for review: changed screens at 390 and 1280px, Arabic and English, light and dark, plus one error state.
6. By keyboard: Tab order follows the reading order, focus is visible, Esc asks when there are changes.

After stage 4, run `fvm flutter run --profile -d macos -t tool/frame_bench.dart` on the base commit and the result, alternating, at the same window size. Compare only rounds with full frame counts (see `docs/DESKTOP_UI_PERFORMANCE.md`) and report the result even if nothing improved. That file has the user's uncommitted edits, so give the numbers in chat and ask before adding them.

## Done when

- The 12 problems above are fixed, or reported as not reproducible
- No screen under `lib/screens` has raw colours, font sizes or radii, apart from user-chosen colours
- Every feature reachable before is still reachable

## Not included

Global search (Ctrl/Cmd+K), PDF styling, the home-screen widget, onboarding, the `cupertino_ui` migration, and any change to stored data.
