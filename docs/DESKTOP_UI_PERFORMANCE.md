# Desktop UI & Performance — Audit + Enhancements

Date: 2026-10-13 · Scope: desktop-first review (macOS/Windows), UI professionalization, latency fixes.

## Project filters, compact branding and network access (2026-10-18)

- Desktop top navigation no longer shows the app name, including narrow macOS
  and Windows windows. The in-app brand icon is 24 pixels (40 on the splash).
  Native window controls and module navigation remain available.
- Project tasks have always-visible, trimmed, case-insensitive name search.
  Expanded filters combine task type, status, payment and member using AND.
  Completed legacy records are included under Done; archived tasks stay hidden.
  Clear resets every filter, and selecting another project resets search/state.
- Filter groups wrap and scroll in a bounded panel, leaving room for tasks.
  Opening filters dismisses the keyboard; tapping search collapses the panel.
  Arabic large-text regressions also exposed task status/timer-row and action
  button overflows; those controls now wrap within the available width.
- The existing public USD endpoint responded successfully with EGP and SAR
  rates. Both macOS Runner configurations were missing
  `com.apple.security.network.client`; the entitlement regression failed before
  adding outbound access. Android already declares INTERNET; HTTPS does not
  need an iOS App Transport Security exception.
- Rate fetching has an eight-second whole-request deadline (including headers
  and body), force-closes the client, and rejects invalid, non-finite, incomplete
  or wrong-base data. Refreshes are coalesced, settings finish loading first,
  and saved rates older than a day refresh when the dashboard opens. Offline
  failures preserve saved rates/time, release the busy indicator and display a
  localized saved/default fallback message with a manual retry.
- The rate card identifies daily reference rates and links to its provider.
  This is not a live market-price feed. See the provider's
  [open-access API documentation](https://www.exchangerate-api.com/docs/free)
  for daily update frequency, caching and attribution requirements.
- Regression coverage: API response parsing, stalled headers/body, HTTP errors,
  persistence/offline fallback, deduplication and stale refresh; real project
  screen interaction for combined filters, reset and Arabic search; desktop
  branding at narrow/wide sizes. No user records are changed by these tests.
- Verification: all 70 Flutter tests pass. Analysis has no errors or warnings;
  four pre-existing info lints remain in the PDF examples. A live read-only
  probe of the production Dart CurrencyService also fetched valid EGP/SAR rates
  over HTTPS; the temporary probe was removed after verification.

## macOS task-save crashes (2026-10-18)

The two task-save crash reports at 21:24 terminate with SIGILL inside
`FlutterLocalNotificationsPlugin.buildUserNotificationContent`, called by
`zonedSchedule`. Notification initialization supplied Android/iOS settings but
no macOS settings. Startup caught that initialization error and continued;
saving then reached the native content builder without its persisted presentation
defaults. The native plugin force-unwraps those defaults, terminating the app.
The task database insert happens before scheduling, so a task may already exist
after the crash; no existing records were removed or recreated.

The notification service now configures macOS Darwin settings/details and makes
every operation await a shared initialization future. Initialization failures
skip optional native operations safely; reminder errors cannot fail a committed
task save. A failed initialization can be retried rather than caching failure.

An earlier task-editor speech crash at 21:22 was a separate TCC termination for
missing `NSSpeechRecognitionUsageDescription`. Runner now declares speech and
microphone usage descriptions, with microphone input permitted in both debug
and release sandbox entitlements, matching the speech plugin's macOS example.

The regression uses the real ProjectProvider, temporary SQLite database, and
real macOS notification argument serialization. It failed before the fix when
scheduling reached the native boundary without initialization. It now holds
initialization pending while saving, verifies only one initialization occurs,
checks create/edit persistence, and injects notification permission errors while
confirming tasks still save. Privacy/entitlement checks cover the speech abort.
No test records are inserted into the user's planner database.

Verification: all 53 tests pass. Full analysis has no errors or warnings, with
four existing info lints in the PDF examples. A full app restart is required
to load the rebuilt executable and privacy metadata. The signed Intel/Apple
Silicon release builds successfully, passes deep/strict signature verification,
and contains both privacy descriptions and the microphone input entitlement.

## Current application-wide UI (2026-10-18)

- The dashboard palette is now the shared theme: navy surfaces, bordered panels,
  orange actions, consistent typography, fields, grouped settings and controls.
  Applies to modules, details, editors, wallets, categories, archive and auth.
- Top-bar module icons replace both sidebar and mobile drawer/bottom navigation.
  Phones show a compact two-row header; wider windows use one row with hover
  labels. The in-app logo is 24 pixels (40 on the simplified splash screen).
- A nested content navigator keeps the bar accessible in editors. Module changes
  close local detail routes, back returns within the module, and all Cupertino
  dialogs/popups use the same local navigator. Saved module selection, hidden
  modules, Ctrl/Cmd+1..6, Ctrl/Cmd+N and Escape remain supported.
- The obsolete compact-sidebar setting was removed. Its old stored preference
  is ignored; financial data and other preferences are untouched.
- Responsive regressions cover modules, editors, nested back, popup cancellation,
  resizing, saved/disabled selections, amount privacy, Arabic RTL and larger text.
  Chart legend/settings controls wrap on narrow screens; wallet privacy now also
  updates immediately from the shared top-bar button.
- Earlier sidebar references below describe historical work, not current UI.
- Current verification: all 49 tests pass. Full analysis reports no errors or
  warnings; four existing info lints remain in the PDF examples.

## Findings (audit summary)

| Severity | Finding | Location |
|---|---|---|
| 🔴 Critical | Windows/Linux builds had **no working database backend** — `pubspec.lock` only resolved sqflite implementations for android/darwin, so the shipped `fekra_pos.exe` could not open its DB | `pubspec.yaml` |
| 🔴 Critical | Every running-timer task card spawned `Timer.periodic(1s)` + bare `setState(() {})`, rebuilding the **entire card** per second (chips, shadows, progress bars). N visible timers = N full rebuilds/sec | `task_card.dart` |
| 🔴 Critical | `Consumer5<Income, Expenses, Project, Wallet, Settings>` rebuilt the whole home summary row + re-folded all data on **any** notification from **any** of the 5 providers | `home_summary_cards.dart` |
| 🟠 High | Outer `Consumer<ProjectProvider>` wrapped all of `HomeScreen` (nav bar, previews, wallet strip) — any project change rebuilt everything | `home_screen.dart` |
| 🟠 High | All `SettingsProvider` setters called `notifyListeners()` even when the value didn't change (the app root subscribes to `isDarkMode`) | `settings_provider.dart` |
| 🟡 Medium | Entrance animations (`flutter_animate`, per-item `delay: i*40`) replayed whenever list items scrolled out of the viewport and remounted, and on initial load of every data change | `expenses_screen.dart` |
| 🟡 Medium | Double shadow layers on cards (USD rate widget, expense chart card) — inconsistent elevation language | multiple |
| 🟡 Medium | FFI `getDatabasesPath()` default is CWD-relative (`.dart_tool/...`) — wrong for a shipped desktop app | `main.dart` |

## Changes made

### Performance (desktop latency)
1. **Windows/Linux database fixed** — added `sqflite_common_ffi`, initialized before `runApp`, and pinned the DB directory to the per-user Application Support folder (`_configureDesktopDatabase()` in `main.dart`).
2. **Timer ticking isolated** — new `_LiveTimerChip` in `task_card.dart` owns the 1-second ticker; only the elapsed-time text rebuilds per tick, never the card.
3. **Home summary split** — `home_summary_cards.dart` now uses per-card scoped `Consumer`s; a change in expenses only rebuilds the expenses card. Row structure rebuilds only when the *structure* changes (wallet added, expenses toggled).
4. **HomeScreen de-coupled** — removed the screen-wide `Consumer<ProjectProvider>`; task progress, active timers, and recent projects are now self-subscribing widgets (`_TaskProgressCard`, `_ActiveTimersSection`, `_RecentProjectsSection`).
5. **Spurious notifies eliminated** — all `SettingsProvider` setters early-return when the value is unchanged.
6. **Animations play once** — expenses screen gates entrance animations behind a first-frame flag; desktop layout never animates list items. Per-item animations capped at the first 8 items on mobile.
7. **Desktop cursor feedback** — `MouseRegion(cursor: SystemMouseCursors.click)` on task cards, timer button, expense cards, project cards, income tiles.

### UI professionalization
8. **Design token system** — new `lib/core/utils/app_tokens.dart`:
   - `AppRadius` (6/8/12/16/20/24), `AppSpacing` (4→32)
   - `AppText` — full Almarai type scale (display/sectionTitle/heading/cardTitle/body/caption/micro/amount) with context-resolved colors for dark mode
   - `AppShadows` — one soft card shadow + one hero shadow (replaces ad-hoc 1–2 layer stacks, fixes the double-shadow inconsistency)
   - `AppCard.container()` — the single standard card decoration
   - `AppClickable` — GestureDetector + mouse cursor for desktop
9. **Tokenized the highest-visibility surfaces**: home previews, wallet chips, task-progress card, USD rate card, income tiles, expense summary/chart cards, home section headers.

## Dashboard redesign (2026-10-18)

- Recreated the supplied Stitch dashboard as native Cupertino widgets: navy
  surfaces, orange accents, four financial metrics, task progress, compact
  transactions and wallets. Light mode and Arabic/English remain supported.
- Layout uses the available content-pane width: two metric columns on phones,
  four on wide desktops,
  and a two-column section layout when the pane is at least 1040 logical pixels.
  Module navigation now lives in the shared top bar.
- Existing providers and editors power every metric and action; no sample data
  or simulated online status ships in the dashboard. Expense preview values
  use the expense currency, and privacy hides transaction amounts and rates.
- Preview lists are capped at three records; provider selectors scope updates,
  and the shared timer ticker only rebuilds elapsed-time labels. The redesign
  adds no blur effects, entrance animations, network fonts or dependencies.
- Dashboard tests cover 320–1440 logical pixels, both languages and themes,
  larger text, active timers, privacy, navigation and empty data. Optional visual
  captures can be generated with
  `flutter test test/home_dashboard_test.dart --dart-define=DASHBOARD_CAPTURE_DIR=/private/tmp`.
- Verification: all 43 tests pass; analysis of `lib/screens/home` and
  `test/home_dashboard_test.dart` reports no issues.

## Verified

- `flutter analyze` — 0 errors, 0 warnings (10 pre-existing info lints unrelated to this change).
- `flutter test` — 20/20 passing.

## Recording follow-up (2026-10-18)

The supplied 26-second macOS recording shows a green triangular rendering
artifact persisting while a project opens. The following fixes address the
recorded rendering issue and errors reproduced in the running app:

- Use the documented macOS Skia fallback (`FLTEnableImpeller = false`) on
  Flutter 3.47.2. Impeller/Metal is a suspected cause of the GPU artifact;
  the rebuilt app logs the Skia backend and its captured project view renders
  without the triangle. This is a renderer workaround, not an engine fix.
  See [Flutter's macOS renderer documentation](https://docs.flutter.dev/perf/impeller#macos).
- Register `Almarai` with the exact family used by the UI and mark the bundled
  regular face as weight 400. The font-manifest regression test failed before
  the fix and passes afterward.
- Replace the outer desktop scrollbar with independent project/task pane
  controllers. Disable navigation-bar background blur in desktop project
  panes, and avoid unnecessary section rebuilds when selecting the same section.
- Reuse task/member caches when reopening projects, including empty projects.
  A database-backed test opens cached projects 20 times without a provider
  notification or replacing their task lists.
- Fix Income/Expenses consumers using the parent widget's `BuildContext` for
  `context.select`. Both screens reproduced the runtime assertion in tests;
  both now use the consumer's own context and rebuild successfully.

### Native macOS widget

Settings > Desktop now includes a macOS widget switch and add-widget
instructions. The embedded `PlannerWidget.appex` supplies small/medium widgets
for Desktop and Notification Center, with English/Arabic strings. Snapshots
contain task progress, at most three upcoming task names, and an active timer
count. They exclude financial data and archived tasks. Enabling app lock hides
all task data; disabling the widget replaces the shared snapshot with an empty
disabled state.

The app coalesces provider changes and skips identical snapshots. Native file
writes run on a serial background queue with atomic replacement; widgets never
open SQLite or run a polling loop. WidgetKit controls actual refresh timing.

Runner and PlannerWidget now share their signing configuration through
`macos/Runner/Configs/AppInfo.xcconfig`: `DEVELOPMENT_TEAM = J42PT5X89M`
(the existing iOS Runner team), `CODE_SIGN_IDENTITY = Apple Development`, and
`PLANNER_APP_GROUP = $(DEVELOPMENT_TEAM).com.litesystems.smartplanner`.
Both Info.plist files and all three entitlement files consume that one group
setting. Use the same authorized team for both targets if changing signing.
An ad-hoc build cannot enable widget sharing.
See [Apple's macOS app-group guidance](https://developer.apple.com/documentation/xcode/accessing-app-group-containers).

#### Widget activation error fix (2026-10-18)

The reported `widget_app_group_unavailable` error reproduced because the release
app and extension were ad-hoc signed with no team. Their former group variable
expanded to the bare app identifier, which the native prepare guard rejects.
The app's existing development certificate for its iOS team was available, so
both macOS targets now use that identity; no new certificate or portal group
registration was created.

Verification: the rebuilt app and extension have team `J42PT5X89M` and the same
`J42PT5X89M.com.litesystems.smartplanner` entitlement. Deep/strict signature
verification succeeds with access to macOS trust services. The native
`macos/Tests/WidgetReadinessProbe.swift` exercises the production container lookup;
run from a temporary probe bundle signed by the same team and entitled for the
group, it fails against the old build and passes against the new one, including
atomic JSON snapshot write/read using a unique disposable file. It never
overwrites `planner-widget.json` or changes the user's widget preference.

All 50 Flutter tests pass. The settings regression reproduces the original raw
PlatformException dialog before the UI fix; failures now show localized,
error-specific messages without the internal exception, and a failed prepare
keeps the switch off. Restart the app to load its new native signature before
trying the switch again.

After installing/running the signed app, enable the switch, right-click the
desktop > Edit Widgets > Smart Planner, and choose a size. macOS requires the
user to place the widget; the app provides setup instructions and a shortcut
to Desktop settings.

Regression checks: `flutter test` (font manifest, populated split-pane scrolling,
project cache reuse, finance-screen rebuilds, and widget privacy/coalescing),
`flutter analyze`, and `flutter build macos --release`.

## Finance screens and desktop sidebar follow-up

The running development app still held the old Income/Expenses consumer code,
so it continued reporting `context.select` outside build until hot reload.
Checking the running app after reload confirmed both sections render without
error widgets. Populated-screen regressions additionally caught an overflowing
Income title/metadata column in fixed-height cards and an unbounded category/date
row in Expense cards. Those labels now fit their available space.

The desktop sidebar header now includes a direct expand/collapse button. It
uses the existing `compactSidebar` preference, keeps the selected page alive,
and remains available in both 240px expanded and 76px compact layouts. Labels
are translated in English and Arabic. Tests cover toggling, navigation and
preference persistence for macOS and Windows with both text directions.

The Expenses total, category values and chart now all use `expensesCurrency`.
Previously the total used the app's main currency, categories added raw amounts
in different currencies, and the chart labeled them with the expense currency.
A regression with EGP 50 + USD 1, a 50 EGP/USD rate, and SAR as the main currency
now consistently reports USD 2 for the total and category instead of labeling
SAR 8 as USD and plotting 51 raw units against it.

## Recommended follow-ups (not yet done)

- ~~`onTaskPaidChanged` wired inside `HomeScreen.didChangeDependencies`~~ **Done** — wiring moved to `ProviderWiring` in `main.dart`, an always-mounted widget below the providers with the same restart semantics.
- ~~Desktop content pane has no scroll indicator~~ **Done** — `PrimaryScrollController` + `CupertinoScrollbar` (`thumbVisibility: true`) wrapped around the shell content pane in sidebar mode; compact mode untouched.
- ~~Linux runner default window sizing is the Flutter stub~~ **Done** — min size 800×560 added in `linux/runner/my_application.cc` (default is already 1280×720), matching the macOS Runner.
- ~~`app_styles.dart` vestigial file~~ **Deleted** (no imports existed).
- Expense/income/project/task list cards now consume the token system.

## Second-pass changes (this round)

1. `main.dart` — new `ProviderWiring` widget moves the task→income cross-provider wiring out of HomeScreen, eliminating the hidden coupling where the side effect only existed after Home was built at least once.
2. `app_shell.dart` — persistent desktop scrollbar for the content pane (sidebar layouts only; mobile scrolling behavior unchanged).
3. `expense_card` / `project_card` / `task_card` — migrated to `AppCard.container` / `AppRadius` / `AppShadows.card` tokens; consistent radii and single unified shadow.
4. `linux/runner/my_application.cc` — window min size 800×560.

## Recommended follow-ups (remaining)

- `add_task_screen.dart` (1,160 lines) and `project_detail_screen.dart` (820 lines) predate the token system — migrate when next touched.
- Home dashboard now uses a `CustomScrollView`; its curated sections remain bounded to three preview records each rather than rendering full collections.
- `todos_screen.dart` recomputes the full expand/sort per notification — fine at personal-finance data volumes, worth memoizing if task counts grow into the thousands.

## Third-pass changes (2026-10-16)

### Performance

1. **Voice sheet save button scoped** — `voice_task_sheet.dart` no longer calls
   `setState(() {})` on every keystroke (`onChanged`) or after speech init. The
   save button enable state now lives in a `ValueListenableBuilder` bound to
   `_taskNameController`; only the button subtree rebuilds per keystroke.
2. **Voice-field mic indicators scoped** — `add_task_screen.dart`
   `_toggleFieldSpeech` used to `setState(() {})` the entire sheet on every
   listening-status change and recognition result. `_listeningFieldName` is now
   backed by a `ValueNotifier` (`_listeningFieldNotifier`); the three mic
   suffixes (`_buildMicSuffix`) and the three "listening" placeholders are
   `ValueListenableBuilder`-scoped, so nothing else in the 1,100-line sheet
   rebuilds during dictation. The now-unused `StateSetter dialogSetState`
   parameter was removed from `_toggleFieldSpeech` / `_buildMicSuffix`.
3. **Archive list virtualized** — `archive_screen.dart` switched its
   project-grouped non-builder `ListView` to `ListView.builder` (one section per
   project group). Audited the other flagged lists and converted nothing there,
   because they were already builder-based or fixed-content:
   `projects_screen.dart:101`, `todos_screen.dart:89`,
   `income_screen.dart:140` (builder), `settings_screen.dart:52` /
   `home_screen.dart:120` (fixed curated sets — documented as acceptable).
4. **Animation-gate audit** — re-checked the spots the second pass flagged:
   `expense_categories_screen.dart` (`_CategoryList`) and `expenses_screen.dart`
   (`_entranceDone`, desktop check, first-8 cap on `_expenseCard`) already
   implement the documented gate. No additional ungated entrance animations
   found; nothing changed.

### UI professionalization

5. **`project_detail_screen.dart` tokenized** — filter panel/chips, filter
   toggle + count badge, customer label, bottom action row, and the voice
   gradient button now consume `AppRadius`/`AppSpacing`/`AppText`.
   `AppShadows.hero` replaces the ad-hoc single-layer mic-button shadow.
   Filter chips use `AppColors.elevatedBackground(context)` instead of
   hard-coded `systemGrey6`, so they adapt to dark mode, and are wrapped in
   `AppClickable` for desktop cursor feedback.
   Note: the purple/pink voice gradient (`0xFF8B5CF6`→`0xFFEC4899`) is kept
   literal; only its pink stop references `AppColors.expensePrimary`. If it
   gains a third usage, promote it to a named gradient in `AppColors`.
6. **`add_task_screen.dart` tokenized (mechanical pass)** — section paddings,
   field paddings, gaps, and card radii converted to `AppSpacing`/`AppRadius`/
   `AppText`. Values outside the token scale (2, 6, 10 px insets) were left
   literal rather than nudging the layout to the scale.

## Today redesign bench (2026-12-28)

Direction **B (Day line)** on macOS profile, `tool/frame_bench.dart`, window
1512×825 logical px, Arabic locale, in-memory providers (20 projects × 15 tasks,
no SQLite). Three rounds; timings are build/raster ms per frame (120 Hz budget
≈ 8.3 ms).

| Scenario | Build p90 | Raster p90 | Frames > 8.3 ms (build or raster) |
| --- | --- | --- | --- |
| `open-home` (16× Today ↔ Projects) | ~4.0 | ~0.8 | 0–1 / 36 |
| `scroll-home` (2× full list scroll) | ~0.2 | ~0.4 | 0–1 / ~710 |
| `task-change` (20× provider notify) | ~2.5 | ~0.5 | 0 / 21–22 |

The now marker uses a scoped `ValueListenableBuilder` so minute ticks do not
rebuild the whole Today page. Project cards select their own summary (see the
next section), so a task edit on Today leaves the cards on the kept Projects tab
alone.

Re-run: `flutter run --profile -d macos -t tool/frame_bench.dart`

## Projects and Money bench (2026-12-28)

`master` (983d821) against the Projects and Money redesign: same benchmark
script, machine and window (1512×825), three alternating pairs, first round of
each. Build ms per frame, shown as the range over the three runs.

| Scenario | Before | After |
| --- | --- | --- |
| `task-change` p50 (Projects kept in the background) | 6.9–7.2 | 1.4–1.5 |
| `task-change` frames > 8.3 ms, of 22 | 3–5 | 0 |
| `one-task-on-projects` p90 | 5.1–7.2 | 3.1–3.6 |
| `scroll-projects` p50 | 0.93–0.98 | 0.94–0.97 |
| `scroll-home` p50 | 0.45 | 0.44–0.47 |
| `open-home` p90 | 12.4–13.9 | 12.7–13.1 |
| `open-money` p90 | 17.1–18.0 | 14.4–18.1 |

The gain is in reacting to changes: the Projects page used to rebuild every card
through one `Consumer`. Now the page selects the project list and each card
selects its own `ProjectSummary`, which compares by value. Opening pages and
scrolling did not change.

macOS slows a window it considers idle, which makes later rounds useless (about
40 scroll frames instead of 725). Compare only rounds with full frame counts.

### Retro (2026-12-28, Day line ship)

- Keep **profile** benches on major Home/shell changes (`tool/frame_bench.dart`).
- **Per-widget `select`** beats blanket `Consumer` on list cards, but only when
  nothing above the cards listens to the whole provider.
- **Day-plan edge rules** (no overdue meetings, week dots with `now:`) belong in
  unit tests so they do not regress when sorting changes.

## Verified

- `flutter analyze` — 0 errors, 0 warnings (10 pre-existing info lints, unchanged).
- `flutter test` — 20/20 passing.
