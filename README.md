# Spentr

Group project for **SWE 463 — Mobile Application Development**, **Group 02**.

A Flutter app for Android and iOS with an ASP.NET Core and SQL Server back-end.

Spentr is a time and earnings diary for freelancers and part-time programmers. One tap records a shift, and the app turns the hours into money at the user's own hourly rate, tagged by client or project. Shifts are written to the phone first, so nothing depends on a connection, and they sync to the API when the phone is online.

## Team

The group has three members for Phase 3.

| Name | Student ID | Phase 3 responsibility | GitHub |
|------|------------|------------------------|--------|
| Abdulrazaq Musaab Ahmad | 202267720 | **1 — Data storage and shift records (E2):** Dart models, SQLite repository, `ShiftProvider`, manual entry, shift details, edit and delete, input validation | `amussab` |
| Osama Ahmed Alghamdi | 202172210 | **2 — App foundation and earnings (E3):** Material 3 theme, Provider setup, screens and navigation, hourly rate and currency settings, earnings calculations, timer screen | `1OSDD` |
| Moath Haimour | 202182130 | **3 — History, dashboard and integration (E4, E5):** History search, filters and sorting, dashboard connected to saved records, integration, tests and submission evidence | `MoathEssa` |

## Status

**Phase 4 — Final Application, in progress.** Phase 3 is tagged `phase-3`. The Phase 4 work split is in [docs/phase4/TASKS.md](docs/phase4/TASKS.md).

| # | Essential feature | Status |
|---|---|---|
| E1 | Shift timer with notification | **Implemented** — the open shift survives closing the app, killing it and rebooting; ongoing notification with Pause / Continue / Open timer |
| E2 | Shift log and manual entry | **Implemented** |
| E3 | Earnings (hourly rate and currency) | **Implemented** |
| E4 | Dashboard and month calendar | **Implemented** |
| E5 | History with search and filter | **Implemented** |
| E6 | Account and cloud sync | **Implemented** — ASP.NET Core Web API with SQL Server, JWT accounts, offline-first sync of shifts and the hourly rate |

**6 of 6 essential features implemented.** Optional features O1 (Statistics) and O2 (Export, import, app lock) are reachable placeholders.

Project layout:

- `app/` — Flutter client.
- `backend/` — ASP.NET Core Web API and its tests ([setup guide](backend/README.md)).
- `Spentr-Preview.html` — standalone HTML interface prototype.
- `docs/phase2/` — [Phase 2 technical design](docs/phase2/Group02_Phase2_Technical_Design.md) and starter-app screenshots.
- `docs/phase3/screenshots/` — screenshots of the Phase 3 prototype running on an Android 15 phone.
- `docs/phase4/` — Phase 4 task split, [E1 test evidence](docs/phase4/E1_TEST_EVIDENCE.md) and screenshots of accounts and sync (`e6_*`) and the timer (`e1_*`).

## Run it

The Web API is hosted on Azure at **https://spentr-api-e982fd.azurewebsites.net** (health check: [`/api/health`](https://spentr-api-e982fd.azurewebsites.net/api/health)), and the app uses it by default, so nothing else needs to be installed or configured.

**Option A — install the APK** (`app-release.apk`, Android 5.0+), open Spentr and create an account.

**Option B — run from source.** Requirements: Flutter SDK with Dart 3.6 or newer (developed with Flutter 3.27.3 and 3.47.9) and an Android device or emulator.

```bash
cd app
flutter pub get
flutter run                       # uses the hosted API
flutter build apk --release       # build/app/outputs/flutter-apk/app-release.apk
```

The Android build uses Gradle 8.14.3, Android Gradle Plugin 8.11.1 and Kotlin 2.2.20, because Flutter 3.47.9 refuses older versions. This build has been checked with Flutter 3.47.9 only, not yet with 3.27.3. An APK built with 3.47.9 needs Android 7.0 or newer.

The hosted API runs on Azure's free tier, which sleeps when idle: the first request after a quiet period can take 20–40 seconds while it wakes up (the app waits up to 45 seconds). Open the health-check link once before a demo.

**Option C — run your own API locally** (needs .NET 10 SDK and SQL Server; full guide in [backend/README.md](backend/README.md)):

```bash
cd backend/Spentr.Api
dotnet user-secrets set "Jwt:Key" "<any random text of at least 32 characters>"
dotnet run --launch-profile http        # http://localhost:5080/api/health -> {"status":"ok"}
adb reverse tcp:5080 tcp:5080
cd ../../app && flutter run --dart-define=SPENTR_API_URL=http://127.0.0.1:5080
```

No sample data is needed. On first launch:

1. Tap **New to Spentr? Create an account**, enter an email and a password of at least 8 characters (twice), and tap **Create account**. The account is created on the server.
2. Enter an hourly rate, for example `75`, choose a currency and tap **Start using Spentr**.
3. Add shifts from **History → Add manual shift**, or tap a day on the Home calendar and choose **Add a shift for this day**.

Checks before submission:

```bash
cd app && flutter analyze && flutter test      # no issues; 83 tests pass
cd backend && dotnet test                       # 13 API tests pass
```

Timer tests only: `cd app && flutter test test/session_feature_test.dart` (25 tests). To check the timer by hand on Android: start a shift, allow notifications, swipe the app away, tap **Pause** in the notification and reopen Spentr. Home shows **Resume shift** with the paused time.

## Phase 3 Features

**Shift records (E2).** Manual entry with start and end date and time, client / project tags, a note and reference links. Shift details, editing and confirmed deletion (a soft delete, kept for sync). The form rejects an end time before the start time and any link that is not a full `http`/`https` URL, and keeps the input when saving fails.

**Earnings (E3).** First-run rate setup and *Settings → Hourly rate & currency*. The rate must be a positive number with at most two decimals. Money is never stored: every screen computes it from the worked duration and the current rate, so changing the rate updates every shift and total at once. Settings survive restarts.

**Dashboard (E4).** This month's earnings and hours; today, this week (Monday start) and all time in hours and money; *Start shift*; a month calendar where worked days are highlighted with that day's earnings (or hours before a rate is set), with previous / next month; and the five most recent shifts with *View all*. Tapping a day opens the **Day details** sheet with that day's total and shifts and *Add a shift for this day*, which opens the form on that date.

**History (E5).** All saved shifts, grouped by month when sorted by date, with a summary of the listed shifts (count, hours, money).
- **Search** — case-insensitive text search over notes.
- **Filter sheet** — date range (inclusive, by the day the shift started) and client / project tags (a shift matches if it has any selected tag).
- **Sort** — newest first, oldest first, longest duration, highest earnings.
- Active filters appear as chips that can be removed one by one; the filter button shows how many are active.
- **No results** — *No shifts match* with *Clear search & filters*.

**Accounts and cloud sync (E6).** Sign in and Create account call the Web API; the password is hashed on the server and the app keeps the JWT in secure storage, so the user stays signed in. Wrong password, an email already in use, no connection and too many attempts each show a clear message. Every change is saved on the phone first and then synced: the app pushes the hourly rate and every changed shift, and pulls changes made on other devices. The newer change wins, deletions sync too, and sync runs after sign-in, after each change, when the connection returns, on pull-to-refresh and from *Sync now* in Settings. Offline, Home shows *Offline · N changes waiting*; a failed sync shows *Retry*. Signing in on a new phone, or after reinstalling, brings back all shifts and the rate. Signing out warns about changes that have not synced yet.

**Timer (E1, completed in Phase 4).** *Start shift* opens the timer with live earnings; pause and continue; *Finish shift* saves the worked time (pauses excluded) as a shift, opens its Shift details and syncs it; *Cancel shift* discards it.
- **Restart recovery** — a running or paused shift survives closing the app, killing it and rebooting. Home shows *Resume shift · 01:23:45* while a shift is open, and there is never more than one.
- **Details** — client, project and note can be filled in while the shift runs and are copied into the saved shift.
- **Notification (Android)** — shows the running time with *Pause* / *Continue* and *Open timer*, and works when the app is not running.
- **Permission** — Android 13+ asks once, when the first shift starts. If it is denied, the timer shows *Notifications are off* and keeps working.

**Runtime states.** A spinner while saved shifts load; empty states on Home and History; an error message with *Retry* when the database cannot be read; *Saving…* and *Shift saved on this device* feedback; validation messages on every form.

### Working end-to-end flow

*History → Add manual shift → enter tags and a note → Save shift* → the shift is written to SQLite → History, the Home totals, the calendar day and the Day details sheet all update at once through `ShiftProvider` → close and reopen the app and the shift and rate are still there.

## State and Data

**State management: Provider** (`ChangeNotifier`), as approved in Phase 2.

| Shared state | Owner | Used by |
|---|---|---|
| Signed-in account and token, sign-in errors | `AuthProvider` | Sign in, Settings, app start |
| Saved shifts, loading / saving / error state, CRUD | `ShiftProvider` | Home, Day details, History, Shift details, Manual entry |
| Hourly rate, currency, theme, last sync time | `SettingsProvider` | Rate setup, Settings, Home, History, Shift details, Manual entry, Timer |
| Sync status, changes waiting, sync errors | `SyncProvider` | Home banner, Settings, pull-to-refresh |
| Open shift, its details, notification state | `SessionProvider` | Home, Timer |

Screen-only state uses `setState`: History's search text, filter and sort; the calendar month on Home; form fields; the selected tab. Search, filtering and sorting are plain Dart (`core/shift_query.dart`) and the dashboard totals come from `core/dashboard_summary.dart` and `core/period_earnings.dart`, so they are unit-tested without the UI.

**Data sources.**

| Data | Storage | Notes |
|---|---|---|
| Shifts on the phone | SQLite (`sqflite`), table `shifts`, through the `ShiftRepository` interface (`SqliteShiftRepository`) | Offline-first; per account; soft delete; tests use an in-memory fake |
| Settings on the phone | `shared_preferences` through `SettingsStore` | Survives restarts |
| Open shift on the phone | `shared_preferences` through `SessionStore`, one JSON entry per account | Written on every change; removed by *Finish* and *Cancel*; kept through sign-out |
| Session token | `flutter_secure_storage` (Android Keystore) | Stays signed in |
| Accounts, shifts and rate | ASP.NET Core Web API → SQL Server (EF Core) | Shared by all the user's devices |

**How the timer keeps time (E1).** The app stores timestamps, not a counter: worked time = time saved at each pause + (now − start of the current stretch). The one-second ticker only redraws the screen, and Android itself draws the running time in the notification, so no background service is needed. *Pause* and *Continue* in the notification run in a separate Dart isolate: it updates the stored shift and tells the app, if it is open, to read it again. *Finish* saves the shift first and clears the open one second. Both share one id, so if the app dies in between, the leftover is recognised and removed instead of being saved twice.

Shifts saved before accounts existed (Phase 3, user `local-demo`) are taken over by the first account that signs in on the phone.

## Project Structure

```
app/lib/
  main.dart                 loads saved settings, then starts the app
  app.dart                  MultiProvider, MaterialApp, light and dark theme, routes
  core/
    routes.dart             named routes for every screen
    theme/                  colours and Material 3 theme from the Figma design system
    money.dart              currencies, rate validation, money formatting
    period_earnings.dart    today / week / month / all-time earnings
    dashboard_summary.dart  period hours, per-day totals for the calendar
    shift_query.dart        History search, filters and sorting
    date_labels.dart, shift_formatters.dart
  data/
    models/                 Shift, ActiveSession, AppSettings, User, SyncStatus
    repositories/           ShiftRepository interface
    local/                  SQLite shift repository, settings store, sync cursor, open shift
    remote/                 SpentrApi interface, HTTP client, secure token store
    services/               timer notification
  state/                    AuthProvider, ShiftProvider, SettingsProvider, SyncProvider, SessionProvider
  ui/
    screens/                one file per screen or bottom sheet
    widgets/                shift tile, empty state, hourly rate form, confirm dialog, placeholder view
app/test/                   83 unit and widget tests, with in-memory storage and a fake server
backend/Spentr.Api/         ASP.NET Core Web API: controllers, EF Core model and migrations, JWT
backend/Spentr.Api.Tests/   13 API integration tests (in-memory SQLite)
```

## Packages

| Package | Purpose | Licence |
|---------|---------|---------|
| `provider` | Shared state (`ShiftProvider`, `SettingsProvider`) | MIT |
| `sqflite` | Local SQLite database for shifts | BSD-2-Clause |
| `path` | Builds the database file path | BSD-3-Clause |
| `shared_preferences` | Hourly rate, currency, other settings and the open shift | BSD-3-Clause |
| `http` | Calls to the Spentr Web API | BSD-3-Clause |
| `flutter_secure_storage` | Keeps the session token in the Android Keystore | BSD-3-Clause |
| `connectivity_plus` | Syncs as soon as the connection returns | BSD-3-Clause |
| `flutter_local_notifications` | Ongoing timer notification on Android | BSD-3-Clause |
| `desugar_jdk_libs` (Android build) | Java library support required by `flutter_local_notifications` | GPL-2.0 with Classpath Exception |
| API: `Microsoft.EntityFrameworkCore.SqlServer`, `Microsoft.AspNetCore.Authentication.JwtBearer` | SQL Server access with migrations; JWT sign-in | MIT |
| `cupertino_icons` | iOS-style icon font from the Flutter template | MIT |
| `flutter_lints` (dev) | Lint rules used by `flutter analyze` | BSD-3-Clause |

Resolved versions are in `app/pubspec.lock`. The minimum versions are set so the project resolves on Flutter 3.27 as well as newer SDKs.

## Known Issues and Phase 4 Work

- **Timer (E1):** after a reboot the notification returns when Spentr is next opened; the time itself is kept. Changing the phone's clock changes the elapsed time. An open shift keeps counting while signed out, and stays on the phone where it was started until it is finished. The notification is Android only.
- **Timer (E1), not tested:** a physical phone, Android 12 or older, and iOS. The device checks ran on an Android 17 emulator.
- **Optional features:** Statistics (O1), Export / Import and App lock (O2) are placeholder screens.
- A shift that crosses midnight is counted on the day it started, on the calendar and in the totals.
- Search looks in notes only; client / project tags are found with the tag filter.

## UI Design and Prototype

### Figma

[View the Spentr design in Figma](https://www.figma.com/design/gjchVuZul3TXw3rcZkFjQG/Untitled?node-id=0-1)

The design covers sign-in and registration, the dashboard and calendar, shift timer controls, history, manual entry, shift details, and settings. It also includes relevant loading, empty, validation, success, and offline/error states, plus dark-theme examples.

Statistics, export/import, and biometric lock are shown as **optional features**, consistent with the Phase 1 proposal.

### HTML Prototype

The standalone prototype is available at the repository root:

[Download the HTML prototype](./Spentr-Preview.html)

To view it, download `Spentr-Preview.html` and open it in a modern web browser. No installation, server, or internet connection is required after downloading.

Click through the screens or use the sidebar to inspect individual designs and interface states. Select **Restart flow** to begin at Sign In.

The prototype uses illustrative data and prepared screen transitions. Authentication, timer tracking, cloud sync, notifications, biometrics, and file export/import are simulated for design review.

## AI Use

As required by the course policy, we disclose the following assistance:

- **Anthropic Claude** helped draft and format the Phase 1 proposal, provided small code and debugging suggestions, generated the Phase 2 Flutter starter project (placeholder screens, routes, theme and model classes), and drafted the Phase 2 technical design sections (widget plan, data model and state management plan). In Phase 3 (Claude Code) it assisted Moath's part: the History search, filter and sort logic and screens, the dashboard and Day details sheet, the Sign in form and saving a shift on timer Finish, their tests, the dependency and Android build fixes, this README, and checking the app on an Android phone.
- **ChatGPT** helped extract the Phase 1 design context, generate initial interface designs, create the HTML prototype and Figma import script, and draft README updates.
- **Cursor Grok** assisted the Phase 3 app foundation, hourly-rate persistence, earnings calculation, and timer earnings display.

The group is responsible for reviewing and revising AI-assisted material, ensuring its use follows the course policy, and accurately recording each member's actual contribution. Each member is responsible for understanding and explaining the work they submit.
