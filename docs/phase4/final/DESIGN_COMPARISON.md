# Phase 2 Design vs Final Application

The approved Phase 2 design is the prototype in [`Spentr-Preview.html`](../../../Spentr-Preview.html)
(also in [Figma](https://www.figma.com/design/gjchVuZul3TXw3rcZkFjQG/Untitled?node-id=0-1)). Each
`*_phase2.png` below is that prototype's screen rendered from its SVG. Each `*_final.png` is the
release build (commit `986a594`) on an Infinix X6725 in **light** mode, so the two are comparable. The
app follows the phone's theme; the other evidence screenshots are in dark mode.

Overall, the final app keeps the approved structure, navigation, colour palette, Material 3 components
and wording. The differences below come from making features work with real data, or from the
optional features not being built.

| Screen | Design → final | Difference and reason |
|---|---|---|
| Sign in | [design](design-comparison/signin_phase2.png) → [final](design-comparison/signin_final.png) | The brand card ("Work a little. Keep every hour.") was not kept; the form, labels, button and sign-up link match. The final screen adds server error messages, a show/hide password button and a "waking up the server" hint, because accounts are real (E6). |
| Home | [design](design-comparison/home_phase2.png) → [final](design-comparison/home_final.png) | Same layout: month earnings card, Today / This week / All time cards, *Start shift*, month calendar with daily earnings, recent shifts. The month card is titled "This month" instead of the month name. The date line under the title was dropped. *Resume shift · 00:01:43* replaces *Start shift* while a shift is open (E1). |
| Timer | [design](design-comparison/timer_phase2.png) → [final](design-comparison/timer_final.png) | Same status chip, large clock, live earnings, Pause / Finish / Cancel. The client/project card became editable fields (client, project, note) copied into the saved shift. A *Notifications are off* notice appears when permission is denied. |
| History | [design](design-comparison/history_phase2.png) → [final](design-comparison/history_final.png) | Same search bar, month grouping, tiles and *Add manual shift*. The always-visible chip row (month, tags, sort) became a filter button with a count badge plus removable chips shown only when a filter is active, which saves space on small phones. A summary line (count, hours, money) was added. |
| Filter shifts | [design](design-comparison/filter_phase2.png) → [final](design-comparison/filter_final.png) | Separate From / To fields became one date-range picker (the standard Material range picker). The radio list for sorting became choice chips (`RadioListTile.groupValue` is deprecated in current Flutter). Apply and Reset are unchanged. |
| Day details | [design](design-comparison/day_phase2.png) → [final](design-comparison/day_final.png) | Shown as a bottom sheet over Home, as planned in the Phase 2 widget plan. The prototype drew it as a full screen. Same total, shift list and *Add a shift for this day*. |
| Shift details | [design](design-comparison/shift_phase2.png) → [final](design-comparison/shift_final.png) | The coloured header card became a plain duration and earnings header. The same fields (start, end, paused, client/project, note, links) follow as label/value rows, with a new *Storage* row that says whether the shift is synced. Edit and Delete are unchanged. |
| Add manual shift | [design](design-comparison/manual_phase2.png) → [final](design-comparison/manual_final.png) | One date with start and end times became a start date-time and an end date-time, so overnight shifts (23:00 → 01:00) can be entered. Tags, note, links and the live earnings line are unchanged. |
| Settings | [design](design-comparison/settings_phase2.png) → [final](design-comparison/settings_final.png) | Grouped into Account, Earnings and Optional features. Cloud sync shows its real status with *Sync now*. *Appearance* (the app follows the phone's theme) and *Shift notifications* (Android's own permission and settings) have no separate rows. Export and App lock are marked *Not completed*. |
| Rate & currency | [design](design-comparison/rate_phase2.png) → [final](design-comparison/rate_final.png) | Matches the design: rate field, currency menu, earnings preview, *Save settings*. |
| Statistics (O1) | [design](design-comparison/statistics_phase2.png) → [final](design-comparison/statistics_final.png) | **Optional feature not completed.** The screen says so instead of showing charts or sample data. Export / Import and App lock (O2) do the same. |

Screenshots of every screen in dark mode, at three sizes and two text scales, are in
[`screens/`](screens/) and [`responsive/`](responsive/); the results are in
[FINAL_TEST_EVIDENCE.md](FINAL_TEST_EVIDENCE.md).
