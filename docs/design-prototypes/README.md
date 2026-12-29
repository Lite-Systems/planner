# Smart Planner design prototype

A clickable prototype of the Smart Planner look. The Flutter app is built from it; `lib/core/utils/app_colors.dart` and `app_tokens.dart` hold the app's own values. Where the two differ, the app is right.

## Open it

Double-click `index.html`. The strip at the top switches desktop or phone, English or Arabic, and light or dark. Narrow the window to see the tablet and phone layouts.

The font loads from Google Fonts, so the first visit needs a connection. Without one, the system font is used.

A link can open one state directly, for example `index.html?screen=money&lang=ar&dark=1&device=phone`. Screens: `today`, `tasks`, `projects`, `project`, `money`, `more`. Add `view=board` or `view=calendar` for Tasks.

All projects, people and amounts are invented. Changes are kept until the page reloads.

## Design rules

- **Time and money on one scale.** The running task is the one bold element. Its ruler shows hours above and earnings below. Everything around it stays quiet.
- **Ink teal leads.** It marks the main action, the current place and the meter. Sky blue means a timer is running, and is also the focus ring. Red means overdue, green means money received.
- **A project keeps its colour and icon** in lists, the calendar and its cover. The icon and name are always there too, so colour is never the only sign.
- **Size and space give order.** Panels are used only where they hold one thing together.
- **One typeface**, IBM Plex Sans Arabic, for both languages. Its equal-width digits keep clocks and amounts steady.

## Files

| File | Holds |
|---|---|
| `styles.css` | Colour, type and spacing tokens first, then the components |
| `data.js` | Labels in both languages and the sample data, with field names from `lib/models/` |
| `app.js` | Screens and interactions |

Token names follow `lib/core/utils/app_colors.dart` and `app_tokens.dart`. Layouts change at 600 and 1024px, as in `app_layout.dart`.

## Where the app differs

- Projects are Active, Archived or All; the app has no "completed" state.
- On phones, forms fill the page. On wider windows they open as a panel, as here.
- Several timers can run at once. The latest is the large meter and the others are rows under it.
- The app also has what the prototype leaves out: weekly report, month and category filters, sorting, multi-select, attachments, photo covers, app lock and sync.

## Not included

Voice entry is a picture of the idea, not real speech recognition. Sign-in, backup, printing and sharing only show a message. Lock, reminder and module switches move but change nothing.
