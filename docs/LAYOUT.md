# Layout: one game for every screen

Sol runs on small and large phones, foldables, 7 to 13 inch tablets, upright or
sideways, in split screen and in windows that change size while you play. This
page is the system that makes that work. Read it before you build or change a
page.

## The one idea

The layout is decided in ONE place (`Kit`, in `ui_kit.gd`) from the live window,
measured in game units. Pages read the result. A page never asks what device
it is on.

- **One unit is about one dp** (`Kit.UNIT_DP` = 1.055 dp, so a Galaxy S23, 411 dp
  wide, is 390 units, the size the game was drawn at). Android tells us the
  density; on a computer one window pixel is one unit.
- **Text size** (Settings > Text size: Small 0.9, Normal 1.0, Large 1.15,
  Extra 1.3, kept in `Game.ui["text_size"]`) multiplies the same scale, so
  everything grows together.
- **Floor**: the window's shorter side is always at least 360 units
  (`Kit.MIN_SIDE`), unless a unit would then be smaller than 0.9 dp. So on an
  upright phone Large and Extra stop growing at 360 units wide; tablets and
  bigger windows get the full size.
- **Narrowest**: below that, the shorter side is never under 320 units
  (`Kit.NARROWEST`), even if a unit goes under 0.9 dp. A 280 dp fold cover
  is 320 units (a unit is 0.875 dp, so 13 unit text is about 11 dp): small
  but readable, and every page has one fixed narrowest width to fit. On a
  computer (`devices_test` without `--dp-scale`) the same cover is 328 units.
- Nothing is ever rebuilt for a new size. When the window changes (turn, fold,
  split screen, resize, text size) `Kit.layout_changed` fires and things move.

## The classes

Worked out in `Kit._update_classes()` with 16 units of hysteresis, so a window
sitting on an edge does not flip back and forth.

| Window (units) | size_class | short | Navigation | cols | detail_pane |
|---|---|---|---|---|---|
| under 600 wide | `COMPACT` | | bottom bar | 1 | no |
| sideways phone (under 480 high, 600+ wide) | any | yes | rail | 2 if the page area is 704+, else 1 | no |
| 600 to 840 wide, 480+ high | `MEDIUM` | | bottom bar (centred, at most 480) | 2 if the page area is 704+, else 1 | no |
| 840 to 1200 wide | `EXPANDED` | | rail | 2 | yes |
| 1200+ wide | `LARGE` | | rail | 3 | yes |

`cols` is worked out from the **page area** (the window less the rail and the
safe areas): two columns from 704 (`Kit.TWO_COLS_AT`, so each column keeps
320 units of content, the narrowest a phone gets), three from 1080. So a 7 inch
tablet (600), a 640 split screen and a 673 fold stay one centred column. While the detail pane is open both sides are phone width, so
`cols` drops to 1 and pages fall back to their one-column layout.

## The API (all on `Kit`)

| Name | What it is |
|---|---|
| `size_class` | `Kit.COMPACT`, `MEDIUM`, `EXPANDED` or `LARGE` |
| `short` | the window is under 480 units high (a phone held sideways) |
| `rail` | navigation rail on the left (else the bottom bar). Decides bottom room: 104 with the bar, 24 with the rail |
| `cols`, `wide` | columns the page area fits (1 to 3); `wide` is `cols >= 2` |
| `detail_pane` | pushed pages open in a pane beside the tab page |
| `layout_changed` | signal: any of the above changed, or the page area changed size within the same classes (a free window, the pane, insets; at most once a frame). Re-lay out on it |
| `margin()` | side margin: 16 on phones and while the detail pane is open (both sides are phone width), 24 on bigger screens |
| `gap()` | space between cards in a group: 12 on phones (and with the pane open), 16 bigger |
| `page_width()` | the width one page gets (its slot); with the detail pane open, the narrower side, so content sized from it fits either side |
| `column_max()` | widest page content for the columns there are (600, 1040, 1400; 600 sideways on a phone) |
| `column_width()` | content width: `page_width()` less margins, at most `column_max()` |
| `art_max()` | widest a picture that fills its width should get (560; 420 sideways), so art doesn't grow very tall on wide upright screens. Centre it in the spare room |
| `narrow()` | the content is under 310 units (only a fold's cover): rows use their short words |
| `fits_cols(n, min_each)` | the page area has `n` columns and each keeps at least `min_each` (320) units of content |
| `two_cols_for(min_content)` | `wide`, and the content across both columns is at least `min_content` |
| `cols_for(width, most)` | columns a box of that width fits (about 300 each), at most `cols` |
| `sheet_width(wide)` | pop-up card width: phone upright full width less 14 each side; sideways 420 (720 wide); bigger screens a centred 520 (720 wide) |
| `top_inset` ... `right_inset` | safe areas in units (set by `main.gd`) |
| `landscape` | **deprecated**: true when rail and 2+ columns. Old code only; never in new code |

## Components

- **`Page`** (`page.gd`): the scrolling column. Margins from `Kit.margin()`,
  centred at `Kit.column_max()`. `wide = true` uses up to 1040 (two columns) or 1400 (three), and the full width on a phone held sideways.
  `pin_left(node)` makes a fixed left column when `Kit.wide`.
  `compact_title_land` gives a 28 title when `Kit.short`.
- **`AdaptiveCols.new(max)`**: a grid whose columns follow `Kit.cols` (up to
  `max`). Put cards or rows in it; it reflows by itself.
- **`TwoCol`**: `left` and `right` side by side when `Kit.wide`, stacked when not.
  Set `min_content` to need more room (side by side only from that width).
- **`TwoColMove`**: moves existing body nodes into two columns when `Kit.wide`
  (call `apply(Kit.wide)` once after building) and back when not. It also
  takes `min_content`.
- **Sheets** (`Kit.sheet`): always use `Kit.sheet_width()`; a card that needs
  room sets meta `wide_sheet` on its extra content.

## How main.gd uses it

- `Kit.rail` picks the rail or the bottom bar. Back sits under the rail, or
  beside the bar on the right.
- `Kit.detail_pane`: a page pushed from a tab opens in a pane on the right; the
  tab page stays on the left (list and detail). A new pick on the tab replaces
  the pane; pages pushed from the pane stack inside it. Back closes the pane;
  switching tabs clears it. Without the pane, pushes cover the screen as before.
- If the window crosses an edge with pages open (unfold, split screen), the
  same page objects move between the pane and the full screen, keeping their
  scroll and typed text. Pop-ups stay open and re-centre.
- A `Page` remembers where the player scrolled to. If a window change shrinks
  the page so its position is clamped (even to 0 when it all fits), it goes
  back there once the room returns (`Page.scroll_wish()`).
- On a very narrow compact screen with a page open, the bar's side margins,
  its gap and back (down to 48) shrink so each of the five tabs keeps 48 units.
- Safe areas are read fresh on every change, in units, plus a 6 unit gesture
  margin at the bottom on phones.

## Do

- Read `Kit.wide` / `Kit.cols` for columns, `Kit.rail` for nav placement,
  `Kit.short` for a short window.
- Use `AdaptiveCols`, `TwoCol`, `TwoColMove` or `pin_left` before writing your
  own layout code.
- Size things from `Kit.column_width()`, `Kit.page_width()` or the control's own
  `size`, and listen to `resized` or `Kit.layout_changed`.
- Keep one reading column at most about 600 wide.
- Check every new or changed page with `tools/shots.sh --devices` (phones,
  sideways, foldable, tablets).

## Don't

- Never test the device (model, "is tablet", OS, screen inches).
- Never use `Kit.landscape` in new code (rule R14).
- No fixed widths over about 360 in pages (`custom_minimum_size.x > 400` fails
  R14). Small things like a 48 button or a 120 chart label are fine.
- Never rebuild a page when the layout changes; move or reflow its nodes.
- Never use `Kit.screen().x` as a page's width: with the pane open the page is
  narrower than the window. Use `Kit.page_width()` or your own `size`.

## Add a page that works everywhere

1. Extend `Page`, build in `build()`, put groups in `AdaptiveCols` (or
   `TwoCol` for a summary and a list).
2. Use `Kit.margin()` and `Kit.gap()`; no fixed widths.
3. If you need code for wide screens, branch on `Kit.wide` and connect
   `Kit.layout_changed` to the same function.
4. Render with `tools/shots.sh --devices` and look at the compact phone, the
   sideways phone and a tablet.

## Testing a size on a computer

A computer has no density, so one window pixel is one unit. To pretend to be a
phone, give the density in px per dp: `-- --dp-scale=2.625` on the Godot command
line, `SOL_DP_SCALE=2.625`, or `Kit.set_dp_scale(2.625)` in a test. Then a
1080 x 2340 window is the S23 (390 units wide). A headless run with no window
size lays out as the 390 x 844 phone. Fake safe areas with `-- --fake-insets=t,b,l,r` (units) or `Kit.fake_insets`.

## Android

`display/window/size/resizable` stays on (the default), so the app is a
resizeable activity: no letterboxing, split screen and free windows work.
Godot's template already lists the config changes (orientation, screen size,
smallest screen size, screen layout, density), so a turn or fold never restarts
the game. The orientation follows the sensor; Settings > Auto-rotate can hold
it upright on phones (tablets on Android 16 may ignore that, which is fine).
