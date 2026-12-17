# Spentr

**SWE 463 — Mobile Application Development · Group 02 · Final application (Phase 4)**

Spentr is a time and earnings diary for freelancers and part-time programmers. Freelancers often lose
track of the hours they work for each client and only find out at the end of the month what their time
was worth. Spentr records a shift with one tap (or by hand), turns the hours into money at the user's own
hourly rate, tags each shift by client or project, and lets the user search their history. Shifts are
saved on the phone first, so the app works offline, and they sync to the user's account in the cloud, so
nothing is lost when the phone changes.

- **App:** Flutter (Material 3, Provider), Android.
- **Back-end:** ASP.NET Core Web API (.NET 10) with SQL Server, hosted on Azure.
- **API:** <https://spentr-api-e982fd.azurewebsites.net> ([health check](https://spentr-api-e982fd.azurewebsites.net/api/health))

## Team

| Name | Student ID | Phase 4 part | GitHub |
|---|---|---|---|
| Moath Haimour | 202182130 | Part 1 — Accounts and cloud sync (E6), Web API, Azure hosting, final integration | `MoathEssa` |
| Osama Ahmed Alghamdi | 202172210 | Part 2 — Timer completion (E1) | `1OSDD`, `OS7777` |
| Abdulrazaq Musaab Ahmad | 202267720 | Part 3 — UI quality, responsiveness, optional-feature status, tests | `amussab`, `amussab1` |

Earlier phases: Abdulrazaq built shift records (E2), Osama the app foundation and earnings (E3), and Moath
History, the dashboard and integration (E4, E5). The full split is in
[docs/phase4/TASKS.md](docs/phase4/TASKS.md); evidence is under [Contributions](#contributions).

## Features

| # | Essential feature | Status |
|---|---|---|
| E1 | Shift timer with notification | **Complete** — start, pause, continue, finish, cancel; the open shift survives closing the app, killing it and rebooting; ongoing Android notification with *Pause* / *Continue* / *Open timer*; works when notification permission is denied |
| E2 | Shift log and manual entry | **Complete** — add, view, edit and delete shifts with start/end date-time (overnight shifts allowed), client/project tags, note and reference links; validation |
| E3 | Earnings | **Complete** — hourly rate and currency set once and changeable; every shift, day, week, month and all-time total converted to money; changing the rate updates every amount |
| E4 | Dashboard and month calendar | **Complete** — this month, today, this week and all time in hours and money; *Start shift* / *Resume shift*; calendar with each worked day's earnings; Day details sheet; recent shifts |
| E5 | History with search and filter | **Complete** — note search, date-range and client/project tag filters, sort by date, duration or earnings, removable filter chips, no-results state |
| E6 | Account and cloud sync | **Complete** — register and sign in (hashed passwords, JWT), stays signed in; offline-first sync of shifts and the rate with the Web API; newer change wins; deletions sync; restores everything on a new phone |

| # | Optional feature | Status |
|---|---|---|
| O1 | Statistics and charts | **Not completed** — the tab says so; no sample data is shown |
| O2 | Export / import and app lock | **Not completed** — the screens say so; no simulated export or unlock |

## Screenshots

From the release build on an Android 15 phone. More in
[docs/phase4/final/screens](docs/phase4/final/screens), at three screen sizes in
[docs/phase4/final/responsive](docs/phase4/final/responsive), and next to the Phase 2 design in
[DESIGN_COMPARISON.md](docs/phase4/final/DESIGN_COMPARISON.md).

| Sign in | Home | History (search + filter) | Timer |
|---|---|---|---|
| <img src="docs/phase4/final/screens/01_sign_in.png" width="180"> | <img src="docs/phase4/final/screens/13_home_data.png" width="180"> | <img src="docs/phase4/final/screens/17_filtered.png" width="180"> | <img src="docs/phase4/final/screens/27_timer_running.png" width="180"> |
| **Offline, change waiting** | **Shift details** | **Validation** | **Settings and sync** |
| <img src="docs/phase4/final/screens/21_offline_banner.png" width="180"> | <img src="docs/phase4/final/screens/10_shift_details.png" width="180"> | <img src="docs/phase4/final/screens/32_form_errors.png" width="180"> | <img src="docs/phase4/final/screens/19_settings.png" width="180"> |

## Run it

The app uses the hosted API by default, so **no configuration, API key or local server is needed**.

**Option A — install the APK.** Install `Spentr-1.0.0-release.apk` from the final submission package
(Android 7.0 or newer), open Spentr and create an account.

**Option B — run from source.** Needs Flutter **3.47.9** (Dart 3.13) or newer and an Android device or
emulator:

```bash
cd app
flutter pub get
flutter run                       # debug build against the hosted API
flutter build apk --release       # build/app/outputs/flutter-apk/app-release.apk
```

The hosted API runs on Azure's free tier, which sleeps when idle. The first request after a long pause
can take up to about a minute while it and the database wake up; the app waits up to 90 seconds and
shows *Waking up the server* meanwhile. Open the health-check link once before a demo.

**Option C — run your own API** (needs the .NET 10 SDK and SQL Server; full guide in
[backend/README.md](backend/README.md)). Nothing secret is committed: the JWT key is set on your machine.

```bash
cd backend/Spentr.Api
dotnet user-secrets set "Jwt:Key" "<any random text of at least 32 characters>"
dotnet run --launch-profile http        # http://localhost:5080/api/health -> {"status":"ok"}
adb reverse tcp:5080 tcp:5080
cd ../../app && flutter run --dart-define=SPENTR_API_URL=http://127.0.0.1:5080
```

## Testing

**Automated** — results of the final run are in
[docs/phase4/final/FINAL_TEST_EVIDENCE.md](docs/phase4/final/FINAL_TEST_EVIDENCE.md):

```bash
cd app && flutter analyze && flutter test      # no issues; 99 tests pass
cd backend && dotnet test                      # 13 API tests pass
```

**Manual main flow** (about 5 minutes; no sample data needed):

1. *New to Spentr? Create an account* → enter an email and a password of at least 8 characters twice →
   *Create account*. Try an invalid email or mismatched passwords first to see the validation.
2. Enter an hourly rate (e.g. `75`) → *Start using Spentr*.
3. *History → Add manual shift* → tags `Acme, Website`, a note → *Save shift*. It appears in History, in
   the Home totals and on the calendar day.
4. Home → *Start shift* → *Pause* / *Continue* → *Finish shift → Finish & save shift*.
5. History → search a word from a note; filter button → tag + *Longest duration* → *Apply*.
6. Settings → *Hourly rate & currency* → `100` → every amount is recalculated.
7. Turn off Wi-Fi and data → add a shift → Home shows *Offline · 1 change waiting* → turn them on → it
   syncs by itself.
8. Uninstall and reinstall (or clear the app's data) → sign in → all shifts and the rate come back.

The full manual table (25 rows, each with the observed result and a screenshot) is in
[FINAL_TEST_EVIDENCE.md](docs/phase4/final/FINAL_TEST_EVIDENCE.md).

## Architecture

**State management: Provider** (`ChangeNotifier`), as approved in Phase 2. One `MultiProvider` above
`MaterialApp` supplies five shared stores; screen-only state (form fields, search text, calendar month,
selected tab) uses `setState`.

| Shared state | Owner | Used by |
|---|---|---|
| Signed-in account, token, sign-in errors | `AuthProvider` | Sign in, Settings, app start |
| Saved shifts, loading / saving / error state, CRUD | `ShiftProvider` | Home, Day details, History, Shift details, form |
| Hourly rate, currency, theme, last sync time | `SettingsProvider` | Rate screens, Settings, Home, History, details, form, timer |
| Sync status, changes waiting, sync errors | `SyncProvider` | Home banner, Settings, pull-to-refresh |
| Open shift, its details, notification state | `SessionProvider` | Home, Timer, notification |

**Data and persistence.**

| Data | Storage | Notes |
|---|---|---|
| Shifts on the phone | SQLite (`sqflite`) behind the `ShiftRepository` interface | Offline-first, per account, soft delete |
| Settings and the open shift | `shared_preferences` | Survive restarts and reboots |
| Session token | `flutter_secure_storage` (Android Keystore) | User stays signed in |
| Accounts, shifts, rate | ASP.NET Core Web API → Azure SQL (EF Core migrations) | Shared by the user's devices |

**Sync.** Every change is written to SQLite first and marked unsynced. `SyncProvider` pushes the rate and
each unsynced shift (`PUT /api/shifts/{id}` with an id made on the phone, so a retry never duplicates),
then pulls everything the server stored after its last cursor. The newer change wins, deletions are soft
so they reach other devices, and sync runs after sign-in, after each change, when the connection
returns, on pull-to-refresh and from *Sync now*.

**Timer.** The app stores timestamps, not a counter: worked time = time saved at each pause + (now −
start of the current stretch). So a killed app or a reboot loses nothing, and Android draws the running
time in the notification without a background service.

**Server.** Passwords are hashed with ASP.NET Core Identity's `PasswordHasher` (PBKDF2); sign-in is
rate-limited; JWTs are signed with a key that exists only in Azure's app settings. On Azure the API
reaches SQL with its **managed identity**, so there is no database password anywhere.

```
app/lib/
  main.dart, app.dart        start-up, providers, theme, routes
  core/                      routes, theme, money, earnings and dashboard maths, History queries
  data/models/               Shift, ActiveSession, AppSettings, User, SyncStatus
  data/repositories/         ShiftRepository interface
  data/local/                SQLite repository, settings, sync cursor and open-shift stores
  data/remote/               SpentrApi interface, HTTP client, secure token store
  data/services/             timer notification
  state/                     AuthProvider, ShiftProvider, SettingsProvider, SyncProvider, SessionProvider
  ui/screens/, ui/widgets/   one file per screen or sheet; shared widgets
app/test/                    99 unit and widget tests (in-memory storage, fake server)
backend/Spentr.Api/          controllers, EF Core model and migrations, JWT
backend/Spentr.Api.Tests/    13 integration tests (in-memory SQLite)
```

## Packages

| Package | Why it is used | Licence |
|---|---|---|
| `provider` | Shared state | MIT |
| `sqflite`, `path` | Local SQLite database and its file path | BSD-2-Clause, BSD-3-Clause |
| `shared_preferences` | Settings and the open shift | BSD-3-Clause |
| `http` | Calls to the Web API | BSD-3-Clause |
| `flutter_secure_storage` | Session token in the Android Keystore | BSD-3-Clause |
| `connectivity_plus` | Syncs as soon as the connection returns | BSD-3-Clause |
| `flutter_local_notifications` | Ongoing timer notification with actions | BSD-3-Clause |
| `desugar_jdk_libs` (Android build) | Java APIs required by `flutter_local_notifications` | GPL-2.0 with Classpath Exception |
| `cupertino_icons`, `flutter_lints` (dev) | Template icon font; analyzer rules | MIT, BSD-3-Clause |
| API: `Microsoft.EntityFrameworkCore.SqlServer`, `Microsoft.AspNetCore.Authentication.JwtBearer` | SQL Server access with migrations; JWT sign-in | MIT |

Exact versions are in `app/pubspec.lock` and the backend `.csproj` files.

## Known limitations

- **Free hosting:** the API and database sleep when idle, so the first request after a long pause takes up
  to about a minute (the app explains this). The free database pauses until the next month if its
  monthly allowance is ever used up.
- **Tablets:** layouts work at 800 dp wide without overflow but simply stretch; there is no
  tablet-specific layout.
- **Timer:** the notification is Android only. After a reboot it returns when Spentr is next opened
  (the time is kept). Changing the phone's clock changes the elapsed time. Tapping *Pause* in the
  notification was verified on an Android 17 emulator; on the test phone the notification itself was
  verified.
- A shift that crosses midnight is counted on the day it started, on the calendar and in the totals.
- Search looks in notes only; client/project tags are found with the tag filter.
- Optional features O1 and O2 are not completed.

## Contributions

| Member | Main work | Evidence |
|---|---|---|
| Moath Haimour | Phase 4 Part 1: ASP.NET Core Web API, SQL Server/EF Core, JWT accounts, offline-first sync (`SyncProvider`, `AuthProvider`, API client), Azure hosting; Phase 3 History, dashboard and integration; final fixes, evidence and report | 13 Phase 4 commits from `1633586` to `c1b3c73`; final run `a7f9891` to `fbfedb0`; [backend/README.md](backend/README.md); `docs/phase4/screenshots/e6_*` |
| Osama Ahmed Alghamdi | Phase 4 Part 2: `SessionProvider`, open shift kept across restarts and reboots, Resume on Home, notification with actions, permission handling, 25 timer tests; Phase 3 rate and earnings | PR #2 (`a6e928c`); `92efe07`; [E1_TEST_EVIDENCE.md](docs/phase4/E1_TEST_EVIDENCE.md); `docs/phase4/screenshots/e1_*` |
| Abdulrazaq Musaab Ahmad | Phase 4 Part 3: layouts for small screens and large text, honest optional-feature screens, CRUD and responsive widget tests; Phase 3 SQLite repository and shift records | PR #3 (`97a8887`, `2f8fb8a`, `990744b`); PR #1 (`43bfffb`, `e05aa4a`, `206a594`); `docs/phase4/PART3_*` |

## Sources, licences and AI use

- **Design:** our own Phase 2 Figma design and HTML prototype ([Figma](https://www.figma.com/design/gjchVuZul3TXw3rcZkFjQG/Untitled?node-id=0-1),
  [`Spentr-Preview.html`](Spentr-Preview.html)). Icons are Flutter's built-in Material Icons (Apache-2.0); the launcher icon is Flutter's default template icon (BSD-3-Clause).
  No external images, fonts or datasets are used; all test data was typed in during testing.
- **Packages:** listed above with their licences.
- **AI assistance** (as required by the course policy):
  - *Anthropic Claude* (Claude Code): the Phase 1 proposal draft, the Phase 2 starter project and design
    sections; in Phase 3 Moath's History, dashboard, Sign in form and integration; in Phase 4 Moath's
    Web API, sync, Azure deployment and the final evidence and report, and Osama's timer work and its
    device checks (see [E1_TEST_EVIDENCE.md](docs/phase4/E1_TEST_EVIDENCE.md)).
  - *ChatGPT*: Phase 1 design context, initial interface designs, the HTML prototype and README drafts;
    in Phase 4 Abdulrazaq's UI audit, UI patch and test drafts (see `docs/phase4/PART3_TEST_EVIDENCE.md`).
  - *Cursor Grok*: Phase 3 app foundation, hourly-rate persistence and earnings calculation.

  Each member reviewed the AI-assisted material for their own part and is responsible for understanding
  and explaining the code they submitted.
