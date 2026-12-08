# Simple Pomo

A native macOS Pomodoro timer with tasks, categories and rich reports — inspired by [pomofocus.io](https://pomofocus.io), built with **SwiftUI** and **Swift Charts**.

## Features

- **Native macOS app** — pure SwiftUI/AppKit. No Electron, no web view, no Python.
- **Three phases** with auto-cycling — Pomodoro / Short Break / Long Break.
  Long break triggers automatically every N pomodoros (configurable).
- **Tasks** with categories, estimated vs. completed pomodoros, notes, and
  "set as active" selection. Quick-task list on the focus screen.
- **Categories** are first-class — assign per task, filter the task list,
  and drive the reporting breakdown.
- **Weekly plan capacity** — planned focus time (estimate × timer) per week for the
  active area and Work + Personal combined, with a live preview while adding a task.
  Optional weekly focus targets (Settings) show how much still fits or how far over you are.
- **Multi-day plans on chosen days** — pick a span, then tap days to skip (e.g. Mon/Wed/Fri).
  Each day can be marked *done for the day* even if pomodoros remain; all days done counts as done.
- **Reports** with Swift Charts:
  - Toggle between **Day / Week / Month / Quarter**.
  - Stacked bar chart of focus minutes by category over time.
  - Donut chart of category share, and top-task ranking.
  - Recent sessions list.
- **Local storage** — a single JSON file under
  `~/Library/Application Support/SimplePomo/store.json`. No accounts, no cloud,
  no telemetry.
- **Sounds + notifications** — system sound (Glass/Ping/Tink/Pop/Hero/Funk/Submarine)
  on phase end plus a macOS user notification banner.
- **Keyboard shortcuts** — `Space` start/pause, `⌘R` reset, `⌘K` skip, `⌘N` new task.
- **Native settings** via standard `⌘,` Settings window (Timer/Categories/Data/About).

## Phone web app (PWA)

The same app is available as an installable web app, served from `docs/` by GitHub Pages:
**https://venkatacrc.github.io/simple_pomo/**

- Open it on your phone, then **Add to Home Screen** (iOS Safari: Share ▸ Add to Home Screen; Android Chrome: ⋮ ▸ Install app).
- Same features: timer + presets, Work/Personal areas, tasks with append-only notes, weekly/daily plan
  (Upcoming / Done / Partial / Missed), reports on Walmart fiscal quarters, and the "Present" year clock.
- Data lives on the device (`localStorage`). Use **Settings ▸ Export / Import JSON** to move data between
  the Mac app's `store.json` and the phone (same format; import can merge or replace).
- Phones suspend background pages, so the timer keeps the screen awake while running and catches up when
  you return. Keep the app in the foreground for alerts.
- No build step: plain ES modules. To try locally: `python3 -m http.server -d docs 8000`.
- Pages setting: **Settings ▸ Pages ▸ Deploy from a branch ▸ `main` / `/docs`** (a root `index.html` also redirects to `docs/` if you chose `/ (root)`).

## Requirements

- macOS 14 (Sonoma) or later
- Xcode 15+ or the Swift 5.9+ command-line toolchain (already installed if you have Xcode)

## Build & run

### Quick: build a real `.app` bundle

```bash
./build_app.sh release
open build/SimplePomo.app
```

`build_app.sh` produces a double-clickable `build/SimplePomo.app` with `Info.plist`,
a generated `AppIcon.icns`, and proper Dock activation.

To install it like any other Mac app:

```bash
cp -R build/SimplePomo.app /Applications/
open /Applications/SimplePomo.app
```

### Dev loop — run via SwiftPM

```bash
swift run
```

This is the fastest iteration path (debug build, opens the window directly).

If you only have the Command Line Tools (no Xcode.app), the newest SDK can't
expand SwiftUI's macros. Build against the macOS 26 SDK with the native build
system instead (`build_app.sh` does this automatically):

```bash
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk swift run --build-system native
```

### Open in Xcode

```bash
open Package.swift
```

> **Note for zsh users:** interactive zsh does not treat `#` as a comment character
> by default, so don't paste shell commands with trailing `# ...` annotations into
> your terminal — they'll be passed as extra arguments. Either run
> `setopt interactive_comments` first, or just paste the commands without the
> trailing comments.

## Project structure

```
simple_pomo/
├── Package.swift                    SwiftPM manifest (macOS 14+, executable target)
├── build_app.sh                     Wraps SwiftPM build into a .app with icon + Info.plist
├── Sources/SimplePomo/
│   ├── App.swift                    @main, NSApplicationDelegate, Settings scene
│   ├── ContentView.swift            App shell, tab switching, themed header
│   ├── FocusView.swift              Timer card, phase tabs, controls, active-task panel
│   ├── TaskListView.swift           Task CRUD + editor sheet, category filtering
│   ├── ReportsView.swift            Day/Week/Month/Quarter charts (Swift Charts)
│   ├── SettingsView.swift           ⌘, Settings: timer, categories, data, about
│   ├── PomodoroTimer.swift          Timer engine, auto-cycle, session recording, sound
│   ├── DataStore.swift              JSON persistence in ~/Library/Application Support
│   └── Models.swift                 PomoTask, PomoSession, AppSettings, Phase, StoreData
```

## Design notes

- **Color system**: each phase has its own tint — tomato (focus), teal (short break),
  ocean blue (long break). The window background fades to the active phase's accent
  with a soft gradient.
- **Glass UI**: light translucent cards on a dark background give the app a calm,
  focus-friendly feel without distraction.
- **Single source of truth**: `DataStore` is an `ObservableObject` injected via
  `@EnvironmentObject`. Writes are debounced to disk; phase-completion events
  save immediately so you never lose a finished pomodoro.
- **Session model**: only *focus* sessions are recorded (breaks aren't reported on),
  matching how productivity is actually measured. Skipped focus sessions are
  recorded only if at least 60s of work elapsed.
- **Quarter math**: quarters are computed locally with `Calendar` from
  `month` (Q1 = Jan–Mar, Q2 = Apr–Jun, ...) so the user's region/first-weekday
  setting is respected.

## Data file

The full app state lives in:

```
~/Library/Application Support/SimplePomo/store.json
```

You can back it up, sync it (e.g. via iCloud Drive symlink), or wipe it from
**Settings → Data**. Reveal it in Finder from the same panel.

## License

MIT — do whatever you want with it.
