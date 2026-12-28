# Three directions for Smart Planner

Everything inside the screens works: tick a task, run the timer, add an item, open a project. All three share the same sample data, so a change in one shows in the others.

## A. Focus

One thing at a time, with the timer up front

الاثنين، 28 ديسمبر

#### شاشة تأكيد الموعد

تعمل عليه الآن، تطبيق حجز عيادة

1:24:36

#### متأخر 1

#### اليوم 3

Projects, clients and amounts are invented. The sample day is fixed at 13:20 so the timeline always has something to show.

## What holds the current design back

From the source code and the saved screenshots, not from measured frame times. The tokens, light and dark themes, Arabic layout and morning brief logic are solid and stay.

### Everyday use

Status after **Direction B** implementation (2026-12-28). Automated checks:
`today_screen_test.dart` and `home_dashboard_test.dart` at 320–1440px, EN/AR,
and up to 2.0 text scale (`expect(tester.takeException(), isNull)`).

| Concern | Status |
| --- | --- |
| Today’s work buried | **Done** — Today timeline + now card; money moved to Money tab. |
| Navigation thumb reach | **Done** — bottom bar / side rail + center Add. |
| White on orange | **Done** — `AppColors.onPrimary` on timer/now UI. |
| Bold text faked | **Done** — bundled Almarai Bold (`app_font_test`). |
| Everything asks for attention | **Partial** — Today/shell flattened; Projects detail voice row still accent-tinted. |
| Text gets cut off | **Done (automated)** — ellipsis + clamped nav text scale; long-title regression tests. |

- **Today’s work is buried**  
  On a phone, greeting, exchange rates and four money cards fill the first screen. Running timers come second to last.
- **Navigation is out of thumb reach**  
  Six modules sit at the top with 10px labels, and inner pages stack a second header below.
- **White on orange is hard to read**  
  Contrast is 2.8:1 and the minimum is 4.5:1. Near-black on the same orange passes, so all three directions use it.
- **Bold text is faked**  
  Only Almarai Regular ships with the app. Bundling the real Bold sharpens every heading and amount.
- **Everything asks for attention**  
  Gradients, tinted borders, shadows and five accents give each card the same weight.
- **Text gets cut off**  
  Module labels, project totals and the voice button all end in “…” on phones.

### Speed

Status after **Direction B** implementation (2026-12-28). Profile numbers:
`flutter run --profile -d macos -t tool/frame_bench.dart` on 1512×825 (3 rounds,
sample data: 20 projects × 15 tasks).

| Concern | Status |
| --- | --- |
| Home builds everything at once | **Done (Today)** — `CustomScrollView` + sliver builders; minute “now” via `ValueListenableBuilder`. |
| One task change refreshes every project card | **Done** — [`ProjectCard`](../../lib/screens/projects/widgets/project_card.dart) selects `projectRevision(id)` only. |
| Changing module throws the page away | **Done** — [`KeptPages`](../../lib/core/widgets/kept_pages.dart) in the shell and Money tabs. |
| Measure in the real app | **Done** — see [`docs/DESKTOP_UI_PERFORMANCE.md`](../DESKTOP_UI_PERFORMANCE.md) “Today redesign bench”. |

- **Home builds everything at once**  
  All sections sit in one column, so parts far below the screen are built and laid out before you scroll.
- **One task change refreshes every project card**  
  Each card listens to all project data and counts its tasks again.
- **Changing module throws the page away**  
  It is rebuilt on return, and the search and filters you set are lost.
- **What the new design changes**  
  Fewer items on screen, flat colour, lists that build as you scroll, and pages that stay alive. The gain must be measured in the real app.

## Pick A unless your day is ruled by meetings or long lists

You can also mix them. A on phones with C on desktop is a sensible pair, at the cost of building two layouts.

| Direction | Best for | Trade-off | Rendering load | Work to build |
| --- | --- | --- | --- | --- |
| A. Focus | Knowing what to do now, and tracking time on it | Fewer tasks visible at once | Lowest expected | Smallest |
| B. Day line | Days shaped by meetings and deadlines | Looks sparse on days without meetings, as tasks have no hour | Low to medium | Medium, with a new timeline |
| C. Workbench | Many tasks, mostly on macOS or Windows | Denser, so slower to learn on a phone | Medium, more rows on screen | Largest, with quick find and a details pane |