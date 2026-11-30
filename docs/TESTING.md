# Sol testing guide

Every push runs the rules and the tests on GitHub. Releases are only made by hand.
Run them yourself first. A release with a failing test is never pushed.

## Setup

- Godot 4.4.1 editor for Linux: `Godot_v4.4.1-stable_linux.x86_64` from the Godot releases page. In these docs it's `$G`.
- The Godot project is `game/`. Import it once: `cd game && $G --headless --import --path .`
- Optional, for the real fonts in screenshots: download Switzer and Tanker from Fontshare into `game/assets/fonts/ext/` (the CI step in `.github/workflows/android.yml` shows how). Never commit them.
- Optional, to build the APK yourself (the home screen widget needs a gradle build): the 4.4.1 export templates, JDK 17 and the Android SDK (platform 34, build-tools 34) set in Godot's editor settings, then `tools/android_overlay.sh` and `$G --headless --export-release "Android" build/Sol.apk` in `game/`. Sign with a throwaway key through `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`, never the real one. Check with `aapt dump xmltree build/Sol.apk AndroidManifest.xml | grep SolWidget`.

## Fit test

`tests/fit_test.gd` opens every screen and the main pop-ups in a rich late game (huge numbers, long names) at the phone's 390 px width, and fails if any text is cut off ("...") or sits off screen. It checks itself with a planted too-long line. Fix by shortening the text or letting it wrap, never by shrinking the font.

## Every screen size

One list holds every size Sol is checked on: `game/tests/devices.json` (in dp): phones from 360 x 640 to 480 x 1040, foldables (cover 280 x 653, inner 673 x 841, 884 x 1104, 802 x 802), tablets from 600 x 960 to 1600 x 900 both ways up, phones held sideways, and split-screen or free windows. Each entry has a `group`: `phone`, `fold`, `tablet`, `land` or `split`. Add a size there and both tools below pick it up.

Preview all sizes with one command (needs `xvfb-run` and Pillow):
```
tools/shots.sh --devices /tmp/sol-devices                 # every size: about 5 min each, two at once
tools/shots.sh --devices /tmp/sol-devices --only phone,tablet
tools/shots.sh --devices /tmp/sol-devices --only fold-inner --dp-scale 2.625
```
It writes every screen per device (`<dir>/<device>/*.png`) and one contact sheet of the key screens per device (`<dir>/sheets/<device>.png`). Look over the sheets after any layout change. `--dp-scale k` renders each device at k pixels per dp (sharp, like a real phone); the default 1 renders at the dp size. `--jobs N` sets how many render at once (default 2; on a busy machine more at once catches screens mid-slide). All 22 sizes take about an hour, so use `--only` while working. Plain `tools/shots.sh <dir>` is unchanged (390 x 844).

The device test, `tests/devices_test.gd`, runs in check_all (lane `e`) and CI:
```
$G --headless --path . -s res://tests/devices_test.gd
$G --headless --path . -s res://tests/devices_test.gd -- --only=phone,fold-inner --dp-scale=2.625
```
For every size it opens each tab, five pushed pages and a trade sheet in a rich late game and checks: the size class, rail, columns and detail pane fit the window (two panes never under 480 high, columns at least 280 wide, no rail on an upright compact phone); nothing sits off the page area or under the rail; no text is cut off; no button is under 48 units; the page area and tab bar sit inside the safe area; every tab is on screen. Then the size-class edges (599/600, 839/840, 1199/1200 dp, with room for hysteresis) and a resize sequence (upright, sideways, split, unfolded, back) that must keep the open page, its scroll position and an open sheet. It checks itself with a planted small button, an off-screen button and a cut-off line.

Problems on `phone` and `land` sizes fail the suite; on other sizes they print `WARN` until the all-screens work is in. Then set `STRICT_ALL = true` at the top of the test. Checks that need screens laid out in dp say `SKIP` or `WARN` until then. Safe-area checks only bite when insets are set (they are zero off a phone).

Rule R14 (`tools/check_rules.py`): page code must not read `Kit.landscape` for layout (use `Kit.wide`, `Kit.cols`, `AdaptiveCols` or `Kit.rail`) or set a content width over 400 as a number (use `Kit.column_width()` or `Kit.sheet_width()`; mark a real exception `# width-ok`). It only warns (a count; `python3 tools/check_rules.py -v` lists the places) until the pages are moved over; then set `R14_FAIL = True`.

## One command

`SHOT_LAND=1 tools/shots.sh <dir>` renders every screen in landscape (844 x 390). `fit_test -- land` and `landscape_test` check every screen sideways (both run in check_all and CI); `casino12_test`, `scroll_test` and `smoke_test` include landscape and live-rotation checks.

`tools/check_all.sh` runs the rules and every suite (14 suites, 15 runs: `fit_test` runs upright and sideways) in 5 parallel lanes, each in its own copy of the game and user folder, about 4 minutes. Lane `e` is the device test. A full pass is remembered by the tested files' tree id, so `tools/release.sh` skips the local run for exactly those files. `--quick` runs rules, smoke and the touch test. `tools/shots.sh` renders the screenshots. `tools/release.sh` checks, pushes and waits for the build.

## The checks

| Check | Command (from `game/` unless noted) | What it covers | Time |
|---|---|---|---|
| Rules | `python3 tools/check_rules.py` (repo root) | R1 to R14 in CLAUDE.md (R14 only warns for now) | 1 s |
| Smoke | `$G --headless --path . -s res://tests/smoke_test.gd` | Every system, every page builds, saves, migrations, exploits, update flow, storage limits | 15 s |
| Stress | `$G --headless --path . -s res://tests/stress_test.gd` | Spam buying, odd input, clock going backwards, a year away, huge numbers | 10 s |
| Touch | see below | Scrolling over buttons, wobbly taps, chart drags, sheets, the trade slider, typing an amount, the Lock sheet | 20 s |
| Market | `market_test.gd -- 20` | 20 simulated days of prices: drift, news, fair value | 20 s |
| Fit | `fit_test.gd` (and `-- land`) | Every screen and pop-up at 390 px (and 844 x 390): nothing cut off or under 13 px | 40 s |
| Landscape | `landscape_test.gd` | Every screen sideways, live rotation | 20 s |
| Devices | `devices_test.gd` | Every size in `tests/devices.json`: tabs, key pages and a sheet; size classes, breakpoints, a resize sequence | 70 s |
| Casino | `casino_test.gd`, `forge_test.gd` | Game maths: payback over many rounds, jackpot, caps | 30 s |
| Casino UI (touch) | `tables_ui_test.gd`, `slots_ui_test.gd`, `forge_ui_test.gd`, `casino12_test.gd` | Every game's buttons by touch, the shared layout, fast double taps on every one-shot button (one round, one charge) | 60 s |
| Bank UI (touch) | `bank_ui_test.gd` | Savings, loans and fixed terms by touch | 15 s |
| Pacing | see BALANCE.md (`SIM_REBIRTH=rate` for rebirths) | Days to each milestone | 5 min |
| Screenshots | see below | How every page looks | 1 min |

Touch test (the phone has a touchscreen, so this must run as one):
```
printf '[input_devices]\n\npointing/emulate_touch_from_mouse=true\n' > override.cfg
$G --headless --path . -s res://tests/scroll_test.gd
rm override.cfg
```

Market fairness (8 seconds; CI runs it):
```
$G --headless --path . -s res://tests/market_test.gd -- 20
```

Screenshots of a mid-game save, every tab, sheets and popups:
```
xvfb-run -a -s "-screen 0 1280x1024x24" $G --path . --rendering-driver opengl3 \
  --resolution 390x844 -s res://tests/screenshot.gd -- /some/output/folder
```
Rebirth: shots 33 (tree) and 34 (a node). Trade pop-ups are shots 09e (sell), 09f (convert), 09g (buy) and 09h (lock); 31 shows the miner rack.
README pictures live in `docs/screenshots/readme/`. Render the screens at twice the size (`SHOT_SCALE=2 tools/shots.sh <dir>`, and with `SHOT_LAND=1` for sideways), then run `python3 tools/frame_shots.py <upright dir> <sideways dir>`: it puts each one in a plain phone frame with a shadow and builds `hero.png`. The list of screens is at the top of that script. Do this when one of those screens changes.

Lines saying `Identifier not found: Game` at the start are harmless (scripts compiling before the autoloads load).

## Writing tests

- Tests are `SceneTree` scripts. Get the game with `root.get_node("Game")`, the UI kit with `root.get_node("Kit")`.
- Load pages with `load("res://scripts/x.gd").new()`, not by class name (avoids early-compile errors).
- Control time with `game.sim_time` (set it back to `-1.0` when done).
- Give every test a watchdog: `create_timer(N).timeout.connect(func(): quit(1))`.
- Taps must be real input events with a few pixels of wobble (`_wobble_tap` in `scroll_test.gd`). Calling a handler directly skips the bugs that matter on a phone.
- The navigation ignores a second page opened within 450 ms (spam guard). Wait 0.6 s between pushes in tests.
- Big cash in a test makes "rival passed" toasts appear. Set `game.counters["rivals"] = 10` first if that gets in the way.
- Name throwaway scripts `_something.gd` and delete them. Rule R8 fails if one is committed.

## Play-testing with agents

Agent play-testers found real bugs every time. Personas that worked:
- Confused beginner (reads nothing, taps everything, presses back a lot)
- Button spammer (taps 50 times a second, hammers back, switches tabs mid-animation)
- Exploit hunter (tries to make money from markets, deals, backups, the clock)
- Once-a-day player (two short sessions a day, gaps of days)
- Completionist (plays a lot for 80 days, wants 100%)
- Small phone and Reduce motion
- Design reviewers (screenshot every page, judge against DESIGN.md)

Point them at the working branch (agent worktrees start from `main`), tell them to report only, and fix what they confirm.

- `casino12_test` checks the shared casino layout on every game (main button ends above the nav), with and without phone insets. The casino UI tests pin the window to 390 x 844.
- `fit_test` also fails any text under 13 px.
- `smoke_test` 1.3 checks: a 1.2 (v19) backup code restores with every unit Standard, twists Normal (saved as "auto") and no jobs; income is 1.2's x (1 + `WELL_KEPT`); cash, worth, invested, sell value, stages and managers unchanged; base income ignores the bonus; float model counts; model prices; wear by model mix and the away cap; service cost and restore; only companies serviced before are flagged (managers never service); Normal = 1.0; timed twists and the 12 h lock; Gadgets restock; night shift; contracts never pay early, pay once, at the price fixed when taken.
- Pacing personas: `SIM_IGNORE=1`, `SIM_MODEL=0|2`, `SIM_TWIST=1` (see BALANCE).
- Visit patterns: `SIM_CHASE=N` (1-minute boost-chasing visits every N minutes), `SIM_SESS` (custom visit list), `SIM_PARTS=1` (where the money came from). The smoke test covers the calendar, monthly goals, next step, Away time, visit notes, backup-code trade guard, jackpot minimum bet, dividend price and rebirth fixes.
