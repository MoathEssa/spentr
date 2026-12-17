# Part 3 - manual end-to-end test matrix

> **Completed in the final integration run (17 December 2026):** see [final/FINAL_TEST_EVIDENCE.md](../../final/FINAL_TEST_EVIDENCE.md) and [final/DESIGN_COMPARISON.md](../../final/DESIGN_COMPARISON.md). The template below is kept as written.

Owner: Abdulrazaq Musaab Ahmad. Status: all rows below are Pending until run.
Use the final app version supplied by the integration owner and record its commit
or release identifier. Start with a new, disposable test account you control.
The hosted API is configured by the accounts/sync owner; no local .NET or SQL
Server installation is required for this work. A cold first request may take
about 40 seconds according to the integration owner's instructions.

Do not commit passwords, tokens or screenshots exposing them. The shared demo
account is supplied separately by the team; destructive tests should use your
own account so that demo records remain available.

Run date: Pending  
Build/commit: Pending  
Flutter/Dart: Pending  
Device(s), OS and logical size: Pending  
Text scale / display settings: Pending

| ID | Flow / action | Expected result | Actual result | Pass/fail | Evidence / bug |
|---|---|---|---|---|---|
| UI01 | 360x640, normal text: Sign In/Up, Home, History, Detail, Add/Edit, Settings, Rate, Timer | No overflow, clipped controls or unreachable actions; scroll where needed | Pending | Pending | Pending |
| UI02 | Repeat UI01 at text x1.3, including keyboard open | Labels and errors readable; focus and save/cancel actions remain accessible | Pending | Pending | Pending |
| UI03 | Large phone 412x915, normal text and x1.3 | Same navigation, input and readable layout | Pending | Pending | Pending |
| UI04 | Tablet 800x1280, normal text and x1.3 | No overflow, sensible alignment and reachable actions | Pending | Pending | Pending |
| UI05 | Scroll full worked-day calendar; change month and open a day | Dates, earnings and next/previous controls fit; correct sheet opens | Pending | Pending | Pending |
| UI06 | Long client/project tags, long note and large earnings value | Summary remains readable; full values accessible in Detail | Pending | Pending | Pending |
| UI07 | Statistics / Export / Import / Lock | Each says Not completed; no fake export, import or security result | Pending | Pending | Pending |
| E201 | Add valid shift with note, two tags and a URL | Saved success; record appears in History, Home/day totals | Pending | Pending | Pending |
| E202 | Open and edit that shift | Same ID; updated content and earnings visible across screens | Pending | Pending | Pending |
| E203 | Attempt deletion, cancel; then delete and confirm | Cancel preserves it; confirm removes it from visible lists/totals | Pending | Pending | Pending |
| E204 | Fully close/reopen after saving/editing/deleting | Saved changes and deletion state persist | Pending | Pending | Pending |
| E205 | End before/equal to start; malformed reference URL | Clear feedback; no invalid record saved; input retained | Pending | Pending | Pending |
| E206 | Shift 23:00 today to 01:00 following day | 2h duration; grouped on start date as documented | Pending | Pending | Pending |
| E301 | Positive rate and selected currency; then change rate | Existing durations unchanged; earnings refresh throughout app | Pending | Pending | Pending |
| E302 | Empty, zero, negative or invalid rate | Clear validation and no invalid persisted setting | Pending | Pending | Pending |
| E401 | Check today/week/month/all-time and calendar day total | Matches known test records, including after edit/delete | Pending | Pending | Pending |
| E501 | Note search, tag/date filter, each sort, clear criteria | Correct list and summary; no-results message gives recovery action | Pending | Pending | Pending |
| E101 | Start, pause, resume, finish a timed shift | Correct controls and saved record; no duplicate shift | Pending | Pending | Pending |
| E102 | Kill/reopen running or paused shift; notification controls | Verify against timer owner's existing evidence; document observed result | Pending | Pending | Pending |
| E103 | Deny notification permission | Timer remains usable with a clear permission message | Pending | Pending | Pending |
| E601 | Sign in/register with valid and invalid values | Appropriate validation, loading, success or actionable error | Pending | Pending | Pending |
| E602 | Offline: create/edit a record; reconnect | Local change visible; pending-sync state; eventual successful sync | Pending | Pending | Pending |
| E603 | Sign in on another test device / compare synced changes | Data and rate restore as specified by the sync owner | Pending | Pending | Pending |
| NAV | Exercise every tab plus push/back/close/cancel paths | No dead ends or unexpected data changes | Pending | Pending | Pending |

This matrix is verification evidence only. If a failure concerns E1 or E6 logic,
record reproduction steps and hand it to its owner; do not change their provider,
service or server implementation as part of this patch.

## Bug / retest record

| Bug | Reproduction | Expected / observed | Assigned owner | Fix ref | Retest result |
|---|---|---|---|---|---|
| None recorded yet | Pending tests | Pending | Pending | Pending | Pending |
