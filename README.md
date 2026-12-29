# Planner AI

[**التوثيق بالعربية / Documentation in Arabic**](./docs/DOCUMENTATION_AR.md)

Planner AI is a comprehensive freelance, project, task, and finance management app built with Flutter. It combines project tracking, time billing, income/expense management, wallets, reminders, PDF invoicing, voice input, backup/restore, and full Arabic/English localization in one offline-first app.

- **App name:** Planner AI
- **Package:** `planner` · **Version:** 1.4.0+14
- **Bundle ID (iOS):** `com.litesystems.smartplanner`
- **UI:** Responsive Cupertino in light and dark themes, with an indigo primary color that can be changed in Settings. Phones use a bottom bar, tablets a narrow rail and wide windows a labelled sidebar, with Today, Tasks (from 600px), Projects, Add, Money and More
- **Platforms:** Android, iOS, Web, macOS, Windows, Linux

## Optional accounts and sync

Email/password accounts and private cross-device sync use Firebase Authentication
and Cloud Firestore on the free Spark plan. Projects, tasks, finances, notes, and
selected preferences save locally first; images and attachments remain on each
device. Accounts are optional. See [Firebase setup](docs/ACCOUNT_SYNC.md) for the
security rules, project configuration, and verification. Free hosting has quotas.

## Features

### Today
- The meter shows the running task: a clock, what it has earned so far, and one ruler with hours above and earnings below, with Pause and Done. Other running timers are rows under it; with none running it offers the next task with Start
- Overdue tasks (today only, long lists start folded), work for any time that day, and what was finished that day
- Undated tasks appear while they are in progress or after their timer was paused that day
- Finishing a task shows Undo for six seconds; it puts back the status, time, cost and a running timer
- Beside the tasks on wide windows, and in one column on phones: the week with each day's project colours, meetings by time, payments you are waiting for, and sticky notes
- Details with timer, done, checklist, edit and project: a sheet on phones, beside the tasks on wide windows
- An empty day offers to add a task due that day

### Money
- Net balance first, then income against expenses for the last 6 months in the app currency (hidden while amounts are hidden)
- Income or expenses with a breakdown by category, and the records with search, category and month filters
- **Awaiting payment**: finished, priced, unpaid tasks, oldest first. **Mark paid** asks which wallet received the money and creates one income record; Undo removes it again
- Wallets, and US dollar rates (EGP and SAR) with refresh, source and last update; beside the page on wide windows

### Projects
- A grid of cards with a coloured cover or the project's photo, progress, end date and unpaid amount; on wide windows a line shows the end dates of the next 30 days. Live search, sorting and status filter
- Each project has a colour, chosen in its form or given automatically, which it keeps in lists and in the calendar. The choice syncs and is in backups
- Add/edit projects: name, description, customer, end date, status, colour, cover image (gallery/camera) or icon cover
- Project page: name and client, invoice actions, totals with a paid/unpaid bar, then tasks with filters and multi-select. Description, time against estimate and members stand beside them on wide windows
- Per-project invoice: **print, share, save, and preview as PDF**

### Tasks
- Full task editor: name, details, cost + currency, start/end dates, status (`To Do` / `In Progress` / `Done`), type (`New Feature` / `Bug` / `Enhancement` / `Meeting`)
- Paid tracking with payment-method selection — marking a task paid **auto-creates an income record**; unpaying removes it
- Built-in time tracker: start/pause timer, accumulated time-spent, hourly rate with automatic cost calculation, timer start/end range, estimated vs. actual time
- Subtasks checklist with CRUD
- File and image attachments (persisted locally)
- Team members per project (name, phone, email, color avatar) with task assignment
- Task reminders: automatic local notifications on the start date and at 09:00 on the end date
- Completing a task stops its running timer
- Bulk archive (only done + paid tasks are archivable), archive screen with restore, per-project grouping, totals, and **print/share archive PDF**

### Morning Brief
- Built on the device from local data; works offline
- On by default, Monday to Friday at 08:00; days and time are set in Settings and stay on that device
- Local notification on Android, iOS and macOS, with counts only (no amounts) and generic text while app lock is on; days with nothing to report are skipped
- The same work is on the Today page; Windows, Linux and web have no brief notification
- On Android, on-time delivery of briefs and task/meeting reminders needs the "Alarms & reminders" permission (Settings → On-time reminders); without it Android can deliver up to an hour late
- Text is prepared for the next 7 days and refreshed when data changes or the app opens, so briefs stop if the app stays closed for a week

### Assistant (macOS, optional)
- Asks the AI agents already signed in on your Mac: Claude Code, Cursor, Codex (GPT), OpenCode, or one you add. No API keys
- Morning brief, project status with GitHub activity, and free questions, on demand or on a schedule
- The latest results show on Today, under the task meter
- Suggests new tasks and notes; nothing is saved until you add it
- Off by default. Needs a small helper on the Mac: see [the assistant guide](docs/ASSISTANT.md)
- Results sync with your account and can be read on other devices

### Voice Task Creation
- Speech-to-text sheet with one mic button that becomes Stop while listening; closing it asks before discarding a draft
- Bilingual parsing (English + Arabic): detects subtask markers (`with subtasks`, `مع المهام الفرعية`, …) and delimiters (`,`, `،`, `and`, `then`, `ثم`, `و`)
- Live transcript plus parsed task/subtask preview with manual editing before saving
- Locale-aware recognition (`ar-EG` / `en-US`)

### To-Do Aggregator (optional module)
- **List**: active tasks from every project, grouped into Overdue / Today / Upcoming / No due date / Done, with one-tap complete. Rows show the project, due date, running timer and checklist progress
- Tapping a task opens its details (timer, done, edit, project): a sheet on phones, beside the list on wide windows
- **Board**: To Do / In Progress / Done columns; drag a card to change its status (long-press first on phones) or use its "Move to" button
- **Calendar**: Monday-first month grid; tasks sit on their end date (or start date), tap a day to list its tasks, beside the calendar on wide windows
- **Search everything**: projects and tasks by name, from the header or `Ctrl/Cmd + K`
- Search by task or project name in every view; status chips in List and Calendar
- Weekly PDF report of completed tasks
- Can be toggled on/off in Settings

### Income Management
- Income list with search, category and month filters; the total follows the filters
- Deleting income that came from a paid task asks first, then marks that task unpaid
- Add/edit income: title, amount + currency, date, category, payment method, note, optional linked task
- Income categories with CRUD (name, color, icon); delete blocked when in use
- Default seeded categories: Projects, Freelance, Other

### Expense Management (optional module)
- Month + category filters, total badge, count, grouped list
- Add/edit expenses with the same fields as income
- Expense categories with CRUD and usage-guarded delete
- Default seeded categories: Tools & Software, Subscriptions, Office, Travel, Other
- Pie-chart breakdown by category (`fl_chart`)

### Wallets / Payment Methods
- Total balance at the top, then one row per wallet; tap a row to edit or delete it
- Wallet types: `cash` / `visa` / `bank` with name, color, auto icon, card number, starting balance
- Live per-wallet balance = starting balance + income − expenses (with currency conversion)
- Delete blocked when the wallet is referenced by tasks, income, or expenses

### Finance & Currencies
- Three currencies everywhere: `EGP`, `USD`, `SAR` (separate display currency for expenses)
- Live exchange rates from `open.er-api.com` with USD-pivot conversion
- Configurable hourly cost default for time billing
- Amount privacy mode (`hideAmounts` masks all money as `••••`)
- Consistent `formatMoney` / `convert` helpers across UI, PDFs, and balances

## Services

| Service | File | What it does |
|---|---|---|
| `DatabaseHelper` | `lib/core/services/database_helper.dart` | Singleton SQLite (`planner.db`, v21, legacy `masrofy.db` auto-migrated). 9 tables: projects, tasks, members, task-assignees, payment methods, income, income categories, expenses, expense categories. Full CRUD + usage counters + reset. Desktop uses `sqflite_common_ffi`. |
| `DatabaseBackupService` | `lib/core/services/database_backup_service.dart` | WAL checkpoint + copy, share backup (`.db` via `share_plus`), save-to-storage picker, import picker with validation (must contain `projects` + `tasks`), safe database replacement. |
| `PdfService` | `lib/core/services/pdf_service.dart` | A4 RTL/LTR invoices in IBM Plex Sans Arabic with the app logo, header (project/customer/date), summary tables, per-task cards (price, paid badge, type badge, time-spent, dates, timer range, subtasks checklist), page footer, draft watermark. Print / share / save / preview. Content toggles for hour-cost, task time, task type, subtasks. |
| `NotificationService` | `lib/core/services/notification_service.dart` | `flutter_local_notifications` + `timezone`. Init (Android + iOS, permission request), task reminders (start date + 1h, and 09:00 on the end date; skipped if past), cancel on update/delete/complete/archive. |
| `CurrencyService` | `lib/core/services/currency_service.dart` | Fetches latest USD → EGP/SAR rates from `https://open.er-api.com/v6/latest/USD` (8s timeout, null-safe fallback to saved rates). |
| `BiometricService` | `lib/core/services/biometric_service.dart` | `local_auth` authentication (`canCheckBiometrics \|\| isDeviceSupported`, device PIN fallback allowed, persists across backgrounding). |

Supporting utilities: `currency_helper` (normalize/format/convert/symbols), `speech_parser` (bilingual voice parsing), `file_persist` (persist picked images), `app_layout` (600/1024 breakpoints, responsive content, sheets, desktop scroll behavior), `app_thems` (Cupertino light/dark themes), `app_tokens`/`app_colors` (shared design tokens), `app_navigation_bar`/`app_list_section` (consistent page headers and grouped panels), `enums`, `icon_utils`, `restart_widget` (full restart after restore/reset), `app_lock_gate` (auto-lock overlay).

## App Protection & Settings

- Optional biometric/PIN app lock with auto-lock when the app goes to background (`AppLockGate`)
- Compact splash screen with settings preload and saved-locale restore; no artificial animation delay
- Settings is one page with headed groups: General (language, dark mode, primary color), Money (currencies, hourly cost), Privacy (app lock, hide amounts), Reminders (morning brief, on-time reminders), Modules (expenses, tasks), Invoices (print options), Desktop (compact density, which sets lists and cards closer together, last section, shortcuts, macOS widget), Backup, and Reset
- Wallets, Archive and Account open from More
- The bottom bar or side rail stays visible in editors; leaving an editor with unsaved changes asks first
- Honours the system's reduced-motion setting
- Desktop keyboard shortcuts: `Ctrl/Cmd + N` (Add sheet), `Ctrl/Cmd + 1..5` (the sections, in the sidebar's order), `Ctrl/Cmd + K` (search), `Esc` (back/close local popup)
- Update prompt via `upgrader`, version footer in Settings

## Localization

- `easy_localization` with `assets/translations/ar.json` + `en.json` (515 keys each), fallback locale Arabic
- Full RTL mirroring for Arabic, including PDFs
- IBM Plex Sans Arabic is bundled for both languages (`assets/fonts/`, Regular, Medium and SemiBold, under the SIL Open Font License)
- Language switch in Settings with confirm dialog, provider reload, and return-to-home

## Tech Stack

| Package | Purpose |
|---|---|
| `flutter`, `cupertino_icons` | CupertinoApp UI |
| `provider` | State management (Settings, Wallet, Project, Expenses, Income, Locale) |
| `easy_localization` | Arabic/English i18n |
| `sqflite`, `sqflite_common_ffi` | Local SQLite (+ desktop FFI) |
| `path_provider`, `path` | DB / docs / temp paths |
| `intl` | Date/number formatting (UI + PDF) |
| `fl_chart` | Expense pie chart, Money cash-flow chart |
| `local_auth` | Biometric app lock |
| `pdf`, `printing` | Invoice PDF generation/print |
| `uuid` | Entity IDs |
| `shared_preferences` | Settings/locale persistence |
| `flutter_animate` | Splash, mic, and list animations |
| `speech_to_text` | Voice task creation |
| `flutter_local_notifications`, `timezone` | Task reminders |
| `image_picker` | Project covers, task attachments |
| `file_picker`, `share_plus` | Backup save/import/share, PDF share |
| `upgrader` | Update prompt |
| `font_awesome_flutter` | Icons |

## Project Structure

```
lib/
  main.dart                  # Providers, EasyLocalization, AppShell (Firebase removed 2026-10-18)
  models/                    # project, project_task, project_member, payment_method,
                             # income, income_category, expense, expense_category
  providers/                 # settings, wallet, project, income, expenses, locale
  core/
    services/                # database_helper, backup, pdf, notification, currency, biometric
    utils/                   # currency_helper, speech_parser, app_layout, themes, tokens, …
    widgets/                 # app_lock_gate, restart_widget
  screens/
    splash/  shell/  home/
    projects/ (screens + widgets)  todos/
    money/  income/  expenses/  more/  settings/
  examples/                  # pdf_service usage examples
assets/
  fonts/ translations/ icons/ images/
docs/
  DOCUMENTATION_AR.md  LOCALIZATION_GUIDE.md  DESKTOP_UI_PERFORMANCE.md
  README_PDF_ENHANCEMENTS.md  google-play/  smart-planner-privacy/  productions.md
```

## Getting Started

Prerequisites: the Flutter version in `.fvmrc`, JDK 17 and the Android SDK for Android, Xcode for iOS and macOS.

All release workflows install the version in `.fvmrc`. When you change it, commit the matching `pubspec.lock`, because CI installs with `--enforce-lockfile`, and check that the Gradle, Android Gradle Plugin and Kotlin versions in `android/` still meet that Flutter version's minimums.

```bash
flutter pub get
flutter gen-l10n  # only if localization setup requires it
flutter run
```

Useful commands:

```bash
flutter analyze
flutter test
flutter build apk --release
flutter build ipa --release
flutter build web --release
```

### Release signing

Release builds read `android/key.properties`, which is not in git; without it they use the debug key. See [`docs/ANDROID_SIGNING.md`](./docs/ANDROID_SIGNING.md) for local setup and the GitHub secrets.

### Assistant helper
`agent_helper/` is a separate Dart program for macOS. Install it with
`./tool/install_agent_helper.sh` and test it with `cd agent_helper && dart test`.
See [docs/ASSISTANT.md](docs/ASSISTANT.md).

### Backup & PDF docs
- Production/store listing pack: [`docs/productions.md`](./docs/productions.md), [`docs/google-play/`](./docs/google-play/)
- PDF enhancements: [`docs/README_PDF_ENHANCEMENTS.md`](./docs/README_PDF_ENHANCEMENTS.md)
- Privacy policy source: [`docs/smart-planner-privacy/`](./docs/smart-planner-privacy/)
- Localization guide: [`docs/LOCALIZATION_GUIDE.md`](./docs/LOCALIZATION_GUIDE.md)

## Getting Started (Flutter default)

A few resources if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
