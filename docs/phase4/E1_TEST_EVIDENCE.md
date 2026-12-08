# E1 Timer — Test Evidence

Run on 8 December 2026 by Claude Code for Phase 4 Part 2 (owner: Osama Ahmed Alghamdi). Based on
`main` at `c1b3c73` plus the uncommitted E1 changes.

## Automated checks

Flutter 3.47.9, Dart 3.13.7, Windows 11:

```
> flutter analyze
No issues found! (ran in 141.2s)

> flutter test
00:33 +83: All tests passed!
```

- 58 existing tests and 25 new ones in `app/test/session_feature_test.dart`.
- Compared with `c1b3c73`, every existing test file has the same test names and the same number of
  `expect` calls, and none is skipped. Two timer tests in `earnings_feature_test.dart` now start the
  shift through `SessionProvider` instead of passing it to the screen; their `expect` lines are unchanged.

## Device checks

Release builds on an Android 17 (API 37) emulator, against the hosted API. Times are from the emulator
runs; "process dead" means `pidof` returned nothing just before the step.

| # | Check | Result | Recorded |
|---|---|---|---|
| 1 | Start, kill the process, reopen | Pass | Started 13:56:17; about 84 s later Home showed `Resume shift · 00:01:24` ([screenshot](screenshots/e1_01_resume_after_kill.png)) |
| 2 | Start, reboot, reopen | Pass | Started about 14:20:40; at 14:30:04 Home showed `00:09:25` |
| 3 | Notification while running | Pass | *Pause* and *Open timer*, running time drawn by Android ([screenshot](screenshots/e1_02_notification_running.png)) |
| 4 | *Pause* with the process dead | Pass | Tapped 13:59:46, `00:03:28 worked so far`; still `00:03:28` after another kill; client, project and note kept ([screenshot](screenshots/e1_03_notification_paused.png)) |
| 5 | *Continue* with the process dead | Pass | Paused at `00:00:09`, tapped 15:41:50; after a kill, reopened at 15:42:28 showing `00:00:51` |
| 6 | *Pause* and *Continue* with the app open | Pass | The timer screen followed (`00:03:37` tracking, `00:03:42` paused) |
| 7 | *Open timer*, app dead and app open | Pass | Opened the same shift; no second timer screen |
| 8 | Permission denied | Pass | *Notifications are off* shown; pause and continue worked; not asked again on the next start ([request](screenshots/e1_04_permission_request.png), [notice](screenshots/e1_05_notifications_off.png)) |
| 9 | Permission allowed later (through adb) | Pass | The notice went away and the notification appeared |
| 10 | Cancel | Pass | No shift saved; *Start shift* shown after a kill |
| 11 | Finish while offline | Pass | One shift with its tags and note, `Offline · 1 change waiting`; synced once online; the open shift did not return ([screenshot](screenshots/e1_06_finished_offline.png)) |
| 12 | Sign out with an open shift, sign in again | Pass | Notification removed; `00:02:57` restored after signing in. After an app restart, Sign out left the Settings screen open: a bug already in `main`, left to Moath |

Two earlier attempts at check 5 were not counted: a system dialog covered the app in one, and the process
was still alive in the other.

Screenshots 01–03 come from the first build of the day and 04–06 from the second.

**Changed after these checks.** A code review then led to two small fixes: *Finish* always clears the
session of the account that started it, and a timed shift keeps at most 20 tags (the server's limit). They
are covered by unit tests, which fail without the fixes. The new release build was installed and opened
on the emulator and signed in, but Finish and Cancel were not repeated there because the PC ran low on
memory.

## Android build versions

Unchanged `main` did not build with Flutter 3.47.9:

```
Error: Your project's Gradle version (8.3.0) is lower than Flutter's minimum supported version of 8.14.0.
```

Skipping that check also failed (`Failed to install the following SDK components: build-tools;34.0.0`).

| | `main` | Flutter 3.47.9 minimum | Now |
|---|---|---|---|
| Gradle | 8.3 | 8.14.0 | 8.14.3 |
| Android Gradle Plugin | 8.2.1 | 8.11.1 | 8.11.1 |
| Kotlin | 1.8.22 | 2.2.20 | 2.2.20 |

The minimums are from Flutter's own `DependencyVersionChecker.kt`. Java 11 and desugaring are for
`flutter_local_notifications`. Flutter added the two flags in `gradle.properties` itself.

## Not tested

- A physical phone, Android 12 or older, and iOS.
- Building with Flutter 3.27.3 after the version changes, including its use of the updated `pubspec.lock`.
- Being killed between saving and clearing on *Finish* (covered by a unit test only).
