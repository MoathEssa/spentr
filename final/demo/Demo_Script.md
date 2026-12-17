# Spentr — Final demo script (screen by screen)

Group 02 · SWE 463 · Phase 4

The demo is done **on the phone**, with the screen mirrored to the laptop. Slides are optional: Moath may show slides 1–5 of `Spentr_Final_Demo.pptx` during the opening, or skip them.

Each person speaks **once, in one block**: **Moath → Abdulrazaq → Osama**. In his block, each person:
1. shows his screens on the phone,
2. explains what happens behind them (the data and state flow),
3. names one technical decision he made,
4. opens his own code if the doctor asks.

In every step, the **Do** line is what you tap on the phone; the text next to the screenshot is what you say.

---

## Roles at a glance

| | **Moath** | **Abdulrazaq** | **Osama** |
|---|---|---|---|
| **Part** | Opening · E4 Dashboard · E5 History · E6 Accounts & sync | E2 Shift records · UI quality · testing | E3 Earnings · E1 Shift timer · closing |
| **Screens** | Home, Day details, History, Filter shifts, Settings → Cloud sync, Sign in | Add manual shift, Shift details, Edit shift, Delete dialog, Statistics | Rate & currency, Home totals, Current shift, notification, Resume shift |
| **Must show** | Search/filter/sort; offline → sync by itself; clear the app's data → sign in → everything returns | One validation error; add → edit → delete; one state update across screens | Rate change updates every total; timer survives the app being swiped away |
| **Technical decision** | Phone-made UUIDs + server-side sync cursor; managed identity (no DB password) | Storage behind a `ShiftRepository` interface | Store timestamps, never count time |
| **His code** | `app/lib/state/sync_provider.dart`<br>`app/lib/core/shift_query.dart`<br>`backend/Spentr.Api/Controllers/ShiftsController.cs` | `app/lib/state/shift_provider.dart`<br>`app/lib/data/local/sqlite_shift_repository.dart`<br>`app/lib/ui/widgets/shift_tile.dart` | `app/lib/core/money.dart`<br>`app/lib/state/session_provider.dart`<br>`app/lib/data/services/notification_service.dart` |
| **Time** | ~6 min | ~4 min | ~4 min |

---

## Before you start (Moath, 10 minutes before)

- [ ] Open <https://spentr-api-e982fd.azurewebsites.net/api/health> to wake the free server (the first request can take up to a minute).
- [ ] Phone: the final APK is installed, you are **signed in**, the rate is **SAR 75**, there are **3–4 shifts on different days** with tags (e.g. *Acme*, *Website*), and the app is on **Home**.
- [ ] Phone: Wi-Fi on, charger connected, Do Not Disturb on (so other apps' notifications don't appear).
- [ ] Laptop: phone mirrored with `scrcpy`; VS Code open at tag `final-submission`; a terminal open in `spentr/app` (for running a test if asked).
- [ ] Know the account password; you will sign in again in step M7.

**If you record a video instead of a live demo:** showing your face is **optional**; the assignment does not require it. It can help, because the doctor grades each member's own understanding and seeing who is speaking makes that clear. Either way, each person says his name at the start of his part. You can record each person's part separately and join the clips in this order.

## Questions any of us may be asked

| Question | Answer |
|---|---|
| Why Provider and not Bloc/Riverpod? | It was the approach approved in Phase 2. It is simple, built on `ChangeNotifier`, and enough for five stores with clear owners. |
| What happens with no internet? | Everything still works. Changes are saved on the phone, marked unsynced, and uploaded when the connection returns. Home shows "Offline · N changes waiting" with Retry. |
| Where is each kind of data stored? | Shifts: SQLite. Settings and the running timer: shared_preferences. Login token: flutter_secure_storage (Android Keystore). Server: Azure SQL. |
| Are any secrets in the repository? | No. The JWT key is only in Azure's app settings; the database uses a managed identity; local development uses .NET user-secrets. |

## If something goes wrong during the demo

- **Server slow:** say "the free server is waking up", wait for the message, continue. Or show the saved screenshots in `final/screens/`.
- **Phone problem:** use the screenshots on the slides and in `final/`, and walk through the code instead.
- **Forgot a step:** each person's demo steps are at the end of his part of this script.


# Part 1 — Moath: opening, dashboard, History, and sync (~6 min)

### M1 · Opening (slides 1–5, or just the Home screen)

Good morning, Doctor. We are Group 02, and this is **Spentr — your time, valued**. I am Moath, and with me are Abdulrazaq and Osama.

Our users are freelancers and part-time programmers who are paid by the hour. They have three problems: their hours are scattered across notes and spreadsheets, they only find out at the end of the month what their time was worth, and when they change or lose their phone, their history is gone.

Spentr records a shift in one tap, turns hours into money at the user's own rate, and keeps every record safe in the user's account, even offline.

The app has six essential features, and all six are complete. I will show the dashboard, History, and accounts with cloud sync. Then Abdulrazaq will show shift records and our UI and testing work, and Osama will finish with earnings and the shift timer.

In short, the architecture: the Flutter app uses Provider for shared state. Shifts are stored in SQLite on the phone, and the screens only read from that local database, so the app is fast and works offline. In the background it syncs with our ASP.NET Core Web API on Azure, which stores everything in Azure SQL.

### M2 · Home (dashboard, E4)

**Do:** Show the **Home** tab. Point to *This month*, then the *Today / This week / All time* cards, then the calendar.

This is the dashboard. It shows this month's earnings at the top, and today, this week and all time below it, in both hours and money. The calendar marks every day I worked, with that day's earnings.

All these numbers are calculated from the saved shifts. They are not stored separately, so they are always correct.

### M3 · Day details

**Do:** Tap a day that has a shift → the **day details** sheet opens → close it.

Tapping a day opens its details: every shift that day with its duration and money. From here I can also add a shift for that day.

### M4 · History (E5): search, filter, sort, empty state

**Do:**
1. Tap the **History** tab.
2. Type a word from a note in **Search notes** (e.g. *Website*) → the list narrows.
3. Clear the search. Tap the **filter** icon → **Filter shifts** sheet → select the tag **Acme** → **Sort by: Highest earnings** → **Apply filters**.
4. Point to the chips under the search bar → tap ✕ on one chip.
5. Type nonsense in the search (e.g. *zzzz*) → **No shifts match** → clear it.

History lists every shift, newest first. I can search the notes, filter by a date range or by client and project tags, and sort by newest, oldest, longest duration or highest earnings.

Active filters appear as chips, and I can remove them one at a time. When nothing matches, the app says so clearly instead of showing an empty page.

I wrote the search, filtering and sorting as plain Dart functions in `shift_query.dart`, separate from the screen, so they are unit-tested on their own.

### M5 · Settings → Cloud sync (E6)

**Do:** Tap **Settings**. Point to **Account** (the signed-in email) and **Cloud sync** (*Synced just now*). Tap **Sync now**.

Each user has an account. Passwords are hashed on the server, and sign-in returns a JWT token, which the phone stores in the Android Keystore.

This row shows the sync status, and *Sync now* syncs immediately. Normally I never need it, because sync runs by itself after every change, when the connection comes back, and on pull-to-refresh.

### M6 · Offline, then back online

**Do:**
1. Pull down quick settings → turn **Wi-Fi off** (and mobile data, if it is on).
2. Go to **History** → **Add manual shift** → fill in only the times and a note like *Written offline* → **Save shift**.
3. Go to **Home** → point to the banner **Offline · 1 change waiting**.
4. Turn **Wi-Fi on** → wait a few seconds → the banner disappears; in **Settings**, *Cloud sync* shows *Synced just now*.

Now I have no internet. I can still add a shift (Abdulrazaq will explain this form in a moment). It is saved on the phone immediately, and Home tells me one change is waiting.

When the connection comes back, the app notices and uploads it by itself. I didn't tap anything.

My technical decision here has two parts. First, **the phone creates each shift's ID**, a UUID, and uploads it with `PUT /api/shifts/{id}`. If a response is lost and the app sends the same shift again, the server updates it instead of creating a duplicate. Second, to download changes, the phone asks the server for *everything changed after this point*, using **the server's clock**, not the phone's. So a phone with the wrong time can never miss a change. If two phones edit the same shift, the newer edit wins.

### M7 · Clear the app's data, sign in, everything comes back

**Do:**
1. Leave Spentr. Long-press the Spentr icon → **App info** → **Storage & cache** → **Clear storage** → OK.
2. Open Spentr → the **Sign in** screen appears.
3. Sign in with the same account. If the server is slow, the app shows *Waking up the server — this can take up to a minute*.
4. **Home** and **History** show all the shifts again, and the rate is back.

Now I'll simulate a lost phone: I clear all of Spentr's data, so the phone has nothing left.

When I sign in again, every shift and my hourly rate come back from the server. That is the main point of accounts and sync: your records are never lost.

On the server side, the API runs on Azure's free tier, and it reaches Azure SQL with a **managed identity**, so there is no database password anywhere, not in the code and not in the settings.

That is my part. Abdulrazaq, please.

## Questions Moath may be asked

| Question | Answer |
|---|---|
| How are conflicts resolved? | Last writer wins by `updatedAt`. The server keeps whichever version is newer and returns the winner, so both phones end up the same. |
| Why a server-side cursor instead of the phone's time? | Phone clocks can be wrong. The server stamps every change with its own `ServerModifiedAt`, and the phone asks for "everything after X" in server time. |
| How are passwords stored? | Hashed with PBKDF2 using ASP.NET Core Identity's `PasswordHasher`; never stored or logged in plain text. |
| What happens when the token expires? | The API returns 401; the app signs the user out cleanly and keeps local data, and signing in again resumes sync. |
| Why does the first sign-in sometimes take long? | Azure's free tier sleeps when idle; the first request wakes it (up to a minute). The app shows "Waking up the server…" while it waits. |
| How is Azure SQL accessed without a password? | The Web App has a system-assigned managed identity that was granted a database user; Entra ID issues the token. |

---


# Part 2 — Abdulrazaq: shift records, UI quality, and testing (~4 min)

### A1 · Introduce yourself

Thank you, Moath. I am Abdulrazaq. I built shift records (E2), meaning adding, editing and deleting shifts, and in Phase 4 I worked on UI quality and testing.

### A2 · Add manual shift: validation errors

**Do:**
1. **History** → **Add manual shift**.
2. Show the fields: start, end, client/project tags, note, reference links.
3. In **Reference links** type `not-a-link` → **Save shift** → the error appears under the field.
4. Set the **End** time earlier than the **Start** time → the error *End must follow start…* appears.

This is the form for adding a shift I worked earlier. Start and end each have their own date, so a night shift, say 23:00 to 01:00, is allowed.

The form checks the input before saving. A reference link must be a full http or https address. And the end must be after the start, so the app refuses an impossible shift and tells me exactly what is wrong. My input is kept, so nothing has to be typed again.

### A3 · Save, and see it everywhere

**Do:**
1. Fix the link (e.g. `https://github.com/acme/site/pull/12`) and the end time. Add tags *Acme, Website* and a note → **Save shift** (the button shows *Saving…* for a moment).
2. The shift appears in **History** → switch to **Home**: the totals and the calendar include it.

When I tap Save, `ShiftProvider.save()` validates the shift again and writes it through the repository to SQLite. The table itself also has CHECK constraints, so even a bug in a screen can't store an impossible shift.

Then the provider calls `notifyListeners()`. History, Home, the calendar and the day sheet all listen to the same provider, so they all update at once. That is one shared state change shown on several screens.

### A4 · Shift details, edit, delete

**Do:**
1. **History** → tap the new shift → **Shift details**.
2. **Edit shift** → change the note → **Save shift** → the details show the new note.
3. **Delete shift** → the dialog *Delete this shift?* → **Cancel** (still there) → **Delete shift** again → confirm → it disappears from History.

Here are the details, and I can edit them. Deleting asks for confirmation first, so a shift is never lost by mistake.

Delete is a **soft delete**: the row is marked deleted instead of being removed, so the deletion can sync to the user's other phones.

My technical decision: the screens never talk to SQLite directly. They go through a **`ShiftRepository` interface**. That's why our tests can use an in-memory fake instead of a real database, and why Moath could add cloud sync later without changing a single screen.

### A5 · UI quality: honest screens and responsiveness

**Do:** Tap the **Statistics** tab → *Your work, in view* with *Not completed*. (Optional: show slide 13 or the screenshots in `final/responsive/`.)

The optional features, statistics and export, were not built. Instead of fake numbers, the app says honestly that they are not completed.

In Phase 4 I made the layouts work on small phones and with larger text. Below 440 dp, or when the text is larger, a shift tile moves the duration and money under the note instead of squeezing them. Calendar cells also grow with the text size. We checked this on a small phone, a large phone and a tablet, each at normal and 1.3 times text size.

### A6 · Testing

**Do:** Show slide 14, **or** run a test on the laptop if the doctor asks:

```
C:\Users\maxwi\mobile_dev\flutter-3.47.9\bin\flutter test test/phase4_crud_widget_test.dart
```

We have 99 Flutter tests and 13 API integration tests, and they all pass; `flutter analyze` reports no issues. The tests cover the logic, the screens, the layout at three sizes, and sync between two simulated phones.

We also ran a 25-step manual test on the release APK, on a real Android 15 phone, against the live server. All 25 passed, and each has a screenshot in the repository.

Osama, please.

## Questions Abdulrazaq may be asked

| Question | Answer |
|---|---|
| Why soft delete? | A hard delete leaves nothing to sync, so the user's other phone would never learn about it. `is_deleted = 1` is synced like any other change. |
| Why validate in the model and in the database too? | The form gives friendly messages; `Shift.validate()` protects every caller; the CHECK constraints are the last line if a bug slips past both. |
| How do you handle overnight shifts? | Start and end each have a date, so 23:00 → 01:00 the next day is valid; the duration is end minus start. |
| How did you test responsiveness? | `phase4_responsive_test.dart` renders the main screens at 360×640, 412×915 and 800×1280, each at text scale 1.0 and 1.3, and fails on any overflow; plus screenshots from a real phone. |
| What does the repository interface give you? | Screens depend on `ShiftRepository`, not SQLite. Tests inject an in-memory fake; sync was added without touching any screen. |


# Part 3 — Osama: earnings, the shift timer, and closing (~4 min)

### O1 · Introduce yourself

Thank you. I am Osama. I built earnings (E3) and completed the shift timer (E1).

### O2 · Rate & currency: validation, then a state update

**Do:**
1. **Settings** → **Hourly rate & currency** → the **Rate & currency** screen.
2. Type `0` → **Save settings** → an error appears.
3. Type `100` → **Save settings**.
4. Go to **Home** → every total has changed.

This is where the user sets the hourly rate and the currency. The rate must be greater than zero, with at most two decimals, so zero is refused.

Now I change the rate from 75 to 100 and go back to Home. Every total changed: today, this week, this month and all time.

That works because **money is never stored**. Earnings are always calculated as worked time times the current rate. Paused time doesn't count. So there is nothing to recalculate in the database. The rate and currency are also synced to the account.

### O3 · Start a shift

**Do:**
1. **Home** → **Start shift** → the **Current shift** screen: the timer is running.
2. Type a client, e.g. *Acme*, and a short note.
3. **Pause shift** → it shows *Paused* → wait 2–3 seconds → **Continue shift**.

This is the live timer. While it runs, I can add the client, project and a note.

When I pause, the paused time is not counted, and when I continue, it carries on from where it was.

### O4 · The notification

**Do:** Pull down the notification shade → show the Spentr notification with **Pause** and **Continue**.

While a shift is open, there is a notification with the running time and Pause and Continue buttons. These buttons work even when the app is closed, because they run in a **background isolate**. It updates the saved session, and the app reloads it when it opens.

On Android 13 and newer, we ask for notification permission only once. If the user refuses, the timer still works and the screen just says *Notifications are off*.

### O5 · Kill the app, come back

**Do:**
1. Open recent apps → **swipe Spentr away**.
2. Wait a few seconds → open Spentr → **Home** shows **Resume shift · 00:0x:xx** with the correct time.
3. Tap it → back on **Current shift**.

Now I'll close the app completely, as if Android killed it.

When I open it again, Home shows *Resume shift* with the correct time. Nothing was lost.

My technical decision: **we store timestamps, never a counter.** Every change is saved to the phone immediately. The worked time is the time banked at each pause plus *now* minus the start of the current stretch. So if the app is killed or the phone restarts, it just recalculates. And Android draws the running time in the notification itself, so we need no background service.

### O6 · Finish and save

**Do:** **Finish shift** → the dialog *Ready to finish?* → **Finish & save shift** → the shift opens in **Shift details** → go to **History**: it is there, with its earnings at the new rate.

When I finish, the shift is saved like any other shift. The session's ID becomes the shift's ID, so even if it is saved twice, it can never be duplicated. And it is synced to the account in the background.

### O7 · Conclusion (slide 18, or just say it)

That is Spentr: six essential features, all complete. It records time with a timer or manually, turns it into money, lets you find any shift, works offline, and keeps every record safe in your account. We tested it with 99 app tests, 13 server tests, and a full manual test on a real phone.

Thank you, Doctor. We're happy to answer your questions, and each of us can open and explain his own code.

## Questions Osama may be asked

| Question | Answer |
|---|---|
| What if the phone reboots during a shift? | The session is stored as timestamps in shared_preferences. On the next launch, `SessionProvider.refresh()` reads it and recalculates the worked time; Home shows *Resume shift*. |
| How do the notification buttons work when the app is closed? | `flutter_local_notifications` runs the action handler in a background isolate. It updates the stored session, and the app reloads it when it next runs. |
| Why not store the money? | Then changing the rate would need a migration of every row. Calculating it means totals are always correct for the current rate. |
| Can the timer create duplicate shifts? | No. The session's ID becomes the saved shift's ID, so saving twice updates the same shift. |
| What if notification permission is denied? | The timer keeps working and shows "Notifications are off"; we ask only once. |

