# Phase 4 — Task Split (Group 02)

Due end of week 14. The final report must be `Group02_Phase4_Final.pdf`, and the final version is
tagged `final-submission`.

The Phase 4 rule is that no essential feature may remain "planned". After Phase 3, two were
unfinished: **E1 Timer** (it doesn't survive closing the app and has no notification) and
**E6 Accounts and sync** (there was no server). Each member owns one part and must be able to explain
their own code in the live demo.

| Member | Part | Tasks | Main files | Done when | Status |
|---|---|---|---|---|---|
| **Moath Haimour** | **1 — Accounts and cloud sync (E6) + final integration** | 1. ASP.NET Core Web API + SQL Server + EF Core migrations (users, shifts, settings)<br>2. Register / sign in with hashed passwords and JWT; the app stays signed in (secure storage)<br>3. Offline-first sync: shifts and settings save locally, then push and pull when online; the newer change wins; deletes sync too<br>4. States: offline, server down, wrong password, email already used; sync status on Home and *Sync now* in Settings<br>5. API tests + Flutter sync tests; setup instructions with no secrets committed<br>6. At the end: merge everyone's work, README, final report, release APK, `final-submission` tag | `backend/`, `app/lib/data/remote/`, `app/lib/state/auth_provider.dart`, `app/lib/state/sync_provider.dart`, `sign_in_screen.dart`, `settings_screen.dart` | Sign up on one phone, add shifts, sign in after reinstalling → the same shifts come back; works offline and syncs later | Done (1–6); API hosted on Azure; final integration 17 Dec |
| **Osama Ahmed Alghamdi** | **2 — Timer completion (E1)** | 1. `SessionProvider` (ChangeNotifier) that owns the running `ActiveSession` and saves it to `shared_preferences` on every change, so a running or paused shift survives closing the app, killing it and rebooting<br>2. The timer screen reads `SessionProvider` instead of its own `setState` session; Home shows **Resume shift · 01:23:45** while a shift is open<br>3. Note and client / project tags on the timer, copied into the saved shift<br>4. Ongoing notification (`flutter_local_notifications`) with **Pause / Continue** and **Open timer**<br>5. Android 13+ notification permission: request it, and if denied show a clear "Notifications are off" message (the timer must still work)<br>6. *Finish* keeps saving through `ShiftProvider` (already works; the shift then syncs automatically); *Finish* and *Cancel* clear the saved session<br>7. Tests: session restored after restart, pause/continue time, finish/cancel clear it, Resume pill widget test | `app/lib/state/session_provider.dart` (new), `session_timer_screen.dart`, `dashboard_screen.dart`, `app/lib/data/services/notification_service.dart` (new) | Start a shift → kill the app → reopen: still running with the right time; the notification's Pause works; denying permission doesn't break anything | Done — PR #2 (`a6e928c`) |
| **Abdulrazaq Musaab Ahmad** | **3 — Final quality, UI and testing** | 1. **Responsiveness:** test on a small phone (360×640 emulator), a large phone and a tablet, plus text size ×1.3; fix every overflow; take final screenshots<br>2. **Optional features:** O1 Statistics from saved shifts if time allows (totals, average, longest/shortest shift, hours by month); otherwise label Statistics, Export and App lock clearly as *Not completed*. No grey "Phase 2 placeholder" boxes left<br>3. **Cleanup:** remove dead code, debug prints, unused packages and duplicate logic; `dart format`; `flutter analyze` with 0 issues<br>4. **Design comparison:** a table of Phase 2 Figma screens vs final screenshots, with the reason for each difference<br>5. **Manual end-to-end test table:** every flow, expected vs actual, pass/fail, run on the final build (including invalid input, offline, a midnight shift)<br>6. **Extra widget tests:** edit shift, delete shift, end time before start rejected | `app/lib/ui/`, `app/test/`, `docs/phase4/` | No overflow on the 3 sizes; analyze clean; test table filled in; new tests pass | Done — PR #3; device evidence completed in `docs/phase4/final/` |

## Everyone

- Write your own row of the report's contribution record, plus one technical decision you made and why.
- Practise the demo. The instructor will ask each of us to explain our code, the architecture, and the
  data/state flow.

## How we work

1. Pull `main` first, then work on a branch: `feature/<your-part>`.
2. Make small, meaningful commits (no single giant commit) and open a pull request into `main`.
3. Run `flutter analyze` and `flutter test` (and `dotnet test` in `backend/` if you touch it) before
   every PR.
4. Never commit passwords, keys or tokens.
5. If you need to change another part's files, say so in the group first.
6. The app signs in against the API hosted on Azure (https://spentr-api-e982fd.azurewebsites.net),
   so `flutter run` works with no setup. The free server sleeps when idle, so the first sign-in after a
   pause can take up to 40 seconds. Create your own test account; don't share passwords. To run the API
   locally instead, see [`backend/README.md`](../../backend/README.md).
7. Finish your part **at least 3 days before the deadline**, so we can test the final version
   together, build the APK and create the `final-submission` tag.
