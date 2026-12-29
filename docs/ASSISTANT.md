# Assistant

The assistant lets AI agents you already use work on your planner: a morning
brief, the status of a project with its GitHub activity, or any question.
It runs on macOS. Other devices show the results.

## Set it up

1. Sign in to at least one agent in Terminal: `claude`, `cursor-agent`,
   `codex` or `opencode`. For GitHub, run `gh auth login`.
2. In Planner AI on the same Mac, open **More → Assistant** and press
   **Turn on**, then **Run in Terminal**. macOS asks once whether Planner AI
   may control Terminal. The installer needs Dart, which comes with Flutter.
3. Enter the code that Terminal shows. **Show a new code** gives another one.

You can also run the installer yourself, in this folder:

```bash
./tool/install_agent_helper.sh
```

Run it again to update the helper. `--pair` shows a new code, and `--uninstall`
removes the helper and all its data.

## Use it

- **Ask** a question, or choose **Brief me now** or **Project status**. The
  project page has the same status button.
- **GitHub repositories** are part of the project form, as `owner/name`.
- **Schedules** run on chosen days. The morning brief uses the days and time in
  Settings and starts 15 minutes earlier.
- **Today** shows the latest results under the task meter.
- **Notifications** for results are turned on or off, all together or by
  kind, in the assistant's settings. Results are saved either way.
- **Suggestions** are new tasks and notes. Nothing is saved until you add it.
  The assistant cannot change, finish, delete or pay anything.

## Limits

- The Mac must be awake. A run missed during sleep starts on wake, up to 4 hours
  late. The planner can stay closed; results are saved when it opens.
- Each run uses the normal allowance of your agent plan.
- One run at a time, 5 minutes at most. The newest 30 results are kept.
- Schedules sync with the account, so two Macs that both have the assistant on
  both run them.

## How it works

```
Planner AI (Mac)     <-- 127.0.0.1:47615 -->  helper  -->  claude / cursor-agent / codex / opencode
      |                                          '------>  gh (reads GitHub)
      '-- account sync --> results on other devices
```

The app is sandboxed and cannot start other programs, so `agent_helper/` does.
The app carries the installer and the helper's source, and asks Terminal to run
them with an Apple event. That needs the `apple-events` exception for Terminal
in `macos/Runner/*.entitlements`; `TerminalChannel.swift` only ever sends the
two scripts it lists.

After each change the app sends it a fresh copy of the planner, which is how
schedules work while the app is closed.

| Part | Where |
|---|---|
| Copy of the planner, and what is left out | `lib/core/utils/agent_snapshot.dart` |
| Connection, results, suggestions | `lib/providers/agent_provider.dart` |
| Pages | `lib/screens/assistant/` |
| Requests to the agents | `agent_helper/lib/src/prompts.dart` |
| One class per agent | `agent_helper/lib/src/agents.dart` |

Results (`agentRun:<id>`), schedules (`agentSchedule:<id>`) and repositories
(`projectRepo:<project id>`) are rows in `account_settings`. Older versions of
the app can sync those; a new database column would stop them.

## Privacy and safety

- Off until you turn it on, for each account separately.
- **Sent to the agent's provider:** projects, client and member names, tasks,
  notes, wallet names and balances, and 90 days of income and expenses.
- **Never sent:** card numbers, members' phones and emails, images, attachments
  and file paths. The snapshot names every field it sends, so a new field stays
  out until someone adds it. The text you write yourself is sent as it is.
- The helper listens on this Mac only and needs the paired token. The app keeps
  its token in the Keychain.
- The copy is readable by your macOS user only. Turning the assistant off, or
  opening an account where it is off, deletes it.
- Task names, notes and GitHub titles can contain text by other people. The
  built-in agents therefore run with their tools off, in an empty folder. The
  helper reads GitHub itself, with read requests only.
- Only links to `https://github.com/` can be opened from a result.

## Another agent

Add it to
`~/Library/Application Support/SmartPlannerHelper/agents.json`:

```json
[{"id": "mine", "name": "My agent", "command": ["my-agent", "--print"]}]
```

The request arrives on standard input, and the answer is read from standard
output. Planner AI cannot switch off the tools of such an agent, so it may
read files or use the web. The app says so next to its name.

## Tests

```bash
(cd agent_helper && dart test)
```

```bash
flutter test test/assistant_provider_test.dart test/assistant_screens_test.dart
```
