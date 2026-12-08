# Workout & Progressive Overload Tracker (`gym_app`, app name "Overload")

## Purpose
Flutter (Android-first) app for logging gym sessions set by set, tracking progressive overload across Push/Pull/Legs, and analysing the data in a CRM-style metrics dashboard. All data is stored locally in SQLite. It is (1) a Mobile Apps class final project (requirements: data retention + a working app) and (2) a portfolio piece the owner will actually use in the gym.

## Class requirements (Final Project - Rev A, 80 pts)
Source: `Final_Project_-_Rev_A.pdf` (the owner calls these the "loose" requirements). Graded on: functionality and completeness, technical accuracy, code quality and documentation, professional polish, usability and presentation.

| Requirement | Status |
|---|---|
| At least 3 images (UI graphics, photos, logos or illustrations) | Done: `logo.png`, `home_header.jpg`, `about_hero.jpg` in `assets/images/`, plus a spare `empty_state.png` for later empty screens |
| At least one stateful widget, used meaningfully | Done (`SessionScreen`, `TemplateEditorScreen`, dialogs) |
| Navigation (routes / pages / screens) | Done |
| An About tab/page describing the app's purpose | Done: `lib/screens/about_screen.dart`, opened from the Drawer. Update its feature list as metrics and overload features land |
| Clear, intentional theme or purpose | Done (`lib/theme.dart`; progressive overload tracking) |
| At least TWO of: drawers, tabs, navigation bars, equivalent structures | Done: Drawer (`lib/widgets/app_drawer.dart`) and a TabBar in the Workouts hub. A second TabBar arrives with the Metrics dashboard (Step 7) |
| Data source (optional, encouraged) | Done: local SQLite |
| Visually polished, stable, appropriate to show an employer | Ongoing |
| Code cleanly formatted, readable and FULLY COMMENTED | **Partly done.** Doc comments added to `session_screen`, `dialogs`, `stepper_field`, `settings_screen`, `settings_provider`, `main`, `app_drawer`. Everything else needs the Step 10 pass: doc comment on every class and method, comments on non-obvious logic |

Submission is three separate items: (1) source code folder, unzipped, as for professional review; (2) screenshots OR a screen recording showing key screens, navigation, functional features and dynamic/interactive elements; (3) a single ZIP containing only the project directory (do NOT zip source and project together). Suggested: run `flutter clean` before zipping to drop `build/` and `.dart_tool/`.

The templates, overload and metrics work goes beyond these requirements. If time or tokens run short, the gaps above take priority over extra depth.

## Start here (new model or successor)
- **How the owner wants to work:** step by step. Explain each change. By default, tell the owner what to add/change and let them type it. When the owner says "write up clean files", deliver whole files (never fragments for data-layer code). Update this DEVLOG after each step. The owner is token-limited, so keep replies tight, and **keep enough room to rewrite this DEVLOG; say so before running low.**
- **Git:** the project is tracked on GitHub. Give the owner the commands at the right moments (see "Git workflow").
- **The assistant has no Flutter compiler.** Code is written blind; treat everything as untested until the owner confirms. Dart does not check SQL inside strings, so SQL typos only appear at runtime (two already happened). **Never guess repository/model names**: in Step 4 the guessed `createTemplate(t)` and `saveWorkoutAsTemplate` did not match the real `createTemplate(t, sets)` and `createTemplateFromWorkout`. Ask for a `grep -n` of the relevant file first.
- **The owner's UI files have diverged** from the versions generated in chat (restyled pages, `lib/theme.dart`). Before editing anything in `lib/screens/`, `lib/widgets/` or `main.dart`, ask for the current copy. Match the theme (see "Theme").
- **Dev machine:** Arch Linux + Hyprland. The Linux desktop target did not open a window (OpenGL context error), so run on the Android emulator (`emulator-5554`, "sdk gphone64 x86 64"). If desktop is ever needed: `GDK_BACKEND=x11` or `LIBGL_ALWAYS_SOFTWARE=1`.
- **DB code only runs at startup.** Use a full restart, not hot reload (also for new providers and `main.dart` changes). After a schema mistake, clear the app data on the emulator (desktop DB file: `.dart_tool/sqflite_common_ffi/databases/gym_tracker.db`).

## Git workflow (GitHub, added 2026-12-07)
**For the assistant:** the owner runs all Git commands. Give them as copy-paste blocks with real branch names, commit messages and file names filled in, at these moments without being asked:
| When | Give |
|---|---|
| Starting a roadmap step or fix | Branch |
| A runnable piece is delivered and the owner confirms it works | Add, commit, push |
| The whole step is confirmed and the DEVLOG is updated | Merge, delete branch |
| A milestone is done (end of Step 8, 9, 10; submission) | Tag |

Rules: **no `Co-Authored-By` or other AI attribution lines in commit messages** (owner's request, 2026-12-07); `master` always runs; one branch per step (`feature/8b-warmup`, `fix/snackbar`, `docs/readme`); commit messages are short and imperative ("Add warm-up flag to set input"); update the DEVLOG before the merge so it ships with the code. The remote is `origin` and the default branch is `master` (confirmed 2026-12-07; there is no `main`). Give multi-command blocks that stop on failure (join risky steps with `&&`), and never delete a branch before the merge is confirmed.

**Branch** (from an up-to-date, clean `master`)
```
git status
git switch master
git pull
git switch -c feature/8b-warmup
```
**Add, commit, push**
```
git status
git diff                      # review changes
git add -A                    # or: git add path/to/file
git status                    # check nothing private is staged
git commit -m "Add warm-up flag to set input"
git push -u origin feature/8b-warmup    # later pushes: git push
```
**Merge and clean up**
```
flutter analyze
flutter test test/metrics_test.dart test/seed_test.dart
git switch master
git pull
git merge --no-ff feature/8b-warmup -m "Merge 8b: warm-up flag"
git push
git branch -d feature/8b-warmup
git push origin --delete feature/8b-warmup
```
**Tag** (on `master`, after the merge)
```
git tag -a v0.8.0 -m "Step 8: muscles, warm-ups, body weight"
git push origin v0.8.0
```
Tags: `v0.8.0` (Step 8), `v0.9.0` (Step 9), `v1.0.0` (class submission).

**Fixing mistakes**
```
git restore path/to/file          # discard uncommitted edits (cannot be undone)
git restore --staged path/to/file # unstage, keep edits
git commit --amend                # fix the last commit, only if not pushed
git revert <hash>                 # undo a pushed commit safely
git merge --abort                 # back out of a conflicted merge
git log --oneline --graph --all   # see history
```
**Cautions**
- Never commit backup exports (personal training data), signing keys (`*.jks`, `key.properties`), `build/` or `.dart_tool/`.
- Do not force-push `master`.
- Git does not roll back the phone's database. Before running older code (an old branch or tag) after a schema change, back up and expect to clear app data.

## Product direction (current plan)
Main menu with three areas plus Settings (Drawer):
1. **Workouts** (hub with Start / Templates / History tabs)
- Start a blank workout per split, or from a saved **template** (planned sets the user ticks off, or edits to the actual weight/reps).
- Edit past workouts (date, split, notes, sets). Templates: create, edit, delete; "Save as template" from any past workout.
2. **Exercises**: the manager (add / rename / re-split / delete).
3. **Metrics**: CRM-style dashboard (next sections). The owner wants to spend the most time here.
4. **Settings**: Units (lb/kg), Appearance (System/Light/Dark), Training (weekly session target, default rep range for NEW exercises), Data (backup export/restore via clipboard). Planned: RIR cap (deferred by the owner, along with all further RIR rules).

## Overload coaching features (planned, tailored to Jeff Nippard's progressive overload teaching)
Sourcing note: the web research found secondary articles only, not his own videos/books. What they support: best hypertrophy gains come from finishing sets roughly 0-3 reps in reserve (RIR); progressive overload can come from adding reps (suits moderate/high rep ranges), adding load, or better technique/range of motion; double progression (add reps within a range, then add weight) is the standard way to apply it. **Do not hard-code specific numbers (e.g. weekly set targets) as "Nippard says"**; make them user-adjustable settings, and verify any attribution against his own material before putting it in the About screen or README.

Planned features:
1. **RIR per set**: optional "reps in reserve" stepper on the input card and edit dialog.
2. **Rep range per exercise** (e.g. 8-12) and a **next-session suggestion** in the session screen. Design intent (double progression): if every completed set of the last session hit the top of the range (and RIR, if logged, was at or above the target), suggest adding one weight step and restart at the bottom of the range; otherwise suggest one more rep per set up to the top. Shown next to the existing "Last: ..." hint.
3. **Overload KPIs** (Metrics): per-lift status (progressing / stalled / regressing from recent e1RM and load/reps changes), progression type per session (load up / reps up / neither), hard sets per week by split (sets at or below a user RIR cap; sets without RIR logged count as hard), share of sets logged at 0-3 RIR. CRM tie-in: a stalled lift is the churn risk of a lift.
4. **Schema v3** (one migration for all of it): `sets.rir INTEGER NULL`, `exercises.rep_min INTEGER NOT NULL DEFAULT 8`, `exercises.rep_max INTEGER NOT NULL DEFAULT 12`. Backup export already dumps whole tables, so older backups keep importing (missing columns take defaults). Update `Exercise`/`SetLog` models, exercise dialog (rep range), `_onCreate` and `_onUpgrade` (`oldVersion < 3`).

## CRM framing (important, easy to get wrong)
The owner defined **CRM = Customer Relationship Management**: a strategic process organisations use to manage, analyse and improve their interactions with customers, using data-driven insights and information systems that store and analyse customer data. (Earlier in the project "full CRM" was wrongly read as CRUD.) The metrics dashboard should read like a CRM analytics dashboard applied to the lifter's own data. This is a portfolio piece; the KPI cards are what demonstrate it.

| CRM concept | In this app |
|---|---|
| Customer | the lifter (single user) |
| Interaction / touchpoint | a completed workout session |
| Engagement | sessions per week vs a target |
| Retention | % of weeks in the period with at least one session |
| Churn risk | days since last session -> Active / At risk / Lapsed (per lift: stalled progress) |
| Lifetime value | lifetime volume, sets, reps, sessions |
| Segmentation | by split (Push/Pull/Legs) and by exercise |
| Activity timeline | session list + calendar heatmap |
| Records database | filterable table of every logged set, CSV export |

### KPI spec (Metrics dashboard)
Period selector: 7d / 30d / 90d / 1y / All. Each card shows its value and the change vs the previous period of equal length (no delta for "All"). Only completed sets and workouts that have at least one completed set count.
- **Engagement:** sessions in period; weekly consistency (avg sessions/week vs the weekly target from Settings, `SettingsProvider.weeklyTarget`, default 4).
- **Retention:** weekly retention rate; current streak (consecutive Mon-start weeks with at least one session, still alive through the end of the following week); longest streak.
- **Churn risk:** days since last session. Status thresholds (constants, tunable): Active <= 4 days, At risk 5-9, Lapsed >= 10.
- **Lifetime / value:** total volume (weight x reps), sets, reps, average session volume (period + lifetime).
- **Performance:** PRs set in period (a set whose estimated 1RM beats every earlier completed set of that exercise); best e1RM per lift (top 5) with trend.
- **Overload (new, needs schema v3 for RIR parts):** see "Overload coaching features" item 3.
- **Segmentation:** split balance (share of volume and sessions), top exercises by volume and frequency.
- **Charts:** weekly volume bars; e1RM over time for main lifts (lines); training calendar heatmap. Plan: `fl_chart`.
- **Data view:** all sets in a table (date, split, exercise, set #, weight, reps, e1RM) with search, filters (date, exercise, split), sort, and CSV export; plus the session timeline.
- Not tracked yet (possible later): workout duration (needs an end time), body weight, goals, muscle-group tagging.

## Status / roadmap
Step by step; each step is small and runnable.
- [x] Base app: models, SQLite repository, provider state, UI, lb/kg setting.
- [x] Owner restyled pages and added `lib/theme.dart`.
- [x] **Step 1 - Data layer v2** (confirmed 2026-11-30): DB v2 with `sets.completed`, `templates`, `template_sets`; migration; models; template CRUD; `completed = 1` filters; backup v2.
- [x] **Step 2 - Home menu** (confirmed 2026-11-30): `home_menu.dart` is the app entry; Resume banner when a workout is in progress.
- [x] **Step 2b - Requirements pass**: Drawer, About page, images, `assets:` in `pubspec.yaml`. In the project and since extended by the owner; not explicitly re-confirmed.
- [x] **Step 3 - Workouts hub**: `workouts_hub.dart` TabBar (Start / Templates / History), `HistoryList` with "Edit date & split", sessions pushed on top of the hub and pop themselves on Finish/Delete, shared `ActionCard`. Step 4 was built on it and works.
- [x] **Step 4 - Template builder/editor and Save as template** (done, 2026-12-01): `template_editor_screen.dart` (create/edit, sets grouped by planned set with weight/reps steppers, add set via exercise bottom sheet); provider `createTemplate`, `updateTemplate`, `saveWorkoutAsTemplate`, `templateSetsFor` (create/update/save return `false` on a name clash -> snackbar); History row menu has "Save as template". `home_shell.dart` deleted.
- [x] **Step 5 - Tick-off mode for planned sets** (delivered, awaiting confirmation): planned sets (`completed = 0`) show a checkbox and "planned"; ticking sets `completed = 1`; editing a planned set and saving also counts it as done; summaries and History volume count completed sets only (`_refreshWorkouts`, `_afterSetChange` use `onlyCompleted: true`); `finishWorkout` calls `deleteIncompleteSets` first, then discards the workout if nothing completed remains; Finish asks for confirmation when unticked sets remain. Safe to start workouts from templates now.
- [x] **Step 5b - Edit-set dialog steppers** (delivered, awaiting confirmation): new `lib/widgets/stepper_field.dart` (`StepperField`, shared with the session input card); `showEditSetDialog` now takes a required `weightStep`. Check that no other caller of `showEditSetDialog` exists (`grep -rn showEditSetDialog lib/`).
- [x] **Step 5c - Settings screen** (delivered, awaiting confirmation): `lib/screens/settings_screen.dart`, `lib/state/settings_provider.dart`, `main.dart` uses `MultiProvider` and `themeMode` follows the setting, `AppDrawer` has a required `onSettings`. The two manual edits (`home_menu.dart` passes `onSettings`; lb/kg `SegmentedButton` removed from `_StartTab`) were verified done in the pasted files on 2026-12-01. `unit` stays in `WorkoutProvider` (all weight conversion depends on it).
- [x] **Step 5d - Overload engine** (delivered, awaiting confirmation)
  - Part A: schema v3 (`sets.rir`, `exercises.rep_min`, `exercises.rep_max`) with `oldVersion < 3` migration; `Exercise`/`SetLog` models (`SetLog.copyWith(clearRir: true)` resets RIR; plain `rir: null` keeps it); `addSet(rir:)`; `addExercise(repMin:, repMax:)`; backup `version: 3`; new `lib/overload.dart` with `suggestNext(lastSession, exercise, stepKg:)` (double progression).
  - Part B: rep-range steppers in the exercise dialog and "8-12 reps" subtitle in the Exercises list; RIR stepper (optional, empty = not logged) in the session input card and edit-set dialog; RIR shown on set rows; "Try (add reps / add weight): ..." line under "Last: ..." which also drives `_prefill`.
  - **Not done (deferred by the owner):** RIR condition and RIR cap in the add-weight rule. Today the rule ignores RIR.
  - Existing exercises all start at 8-12; heavy compounds (Squat, Deadlift) probably want 5-8.
- **User-facing wording (changed 2026-12-07):** CRM terms were replaced on screen: Engagement -> Training frequency, Retention -> Consistency, Churn risk -> Days since last workout (Active / At risk / Lapsed -> On track / Slipping / Inactive), Lifetime -> All time, Segmentation -> Training mix. Code, comments and this DEVLOG keep the CRM names.
- [x] **Step 5e - Settings fleshed out** (delivered, awaiting confirmation): `SettingsProvider` gains `defaultRepMin`/`defaultRepMax` (keys `default_rep_min`, `default_rep_max`, clamped 1-50, min/max kept consistent); Settings screen has Training defaults and a Data section (copy backup / restore from clipboard with confirm); `showExerciseDialog` takes `initialRepMin`/`initialRepMax`, passed from both callers (`exercises_screen`, `session_screen`); the overflow menu was removed from `records_screen.dart`.
- [x] **Step 6 - Metrics engine** (confirmed): new pure-Dart `lib/metrics.dart` (`MetricSet`, `MetricsPeriod`, `computeMetrics(all, period, {now})` -> `Metrics`) plus `test/metrics_test.dart` (run `flutter test test/metrics_test.dart`; the assistant could not run it). Repository gets ONE query, `metricSets()` (all completed sets joined with workout + exercise, oldest first); all maths is in Dart, not SQL. Provider gets `metricsPeriod`, `metricSets`, `metrics`, `loadMetrics()`, `setMetricsPeriod()`. The dashboard must call `loadMetrics()` when it opens (metrics are not auto-refreshed after set edits).
  - Implemented: sessions/sets/reps/volume/avg session volume + PRs for the period, previous period and lifetime; weekly consistency; retention (active weeks / weeks in period); current and longest week streak (all time); churn status (Active <= 4 d, At risk 5-9, Lapsed >= 10); per-lift best e1RM, trend vs previous period, status (progressing >= +1%, regressing <= -3%, else stalled; "building" under 3 sessions) and full e1RM series; split balance; top exercises; progression type counts (load up / reps up / neither); share of RIR-logged sets at 0-3 RIR; 12-week volume bars; daily volume map for the heatmap.
  - PR rule: a workout's best e1RM for an exercise beats every EARLIER workout; a lift's first session is a baseline, not a PR.
  - Not implemented (deferred with the RIR cap): hard sets per week by split.
  - Compare `weeklyConsistency` with `SettingsProvider.weeklyTarget` in the UI. Weights in `Metrics` are kilograms: convert with `WorkoutProvider.fmtWeight/fmtVolume`.
  - Step 6 confirmed 2026-12-01: `flutter test test/metrics_test.dart` passes.
- [ ] **Step 7 - Metrics dashboard UI**, built tab by tab (`fl_chart` installed).
  - [x] 7a Shell + Overview (delivered, awaiting confirmation): `lib/screens/metrics_screen.dart` (period selector + TabBar Overview / Trends / Data; calls `loadMetrics()` after the first frame), `lib/screens/metrics_overview_tab.dart` (Engagement, Retention, Churn risk, Volume, Performance, Overload, Segmentation, link to Records), `lib/widgets/kpi_card.dart` (`KpiCard`, `KpiDelta.percent`). Metrics entry in the drawer and home menu now opens `MetricsScreen`; `RecordsScreen` is reached from the Overview "Records" card. Trends and Data are placeholders.
  - [x] 7b Trends tab (delivered, awaiting confirmation): `lib/screens/metrics_trends_tab.dart` with 12-week volume bars, e1RM line for one lift (chips pick from the 5 strongest lifts of the period; the line follows the selected period; needs 2+ sessions), and a 16-week calendar heatmap (plain widgets, no fl_chart). `metrics_screen.dart` swaps the Trends placeholder for `MetricsTrendsTab`. Written against fl_chart without checking the installed version: if the analyzer flags `FlGridData`/`AxisTitles`/`FlDotData` constructors, send the error.
  - [ ] 7c Data tab: all sets table with search/filters/sort, CSV export, session timeline. Update `about_screen.dart` feature list.
    - Note 2026-12-07: `lib/screens/metrics_data_tab.dart` exists in the project (it has a CSV copy snackbar) but this DEVLOG never recorded delivery. Confirm with the owner what it already covers before writing more.
- [ ] Step 7 - Metrics dashboard UI with a **TabBar** (Overview / Trends / Data): KPI cards, charts, data view.
- [ ] **Step 8 - Muscle groups, warm-ups, body weight log** (agreed 2026-12-07, see "Design decisions: Muscle groups / Warm-ups / Body weight log"). Schema v5 holds ALL of it in one migration; the UI lands in pieces:
  - [x] 8a-data (confirmed 2026-12-07): schema v5 (`exercise_muscles`, `exercises.equipment/bw_factor`, `sets.is_warmup`, `template_sets.is_warmup`, `body_weights`), `lib/muscles.dart`, `lib/data/seed_exercises.dart` (86 exercises: the owner's 43 + 43 starters), `Exercise` model, repository (`getExercises` returns muscle tags, `setExerciseProfile`, backup v5, `bw_factor` in the load maths). `test/seed_test.dart`.
  - [x] 8a-ui (confirmed 2026-12-07): `lib/screens/exercises_screen.dart` grouped by main muscle with an "Unassigned" group first; tune icon on each row opens `lib/widgets/exercise_profile_sheet.dart` (primary/secondary muscle chips, max 3 secondary, equipment chips, body-weight fraction for bodyweight lifts); a NEW exercise opens the sheet right after the name/split/reps dialog. `WorkoutProvider.setExerciseProfile(...)`; `effectiveWeight` now uses `bwFactor`. `dialogs.dart` and `utils.dart` unchanged (the old dialog builds a fresh `Exercise`, which is why `updateExercise` only writes name/split/reps/bodyweight).
  - [x] 8b Warm-up flag (confirmed and merged to `master` 2026-12-07; `test/warmup_test.dart`). Repository queries skip warm-ups except `metricSets()`, which returns them for the Data tab; `computeMetrics` filters them out. Template editor: tap a row to toggle warm-up. Original scope: toggle in the set input card, edit dialog and template sets; "W" rows; warm-ups excluded from volume, PRs, e1RM, weekly sets, "Try:" and "Last time". Needs `session_screen.dart`, `template_editor_screen.dart`, `set_log.dart` / `TemplateSet` (add `isWarmup`).
  - [x] 8c Body weight log (pushed 2026-12-07). **On screen it is called "Weight", not "Body"** (owner's rename; "Body" elsewhere in this DEVLOG means this entry): `lib/models/body_weight.dart`, `lib/screens/body_screen.dart` (log, edit weight, change date, delete), `lib/widgets/body_estimate_dialog.dart`; Body card on the home menu (not in the Drawer); repository body weight CRUD; provider `bodyKg` is now a getter (newest entry, else estimate, else 0); Settings body weight field and `body_kg` pref removed. No schema change.
    - Choices made at delivery: the estimate is asked on the home menu at launch when nothing is logged; prefs `body_estimate_kg` / `body_estimate_asked` (not in the backup). The estimate is kept, so it applies again if every entry is deleted.
  - [x] 8d Alternatives (pushed 2026-12-07): `lib/alternatives.dart`, `lib/widgets/swap_sheet.dart`, `test/alternatives_test.dart`; Swap in the live session and template editor. Only unticked sets move; reps kept; working weights from the new exercise's last session; warm-ups and never-logged exercises get 0, shown as "Set weight" / "No weight" (ticking opens the editor).
  - [ ] 8e Template targets (agreed 2026-12-07): starting from a template fills unticked working sets from `suggestNext` (no history: template values; extra sets repeat the last suggestion; warm-ups keep template values; the template is never changed). A "Deload day" switch at the top of a template workout (off by default) uses template values instead, and deload workouts are skipped by "Last:" and "Try:" (still in History and Metrics). Needs schema v6 (`workouts.template_id`, `workouts.is_deload`), backup version bump, `app_database.dart`, `models/workout.dart`.
  - Original 8d scope. Alternatives: "Swap" sheet on an exercise in a live workout or a planned template set, ranked by muscle overlap, filterable by equipment (see Design decisions).
- [ ] **Step 9 - New metrics** (after Step 8): 9a exercise detail screen (e1RM, top weight, session volume, rep-range PR table, PR timeline); 9b weekly sets per muscle group with a target band (Settings, default 5-20, no on-chart dragging); 9c session duration and day-of-week charts; 9d strength standards (needs body weight).
- [ ] **Step 10 - Final polish and submission** (was Step 8) (the rubric grades this, do not skip): full commenting pass (doc comment on every class/method in all files not yet covered), `dart format .`, `flutter analyze` clean, remove unused code (`copyWorkout`), README with screenshots, app icon, screenshots or screen recording, `flutter clean` before zipping.
- [ ] Replace the default `test/widget_test.dart` (references `MyApp`).

### Known follow-ups
- **After the v5 data layer (2026-12-07):** (Fixed in 8a-ui: `effectiveWeight` now multiplies body weight by `bwFactor`.) The Edit dialog still only edits name/split/reps/bodyweight; equipment, `bw_factor` and muscles are edited in the tune sheet. Migration re-adds starter exercises that are in the seed but missing from the phone (the owner had deleted Incline Dumbbell Press, Overhead Press, Dips and Triceps Pushdown from the original starters; the seed has Tricep Pushdown): delete any unwanted ones in Exercises. Guessed equipment to check: Tricep Superset (cable), Bottom Half Preacher Curl (dumbbell), Chest Supported Row (dumbbell), Press Around (cable), Glute Ham-Raise (machine).
- Exercise delete is also blocked by templates; the snackbar in the exercises screen only mentions logged sets.
- The "Add set N" label and `_prefill` in `session_screen.dart` count planned sets when numbering (cosmetic).
- `templateSetsFor` in `workout_provider.dart` may still have a leftover `// ASSUMED repo method` comment: delete it if present (the method is confirmed).
- `copyWorkout()` stays in the repository but is unused by the UI. `copyWorkout` inserts sets without `rir`; irrelevant while unused, but delete it in Step 10.
- Unit and settings preferences (including the body weight estimate) are not part of the backup. Restoring a backup without `body_weights` clears the log.
- **Bug fixed 2026-12-07:** `init()` in the provider still had the old 4-hour auto-resume after the first Resume edit; the Unfinished card never got an id. Replaced by the prefs-based `unfinishedWorkoutId`.
- Backup is clipboard JSON; real files (`share_plus` + `file_picker`) would look more polished for the demo.
- Check no other caller of `showEditSetDialog` is missing `weightStep` (`grep -rn showEditSetDialog lib/`).
- Suggested weights are last weight + one step converted through kg; if the UI ever shows values like 139.99, inspect `formatWeight` in `utils.dart`.
- Template sets carry no RIR (targets are reps/weight only).
- **Template builder is tedious (owner feedback, 2026-12-02, tested on a real phone):** building a template from scratch should feel as smooth as building a workout in `SessionScreen` (exercise picker + weight/reps steppers, prefilled from the last session, one-tap add). Idea to address later: reuse the session input card / logging flow for the editor instead of the current add-set bottom sheet. Needs the current `template_editor_screen.dart` before editing.

## improvements
- [x] add a timer for the workout duration (delivered 2026-12-07, awaiting confirmation: live timer on the active session, duration on History rows and finished sessions; `workouts.ended_at`)
- [x] If a workout is finished and the app is opened again within 4 hours don’t automatically resume workout. (done 2026-12-07, see "Resume rule")
- [x] Don’t automatically resume an incomplete workout. Ask the user first (done 2026-12-07: Unfinished card with Resume / Discard on the home menu)
- [x] A setting to control the default step increment (done 2026-12-07: Settings > Training > Weight step, per unit)
- [x] Decide how to handle body weight exercises (delivered 2026-12-07, awaiting confirmation: see "Bodyweight" under Design decisions)
- [ ] Fine tune the exercise value list (starter list expanded to 86 on 2026-12-07)
- [ ] Exercise alternatives when equipment is busy (step 8d)
- [x] Template naming doesn’t auto capitalize (done 2026-12-07: `textCapitalization.words` on the editor name field; the "Save as template" text dialog in `dialogs.dart` still uses `.sentences`)
- [x] Change the images (done 2026-12-07: flat blue/off-white art matching `logo.png`; see Changelog)
- [ ] Add an initial sign in screen to keep track of users.
- [ ] Add a remote database
- [x] Snack bar needs to go away faster (done 2026-12-07: every `SnackBar` has `duration: 2s` and `persist: false`; newer Flutter keeps snackbars with an action on screen unless `persist: false`. **Add both to any new SnackBar.**)
- [ ] Ability to add different splits other than PPL


## Architecture / repo layout
```
lib/
  main.dart                  app root (ffi init on Linux/Windows, MultiProvider, theme + themeMode)
  theme.dart                 owner's theme (see below)
  muscles.dart               Muscle + Equipment enums, primary/secondary set weights (1.0 / 0.5)
  utils.dart                 WeightUnit (lb/kg), formatWeight/formatVolume, kSplits, splitIcon
  models/                    exercise, workout, set_log, workout_template (+ TemplateSet), body_weight
  data/app_database.dart     schema, migrations, applySeedTags (muscle tags by exercise name)
  data/seed_exercises.dart   the 86 starter exercises with muscles, equipment, body-weight fraction
  data/workout_repository.dart  ALL SQL lives here
  state/workout_provider.dart   ChangeNotifier; unit conversion helpers; active workout; templates
  overload.dart              suggestNext(): double-progression suggestion from last session + rep range
  metrics.dart               pure-Dart KPI engine: computeMetrics(sets, period) -> Metrics (unit tested)
  state/settings_provider.dart  theme mode, weekly target, default rep range (shared_preferences)
  widgets/exercise_profile_sheet.dart  muscles / equipment / body-weight fraction bottom sheet
  widgets/body_estimate_dialog.dart  one-time body weight estimate question
  widgets/dialogs.dart       confirm / text / exercise / edit-set (stepper) dialogs
  widgets/stepper_field.dart -/+ numeric field shared by session screen and edit-set dialog
  widgets/action_card.dart   shared tappable card (menu + hub)
  widgets/app_drawer.dart    navigation drawer (presentational; callbacks come from HomeMenu)
  screens/                   home_menu (entry), workouts_hub (Start/Templates/History tabs),
                             template_editor_screen, session_screen, history_screen (HistoryList),
                             records_screen, exercises_screen, body_screen, settings_screen, about_screen
assets/images/               logo.png, home_header.jpg, about_hero.jpg, empty_state.png (project root)
```
Dependencies: `sqflite`, `sqflite_common_ffi` (desktop dev only), `path`, `provider`, `intl`, `shared_preferences`; planned: `fl_chart`.

### Theme (`lib/theme.dart`, owner-written)
Single accent `kAccent` (0xFFE8590C) on neutral surfaces, `kRadius = 14`, `buildTheme(Brightness)` (Material 3, custom card/input/button/dialog/nav themes), plus reusable `SectionHeader(text)` (small uppercase label) and `IconBadge(icon)` (tinted rounded square). New UI should use these and `Theme.of(context).colorScheme` tokens rather than hard-coded colors.

## Schema (version 5)
```
exercises(id, name UNIQUE NOCASE, default_split, rep_min INTEGER DEFAULT 8, rep_max INTEGER DEFAULT 12,
          bodyweight INTEGER NOT NULL DEFAULT 0, bw_factor REAL NOT NULL DEFAULT 1.0,
          equipment TEXT NOT NULL DEFAULT 'other')
exercise_muscles(id, exercise_id -> exercises CASCADE, muscle TEXT, role 'primary'|'secondary',
                 UNIQUE(exercise_id, muscle))
body_weights(id, date INTEGER epoch ms, weight_kg REAL)
workouts(id, date INTEGER epoch ms (start), split_name, notes, ended_at INTEGER NULL)
sets(id, workout_id -> workouts CASCADE, exercise_id -> exercises RESTRICT,
     set_number, reps, weight REAL (kg), completed INTEGER DEFAULT 1, rir INTEGER NULL,
     is_warmup INTEGER NOT NULL DEFAULT 0)
templates(id, name UNIQUE NOCASE, split_name, notes)
template_sets(id, template_id -> templates CASCADE, exercise_id -> exercises RESTRICT,
              set_number, target_reps, target_weight REAL (kg), is_warmup INTEGER NOT NULL DEFAULT 0)
```
Migration v1 -> v2 (`onUpgrade`): `ALTER TABLE sets ADD COLUMN completed ... DEFAULT 1` (all existing sets count as performed) + create the two template tables. Existing user data is preserved.
Migration v2 -> v3: `ALTER TABLE sets ADD COLUMN rir INTEGER`; `ALTER TABLE exercises ADD COLUMN rep_min/rep_max INTEGER NOT NULL DEFAULT 8/12`. `rir` NULL = not logged.
Migration v3 -> v4: `ALTER TABLE workouts ADD COLUMN ended_at INTEGER`; `ALTER TABLE exercises ADD COLUMN bodyweight INTEGER NOT NULL DEFAULT 0`; Pull-Up and Dips are flagged `bodyweight = 1`. `ended_at` NULL = in progress or logged before v4 (no duration shown).
Migration v4 -> v5: adds `exercises.equipment`, `exercises.bw_factor`, `sets.is_warmup`, `template_sets.is_warmup`, creates `exercise_muscles` and `body_weights`, then `AppDatabase.applySeedTags(insertMissing: true)` matches `kSeedExercises` to existing exercises BY NAME: untagged matches get muscles, equipment and `bw_factor` (an existing `bodyweight = 1` is never cleared; name, split and rep range are never changed), missing starters are inserted, custom exercises stay untagged ("Unassigned"). Safe to run twice. Existing sets all stay `is_warmup = 0`. Backup export is `version: 5`; a backup without `exercise_muscles` is tagged from the seed by name after import (nothing new added). The migration was checked in SQLite against the owner's real export (43 exercises -> 87 with one custom, 86 tagged); the Dart itself has not been compiled by the assistant.

## Design decisions
- **Double progression** (`lib/overload.dart`): if every completed set of the last session reached `rep_max`, suggest +1 weight step and restart at `rep_min`; otherwise same weight and +1 rep per set, capped at `rep_max`. Weights in the suggestion are kg internally. RIR is not part of the rule yet.
- **Default rep range** (Settings) only pre-fills the New exercise dialog; it never rewrites existing exercises.
- **One row per set**, not per exercise: overload tracking needs each set (135x8, 135x8, 135x6).
- **Separate `exercises` table**, logs reference `exercise_id`; name unique + case-insensitive so "bench" and "Bench" can't split records.
- **`sqflite`** over Hive/shared_preferences: needs relational queries (max per exercise, last session).
- **Dates** stored as epoch milliseconds.
- **Weights are stored in kilograms**; lb/kg is a display/input preference (`weight_unit` in `shared_preferences`, default lb), converted only in `WorkoutProvider` (`fmtWeight`, `fmtVolume`, `fromDisplay`, `toDisplay`, `weightStep`). The unit is now changed from the Settings screen. Editing a set without touching the weight field keeps the stored value exactly (no rounding drift). +/- step is 5 lb or 2.5 kg.
- **Planned vs completed sets:** a workout started from a template contains planned sets (`completed = 0`); ticking one (or editing and saving it) makes it real. Everything that measures performance (records, volume, "Last time" hint, all metrics) counts only `completed = 1`, so unfinished plans can never create fake PRs. Finishing a workout deletes unticked planned sets. This is why "copy last workout" was rejected in favour of templates.
- Foreign keys are ON: deleting a workout cascades to its sets, deleting a template cascades to its template sets, deleting an exercise that is used anywhere is blocked.
- All SQL lives in `WorkoutRepository`; widgets never touch the database.
- **Resume rule (changed 2026-12-07):** the in-progress workout id is saved in `shared_preferences` (`active_workout_id`) when a workout starts and cleared on finish, delete and restore. On launch a saved id becomes `WorkoutProvider.unfinishedWorkoutId` (NOT active); `HomeMenu` shows an "Unfinished workout" card with Resume (`resumeUnfinished()`) and Discard (`discardUnfinished()`, confirmed). The old 4-hour rule is gone. Starting a new workout clears `unfinishedWorkoutId`; the old unfinished workout then stays in History as logged.
- **Bodyweight (2026-12-07; where body weight comes from was replaced in 8c, see the body weight log bullet):** `exercises.bodyweight = 1` means a set's `weight` is the ADDED load (0 = plain body weight). The lifter's body weight is `WorkoutProvider.bodyKg` (prefs `body_kg`, set in Settings > Training, kg). The repository adds it in SQL (`metricSets/personalRecords/volumeHistory(bodyKg:)`: `weight + CASE WHEN e.bodyweight = 1 THEN bodyKg`), so `lib/metrics.dart` needs no special case. UI: `WorkoutProvider.isBodyweight`, `effectiveWeight(SetLog)`; session shows "BW" / "BW +25 lb", stepper label "Added weight". Overload suggestions work on added weight. `lib/overload.dart` unchanged. Body weight changes recompute history retroactively (no body-weight log). Body weight is not in the backup. Data tab and Records show total load (body + added) for these lifts.
- **Muscle groups (agreed 2026-12-07):** 11 groups: Chest, Back, Shoulders, Biceps, Triceps, Forearms, Quads, Hamstrings, Glutes, Calves, Abs. Each exercise has 1+ primary muscles (a set counts 1.0 toward each) and up to 3 secondary (0.5 each), constants in `lib/muscles.dart`. Back is one group (traps, rear-delt rows included); rear-delt work (face pulls, reverse pec dec, reverse fly) counts as Shoulders with Back secondary. Deadlift and Sumo Deadlift are tagged Glutes (+ Hamstrings for conventional) primary. `Exercise.primaryMuscles/secondaryMuscles` are filled by the repository, not columns. `updateExercise` writes only name/split/reps/bodyweight; equipment, `bw_factor` and muscles are written by `setExerciseProfile`, so an older dialog can never wipe them.
- **Splits vs muscles (agreed 2026-12-07):** the split (Push/Pull/Legs) stays a label on a WORKOUT or TEMPLATE (what today is for); muscle group is a property of the EXERCISE. Analytics move from "by split" to "by muscle". `exercises.default_split` stays as the picker filter for now. Later rework: user-defined splits, each a set of muscle groups (also covers the "splits other than PPL" TODO).
- **Warm-ups (agreed 2026-12-07):** `is_warmup` on sets and template sets. UI: toggle on the input card, edit dialog and template sets; warm-up rows show "W" and are dimmed; working sets are numbered 1, 2, 3 on their own (display only, `set_number` still orders everything). Warm-ups are excluded from volume, PRs, e1RM, weekly muscle sets, progression type, the "Try:" suggestion and "Last time", but stay visible in History and the Data tab. Existing sets migrate as working sets; the owner flags old ramp-ups once in History.
- **Body weight (updated 2026-12-07, supersedes the "Bodyweight" bullet below where they differ):** `bw_factor` per exercise is the fraction of body weight counted as load: 1.0 pull-ups, chin-ups, dips; 0.64 push-ups (about 64% of body weight is pushed in a standard push-up); 0.5 inverted rows (rough); 0.0 for hanging leg raise, crunch, ab wheel and back extension, where body weight is not a useful load (they still show "BW" and log added weight only). SQL load = `weight + bodyKg * bw_factor` for `bodyweight = 1` lifts. Many apps count only the added load; this app counts effective load so e1RM and strength standards are comparable.
- **Body weight log (agreed 2026-12-07, UI in step 8c):** new `body_weights` table; a Body entry on the home screen (not asked on every workout). Bodyweight lifts ALWAYS use the NEWEST entry (retroactive, like today). With no entries the user is asked once for an ESTIMATE: it is not logged, it is stored as the default and used until a real weight is logged. If they skip the prompt it is not shown again and bodyweight lifts count added load only. The Settings body weight field and `body_kg` pref are removed (owner will re-enter after the update); body weights are included in the backup.
- **Weekly sets per muscle (agreed 2026-12-07):** target band default 5-20 sets per muscle per week, adjustable only in Settings (min and max). Secondary muscles count 0.5 per set; warm-ups excluded. Per-muscle bands and an on-chart drag handle are possible later.
- **Alternatives (agreed 2026-12-07, step 8d):** when a machine is busy, an exercise (live workout) or planned template set offers a "Swap" list of exercises that train the same muscles, using weighted overlap of the muscle tags (sum of the smaller weights / sum of the larger), requiring a shared primary muscle, previously-logged exercises first, with equipment filter chips (default: hide the original's equipment, e.g. no cable). Open: what a swap does to planned sets (keep reps, clear weights?).
- **Timer (2026-12-07):** `Workout.endedAt` is set by `finishWorkout`; `Workout.duration` is null without an end time. Elapsed time on the live session is `_ElapsedTimer` (1 s ticker). Editing a workout's date in History shifts `ended_at` by the same amount so the duration is kept. Duration is not yet a Metrics KPI.
- **Weight step (2026-12-07):** `WorkoutProvider.weightStep` = user's choice per unit (`_steps`, prefs keys `step_lb` / `step_kg`), default 5 lb / 2.5 kg. Choices come from `WorkoutProvider.stepChoices(unit)` (lb 1/2.5/5/10, kg 0.5/1/2.5/5). All +/- buttons and the overload suggestion read `weightStep`.
- Dismissible gotcha: lists are updated before the async delete finishes so a swiped row leaves the tree in the same frame.
- Template name clashes (UNIQUE NOCASE) surface as a `false` return from the provider, shown as a snackbar, never a crash.
- Backup/restore is JSON via the clipboard (no extra dependencies). Export is `version: 3` (includes templates, RIR and rep ranges); v1 and v2 backups still import (missing columns take defaults). The export/restore buttons now live in Settings > Data. Swap in `share_plus` + `file_picker` for real files later.

## Issues we've run into
- `flutter run -d linux` crashed: "databaseFactory not initialized". `sqflite` has no desktop support; fixed with `sqflite_common_ffi` and `databaseFactory = databaseFactoryFfi` in `main()` for Linux/Windows only. (If the system library is missing: `libsqlite3-dev` on Debian/Ubuntu; Arch ships `sqlite`.)
- Linux window never opened on Arch + Hyprland: "Failed to create OpenGL context" (GTK theme warnings are harmless noise). Use the Android emulator.
- SQL typos (stray comma in `CREATE TABLE sets`; `ORDER BY na,e`) crashed DB creation / the first query. Not caught by the analyzer.
- Step 4 compile errors from guessed names (`sets:` on `WorkoutTemplate`, one-argument `createTemplate`/`updateTemplate`, `saveWorkoutAsTemplate` on the repository), plus errors from the unused `home_shell.dart` after `HistoryScreen` was removed. Fixed by matching the real signatures and deleting `home_shell.dart`.
- Android emulator logs "Skipped N frames" and "Width is zero" on first debug launch: normal.

## Context
- **Framework:** Flutter (Dart) in Android Studio; owner edits in Neovim/LazyVim on Arch.
- **Target:** Android (SDK 36, NDK 28.2.13676358), tested on `emulator-5554`; physical-device test still to do.
- **Persistence:** local SQLite, no backend.

## Future ideas
Rest timer; goals per lift; per-muscle target bands; user-defined splits built from muscle groups; deload/mesocycle tracking; muscle body diagram (skipped: large effort); real file export/import; optional sync (self-hosted backend or Google Drive).

## Changelog
- 2026-11-23: Plan; per-set data model with `exercises` table; models, DB helper, repository; full UI; lb/kg preference with kg storage; desktop ffi fix.
- 2026-11-24: New direction agreed (main menu, templates, CRM-style metrics dashboard).
- 2026-11-30: Owner restyled UI + `lib/theme.dart`. Step 1 delivered: DB v2, templates, `completed` flag. DEVLOG rewritten with CRM framing, KPI spec and roadmap.
- 2026-11-30: Step 2 delivered (main menu). Steps 1-2 confirmed. Class requirements added. Step 2b delivered: Drawer, About page, images.
- 2026-11-30: Step 3 delivered: Workouts hub (TabBar), body-only History list with date/split editing, `ActionCard`, template methods in `WorkoutProvider`.
- 2026-12-01: Step 4 delivered and working: template editor, Save as template from History; `home_shell.dart` removed.
- 2026-12-01: Step 5 delivered: tick-off mode for planned sets, completed-only summaries, Finish confirmation. Step 5b: shared `StepperField`, edit-set dialog with -/+ buttons, doc comments added to touched files.
- 2026-12-01: Direction added: Nippard-style overload coaching (RIR, rep ranges, next-session suggestion, overload KPIs, schema v3) and a Settings screen. Step 5c delivered: Settings screen, `SettingsProvider`, `MultiProvider` in `main.dart`, Drawer entry; two manual edits (`home_menu.dart`, `workouts_hub.dart`) pending.
- 2026-12-01: Manual edits confirmed done. Step 5d part A delivered: schema v3, models, `addSet`/`addExercise` params, backup v3, `lib/overload.dart`. Part B delivered: rep range in exercise dialog and list, RIR stepper (input card, edit dialog, set rows), "Try:" suggestion driving prefill. RIR rule/cap deferred.
- 2026-12-01: Step 5e delivered: Settings default rep range (new exercises only) and Data section (backup export/restore); backup removed from the Records menu. DEVLOG brought up to date; next is Step 6 (Metrics queries).
- 2026-12-01: Step 6 delivered: `lib/metrics.dart` engine, `test/metrics_test.dart`, `metricSets()` repository query, metrics state in `WorkoutProvider`. Next is Step 7 (dashboard UI, needs `fl_chart`).
- 2026-12-01: Step 6 tests pass. Step 7a delivered: `MetricsScreen` shell (second TabBar), Overview tab, `KpiCard`; Metrics entry points switched from `RecordsScreen` to `MetricsScreen`.
- 2026-12-02: App running on the owner's phone (built via Xcode). Feedback logged in Known follow-ups: template builder from scratch is too tedious, to be redesigned like the workout logging flow.
- 2026-12-02: Step 7b delivered: Trends tab (weekly volume bars, e1RM line, calendar heatmap).
- 2026-12-07: New flat art (blue `#30A9DE` / off-white `#EDEAE9` + darker `#2797C8`, matching `logo.png`, no text): `home_header.jpg` (barbell on circle), `about_hero.jpg` (rising bars), `empty_state.png` (transparent). The home banner still overlays white text on the left of `home_header.jpg`; check legibility. Improvements batch 2: snackbar duration and `persist: false`, template name capitalisation. Batch 1: unfinished-workout prompt (provider fields/methods + `HomeMenu` card), confirmed working. Batch 3: weight step setting, confirmed working.
- 2026-12-07 (later): Schema v4: `ended_at` + `bodyweight`. Live workout timer and durations. Bodyweight exercises (dialog switch, Settings body weight, BW display, load maths in SQL). Metrics wording de-jargoned. Provider `init()` resume bug fixed. All awaiting confirmation. Next: Step 8 (commenting pass, analyze, README, screenshots); 7c Data tab status to confirm (`metrics_data_tab.dart` exists with search/filters/sort/CSV/timeline, `about_screen.dart` list updated for the new labels).
- 2026-12-07 (planning): Agreed with the owner: muscle groups (primary 1.0 / secondary 0.5), warm-up flag, dated body weight log with estimate flow, bodyweight fractions, weekly sets per muscle with a 5-20 band in Settings, exercise detail screen, duration and day-of-week charts, strength standards, alternatives when equipment is busy. Roadmap: Step 8 (muscles, warm-ups, body weight), Step 9 (new metrics), Step 10 (final polish, was Step 8).
- 2026-12-07 (8a-ui): Exercises screen grouped by muscle, profile bottom sheet, provider `setExerciseProfile`, `effectiveWeight` uses `bwFactor`. Awaiting confirmation.
- 2026-12-07 (8a-data): Schema v5 + seed list (86 exercises, owner's 43 verbatim), `muscles.dart`, `Exercise` model, repository changes, backup v5, `test/seed_test.dart`. Migration logic verified in SQLite against the owner's export. Awaiting confirmation (`flutter test test/seed_test.dart`, then a full restart; the phone DB migrates in place, back up first from Settings > Data).
- 2026-12-07: Owner confirmed 8a (data and UI) works. Project now tracked on GitHub; added "Git workflow". Next: 8b warm-up flag (needs current `session_screen.dart` and `template_editor_screen.dart`).
- 2026-12-07 (8b): Warm-up flag delivered: models, repository, provider, metrics, edit dialog, session screen, template editor, Data tab (CSV gains a `warmup` column).
- 2026-12-07: 8b merged to `master`. Default branch is `master`, Git workflow corrected. Next: 8c body weight log (needs current `home_menu.dart`, `settings_screen.dart`).
- 2026-12-07 (8c): Body weight log delivered and pushed; the owner calls the entry "Weight" instead of "Body". Next: 8d alternatives (needs current `session_screen.dart`, `template_editor_screen.dart`).