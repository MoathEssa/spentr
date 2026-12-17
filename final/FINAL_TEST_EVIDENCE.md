# Spentr — Final Test Evidence

Run on **17 December 2026** by Moath Haimour (final integration), after the Phase 4 grade, to complete
the evidence that was still marked *Pending* in `docs/phase4/PART3_*.md`. Every result below was
observed in this run; nothing is copied from earlier runs.

| Item | Value |
|---|---|
| Code | branch `final-completion`, commit `986a594` (`main` at `0463692` plus the fixes listed at the end) |
| SDKs | Flutter 3.47.9 / Dart 3.13.7; .NET 10 SDK |
| App build | `flutter build apk --release` from that commit (52.9 MB) |
| Device | Infinix X6725, Android 15, 720×1600 px, density 280 (411×914 dp), dark mode unless stated |
| API | Hosted API `https://spentr-api-e982fd.azurewebsites.net` (Azure App Service F1 + Azure SQL); no local server, no USB port forward |
| Test account | `final.tester@example.com`, created during the run |

## 1. Automated checks

| Check | Result |
|---|---|
| `flutter pub get` (clean `build/`) | Dependencies resolved |
| `dart format --output=none --set-exit-if-changed lib test` | 0 files changed (after the format commit) |
| `flutter analyze` | No issues found |
| `flutter test` | **99 passed**, 0 failed |
| `dotnet test` (backend) | **13 passed**, 0 failed |
| `dotnet format --verify-no-changes` (backend) | No changes needed |

| Test file | Tests | Covers |
|---|---|---|
| `session_feature_test.dart` | 25 | Timer: open shift kept across restarts, pause/continue time, finish/cancel, notification actions, permission states, Resume on Home |
| `earnings_feature_test.dart` | 19 | Rate validation, money format, earnings maths, period totals, settings persistence, rate screens |
| `history_dashboard_test.dart` | 15 | Search, date range, tags, sorting, dashboard hours and daily totals, calendar day sheet |
| `sync_feature_test.dart` | 15 | Two simulated phones: sync both ways, offline catch-up, edits and deletions, newer change wins, rate follows the account, account isolation, expired session, wrong password, taken email, offline sign-in, slow server, sign-out of a restored session |
| `phase4_responsive_test.dart` | 11 | Main screens at 360×640, 412×915 and 800×1280 dp, text ×1.0 and ×1.3, without overflow; optional screens say *Not completed* |
| `shift_feature_test.dart` | 6 | SQLite mapping, time-window and URL validation, CRUD, failed reads and writes |
| `widget_test.dart` | 5 | Navigation to every tab, timer, theme, sign-in/sign-up validation |
| `phase4_crud_widget_test.dart` | 3 | Edit refreshes History; delete cancel/confirm; end before start rejected |
| `backend/Spentr.Api.Tests` | 13 | Register/login, token required, push/pull with cursor, idempotent retry, newer change wins, deletions, account isolation, invalid input, settings |

## 2. Manual end-to-end test table (release build, physical phone)

Same rows as `docs/phase4/PART3_MANUAL_TEST_MATRIX.md`. Screenshots are in [`screens/`](screens/) and
[`responsive/`](responsive/).

| ID | Flow / action | Expected | Actual | Result | Evidence |
|---|---|---|---|---|---|
| UI01 | 360×640 dp, text ×1.0: Home, History, Add shift, Settings, Timer | No overflow or clipped controls; scroll where needed | All five screens laid out correctly; long content scrolls | Pass | [responsive/small_1.0_*](responsive/) |
| UI02 | Same at text ×1.3 | Labels readable; actions reachable | Readable; form and timer fields scroll above the fixed buttons | Pass | [responsive/small_1.3_*](responsive/) |
| UI03 | Large phone 411×914 dp, ×1.0 and ×1.3 | Same | Correct at both scales | Pass | [responsive/large_*](responsive/) |
| UI04 | Tablet 800 dp wide, ×1.0 and ×1.3 | No overflow | No overflow; layouts stretch to full width (no tablet-specific layout) | Pass (see limitation) | [responsive/tablet_*](responsive/) |
| UI05 | Calendar: worked days, open a day | Earnings per day; correct sheet | 10 Dec showed 75, 17 Dec showed 225; the 17 Dec sheet listed 2 shifts · 3h · SAR 225 | Pass | [13_home_data](screens/13_home_data.png), [14_day_sheet](screens/14_day_sheet.png) |
| UI06 | Long tags, note and money values | Readable summary | Not repeated with extra-long values on the phone. Covered by `phase4_responsive_test.dart` (long note and long client/project tags at all sizes, no overflow); tiles limit notes and tags to 1–3 lines with an ellipsis, and Shift details shows the full text | Pass (automated) | [10_shift_details](screens/10_shift_details.png) |
| UI07 | Statistics / Export / Import / Lock | Each says *Not completed* | All four say *Not completed · Optional feature O1/O2*; no fake results | Pass | [29](screens/29_statistics.png), [30](screens/30_export.png), [31](screens/31_lock.png) |
| E201 | Add a shift with note, two tags and a URL | Saved; appears in History and totals | Saved; History *1 shift · 1h 0m · SAR 75*; details show tags, note, link, "synced to your account" | Pass | [08](screens/08_form_filled.png), [09](screens/09_history_one.png), [10](screens/10_shift_details.png) |
| E202 | Edit that shift | Same record updated everywhere | Note changed to "…homepage v2" in details and History | Pass | [12](screens/12_history_two.png) |
| E203 | Delete: cancel, then confirm | Cancel keeps it; confirm removes it | Cancel kept the shift; confirm removed it; totals 4h → 3h, SAR 400 → 300 | Pass | [20_delete_confirm](screens/20_delete_confirm.png) |
| E204 | Force-stop and reopen after save / edit / delete | Changes persist | Same shifts and totals after restart; server showed the edit and the deletion | Pass | API check in this run |
| E205 | End before start; malformed URL | Clear error; nothing saved | *End must follow start…*; *Use a full http/https URL on each line*; shift count unchanged | Pass | [32](screens/32_form_errors.png), [33](screens/33_time_error.png) |
| E206 | 23:00 today → 01:00 tomorrow | 2h; grouped on the start date | 2h 0m, SAR 150, listed under 17 Dec | Pass | [11](screens/11_overnight_form.png), [12](screens/12_history_two.png) |
| E301 | Change rate 75 → 100 | Every amount recalculates; durations unchanged | Month and all-time 4h: SAR 300 → 400 on Home and History; preview "2h 30m = SAR 250" | Pass | [34_rate_settings](screens/34_rate_settings.png) |
| E302 | Empty, zero and 12.345 rate | Clear error; not saved | *Enter your hourly rate.* / *…greater than zero.* / *Enter a valid hourly rate, such as 75.00.* | Pass | [05_rate_zero](screens/05_rate_zero.png) |
| E401 | Totals vs. known records | Match hand calculation | Today 3h / SAR 225, week 3h / 225, month 4h / 300, all time 4h / 300 (10 Dec is in an earlier week) | Pass | [13_home_data](screens/13_home_data.png) |
| E501 | Search, tag filter, sort, no results, clear | Correct list and recovery | "website" + Acme + Longest → 1 shift with chips; "zzz" → *No shifts match*; *Clear search & filters* → 3 shifts | Pass | [15](screens/15_search.png)–[18](screens/18_no_results.png) |
| E101 | Start, pause, continue, finish a timed shift | Correct controls; one saved shift | Paused time stayed at 00:00:54 for 8 s; continued; Finish saved "Timer test on phone" (Acme / Mobile app) and synced | Pass | [25](screens/25_timer_paused.png), [27](screens/27_timer_running.png), [28](screens/28_timer_saved.png) |
| E102 | Kill a running shift and reopen; notification | Shift restored; notification shown | Process killed for 10 s; reopening showed *Resume shift · 00:01:41*. Notification "Shift in progress" with 2 actions confirmed in Android's notification list; removed after Finish | Pass | [26_resume_after_kill](screens/26_resume_after_kill.png) |
| E102b | Tap *Pause* / *Continue* in the notification | Timer follows | Not automated on this phone (the Infinix notification panel is not readable by UI automation). Verified on the Android 17 emulator in [E1_TEST_EVIDENCE.md](../docs/phase4/E1_TEST_EVIDENCE.md), checks 4–7 | Pass (emulator) | E1 evidence |
| E103 | Deny notification permission | Timer works; clear message | Android asked once; after *Don't allow* the timer kept running with *Notifications are off*; after the permission was granted (with `adb`, as from Android settings) and the app reopened, the notice went away and the notification appeared | Pass | [23](screens/23_permission_request.png), [24](screens/24_notifications_off.png) |
| E601 | Sign in / up with valid and invalid values | Validation, loading, errors | Empty fields, invalid email, short password, mismatch, unknown account each showed a clear message; account created | Pass | [02](screens/02_signin_empty_errors.png)–[04](screens/04_signup_errors.png) |
| E602 | Offline: add a shift, then reconnect | Saved locally; waiting state; syncs | Wi-Fi and data off: shift saved, *Offline · 1 change waiting*; reconnected: banner cleared **automatically** in ~3 s; shift on server | Pass | [21_offline_banner](screens/21_offline_banner.png) |
| E603 | Wipe app data, sign in again | Data and rate restored | All 4 active shifts (5h) and the SAR 100 rate came back; the deleted shift stayed deleted | Pass | [22_restored_history](screens/22_restored_history.png) |
| NAV | Every tab, push/back, sheets, dialogs, sign-out | No dead ends | All paths returned correctly; after an app restart, Sign out returned to *Welcome to Spentr* (bug fixed in this run) | Pass | [35_signout_dialog](screens/35_signout_dialog.png) |

## 3. Defects found and fixed in this run

| Defect | Cause | Fix | Verified by |
|---|---|---|---|
| After an app restart, *Sign out* left the user on Settings (reported in E1 evidence, check 12) | `_wasSignedIn` was a lazy `late` field, first read after the sign-out had happened | Read in `initState` (`a7f9891`) | New widget test (fails without the fix) and NAV on the phone |
| First sign-in after a long idle period could fail | Free-tier API plus paused database took ~60–67 s to wake; the app waited 45 s | Wait up to 90 s; after 6 s Sign in says the server is waking up (`986a594`) | New widget test with a 20 s fake server; health check took 67 s in this run |
| Project did not compile on Flutter 3.27 although `pubspec.yaml` allowed Dart 3.6 | Lockfile and dashboard code need Dart 3.13 | Declared `sdk: ^3.13.0` (`ed47972`) | `flutter pub get` gives a clear version message on older SDKs |
| 55 files not formatted for the team's SDK | Formatter changed in Dart 3.7+ | `dart format` + `dart fix` (`41e4de6`), no behaviour change | Analyzer clean; 99 tests pass |
