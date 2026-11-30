class_name RoulettePage
extends CasinoGame
## European roulette. The mat has two tabs, so the whole of each fits on
## screen with no scrolling (no wobbly taps):
##   Numbers: zero, then the numbers as two blocks of three columns side by
##     side (1-18 and 19-36, so each column still reads down). Sideways, zero
##     is a tall cell on the left of six rows.
##   Outside: dozens, columns, then the six even-money bets.
## Each tab shows the chips on it. Chips and Clear, then Undo, Spin and Rebet
## or Double, in thumb reach. When you spin, the wheel (real pocket order, a
## ball that orbits, drops and settles) rises over the mat, then steps aside.
## A computer (Kit.desktop, beside its rail) has no tabs: one whole mat as on
## a real table (zero, three rows of twelve, the columns at the row ends, the
## dozens, then the six even bets), with the wheel standing in the room above
## it and the result beside the wheel (_full).
##
## Money: the whole table is staked with one Game.casino_stake() and the
## result paid with Game.casino_pay() BEFORE the wheel spins, so both are
## saved at once and closing the app mid-spin can't undo a loss. The chips
## shown on screen lag behind until the ball settles.

const ROW_H := 48.0
const GAP := 3.0
const ROW_MAX := 64.0   # rows grow to fill the felt, up to this
const MAT_COLS := 6
const HISTORY := 12
const WHEEL_SIDE := 260.0

var _math := RouletteMath.new()
var _wheel: WheelView
var _over: Control        # the wheel over the mat while it spins
var _win_l: Label
var _hist_box: HBoxContainer
var _top: HBoxContainer   # the result line and the last numbers
var _trim: Label          # "Wins pay 98%": under the mat, or in the side column sideways
var _tabs: Segmented      # Numbers | Outside
var _status: Label        # the chips shown (status row)
var _mat_scroll: ScrollContainer
var _mat: Control
var _chip_row: HBoxContainer
var _undo_b: Button
var _clear_b: Button
var _again_b: Button
var _spin_b: Button

var _cells := {}          # bet key -> Button
var _marks := {}          # bet key -> ChipMark
var _bets := {}           # bet key -> {type, arg, amount}
var _undo: Array = []     # snapshots of _bets before each change
var _last_bets := {}      # for Rebet
var _chip := 0.0          # chosen chip value
var _denoms: Array = []
var _spinning := false
var _again_until := 0   # Rebet's own double-tap hold (it turns into ×2)
var _shown_chips := -1.0  # what the screen shows while the ball is moving
var _winners: Array = []  # keys that won last spin (gold edge until the next bet)
var _history: Array = []
var _hide_t: Tween
# A computer beside its rail: the whole mat and the wheel above it.
var _full := false
var _board: Control       # the felt the mat sits on
var _wheel_slot: Control  # the room above the mat: the wheel and the result
var _wheel_info: VBoxContainer
var _hist_cap: Label
var _last_cap: Label
const FULL_COLS := 14     # zero, twelve numbers, the column bets
const WHEEL_MAX := 500.0


func _init() -> void:
	super("Roulette", true)


func build_game() -> void:
	_status = status.chips_l
	# One slim row: what happened (or "Place your bets"), then the numbers
	# that came up before, newest first. This is roulette's results strip.
	var top := HBoxContainer.new()
	_top = top
	top.add_theme_constant_override("separation", 8)
	top.custom_minimum_size = Vector2(0, 30)
	area.add_child(top)
	_win_l = UI.label("Place your bets", 15, UI.TEXT, true)
	_win_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_win_l)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sp)
	_hist_box = HBoxContainer.new()
	_hist_box.add_theme_constant_override("separation", 4)
	_hist_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_hist_box)
	# Numbers | Outside: each tab fits the screen, so the mat never scrolls.
	_tabs = Segmented.new(["Numbers", "Outside"], "tabs")
	_tabs.changed.connect(func(_i: int): _layout_mat())
	area.add_child(_tabs)
	# The mat, in a scroll area only as a safety net on a very short screen
	# (a wobbly tap still places a chip), with the wheel drawn over it during
	# a spin (never takes a tap).
	if Kit.desktop:
		_build_wheel_slot()
		# Only the width can change (the inspector opens or closes beside the
		# game): switch between the whole mat and the tabs then too.
		resized.connect(func():
			if _top != null and beside and _wants_full(true) != _full:
				_set_full(not _full))
	var board := Control.new()
	_board = board
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_PASS
	area.add_child(board)
	var mp := PanelContainer.new()
	mp.add_theme_stylebox_override("panel", UI.box(UI.FELT, 16, 0, 0))
	mp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.add_child(mp)
	_mat_scroll = ScrollContainer.new()
	_mat_scroll.scroll_deadzone = 10
	_mat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_mat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	mp.add_child(_mat_scroll)
	_mat = Control.new()
	_mat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mat.mouse_filter = Control.MOUSE_FILTER_PASS
	_mat.resized.connect(_layout_mat)
	# The layout sits on its own felt with a printed gold line, like a real table.
	_mat.draw.connect(func():
		var r := Rect2(Vector2.ZERO, _mat.size)
		if r.size.x < 24.0 or r.size.y < 24.0:
			return   # not laid out yet
		_mat.draw_colored_polygon(UI.rounded_rect_poly(r, 10.0), UI.FELT.darkened(0.2))
		_mat.draw_colored_polygon(UI.rounded_rect_poly(r.grow(-1.0), 9.0), UI.FELT.darkened(0.08))
		_mat.draw_polyline(UI.rounded_rect_poly(r.grow(-1.0), 9.0), Color(UI.GOLD, 0.35), 1.0, true))
	_mat_scroll.add_child(_mat)
	_mat_scroll.resized.connect(_layout_mat)
	_build_mat()
	# A slim bar, only if a very short screen needs one.
	var vb := _mat_scroll.get_v_scroll_bar()
	vb.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())
	vb.add_theme_stylebox_override("grabber", UI.box(Color(UI.TEXT, 0.35), 3))
	vb.add_theme_stylebox_override("grabber_highlight", UI.box(Color(UI.TEXT, 0.5), 3))
	vb.add_theme_stylebox_override("grabber_pressed", UI.box(Color(UI.TEXT, 0.5), 3))
	vb.custom_minimum_size.x = 5
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.visible = false
	_over.draw.connect(func(): _over.draw_colored_polygon(UI.rounded_rect_poly(Rect2(Vector2.ZERO, _over.size), 16.0), Color(UI.INK, 0.72)))
	board.add_child(_over)
	_trim = trim_line()   # the mat's pays are before the jackpot's share
	area.add_child(_trim)
	# Tighter gaps upright, so the line costs the felt no height: the numbers
	# tab still fits with no scrolling (no wobbly taps).
	area.add_theme_constant_override("separation", 6)
	_wheel = WheelView.new()
	_wheel.custom_minimum_size = Vector2(WHEEL_SIDE, WHEEL_SIDE)
	_wheel.size = Vector2(WHEEL_SIDE, WHEEL_SIDE)
	_over.add_child(_wheel)
	_over.resized.connect(func(): _wheel.position = (_over.size - _wheel.size) * 0.5)
	# Dock, two rows: the chips and Clear, then [Undo][Spin][Rebet].
	var rail := HBoxContainer.new()
	rail.add_theme_constant_override("separation", 8)
	rail.custom_minimum_size = Vector2(0, 52)
	dock.add_child(rail)
	_chip_row = HBoxContainer.new()
	_chip_row.add_theme_constant_override("separation", 4)
	_chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_chip_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.add_child(_chip_row)
	_clear_b = quiet("Clear", _on_clear)
	_clear_b.size_flags_horizontal = Control.SIZE_FILL
	_clear_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clear_b.custom_minimum_size = Vector2(64, 48)
	rail.add_child(_clear_b)
	_undo_b = quiet("Undo", _on_undo)
	_again_b = quiet("Rebet", _on_again)
	_spin_b = primary("Spin", _on_spin)
	for b in [_undo_b, _again_b]:
		(b as Button).size_flags_horizontal = Control.SIZE_FILL
		(b as Button).custom_minimum_size = Vector2(72, PRIMARY_H)
	dock_row([_undo_b, _spin_b, _again_b])
	if Kit.desktop:
		_undo_b.tooltip_text = "Undo the last chip  (Backspace)"
		_clear_b.tooltip_text = "Take every chip off  (C)"
		_again_b.tooltip_text = "Rebet the last spin, or double the table  (R)"


func layout_changed_game(land: bool) -> void:
	## Sideways the result line and the tabs go to the side column, under the
	## chips, so the mat gets the whole height.
	if _top == null:
		return
	_set_full(_wants_full(land))
	if land:
		for n in [_top, _tabs, _trim]:
			_move(n, side)
		side.move_child(_top, status.get_index() + 1)
		side.move_child(_tabs, status.get_index() + 2)
		side.move_child(_trim, status.get_index() + 3)
	else:
		for n in [_top, _tabs, _trim]:
			_move(n, area)
		area.move_child(_top, 0)
		area.move_child(_tabs, 1)
		area.move_child(_trim, area.get_child_count() - 1)
	_layout_mat()


func _tab_of(key: String) -> int:
	return 0 if key.begins_with("straight:") else 1


func show_bet(key: String) -> void:
	## Opens the tab that holds this bet (the whole mat shows every bet).
	if _full:
		return
	if _tabs.index != _tab_of(key):
		_tabs.select(_tab_of(key))
		_layout_mat()


func go_word() -> String:
	return "spin"


func desk_board_max() -> Vector2:
	## A computer: the whole mat across, the wheel in the height above it.
	return FULL_MAX


const FULL_MAX := Vector2(1100, 1000)
const FULL_MIN_W := 520.0   # the whole mat needs this (cells about 34 wide); else the tabs
const TABS_MAX := Vector2(880, 7.0 * ROW_MAX + 8.0 * GAP + 24.0)   # the tabbed mat: wide and low


func _wants_full(land: bool) -> bool:
	## The whole mat beside the rail, when the board gets the width for it
	## (the inspector open beside the game can leave it too little).
	if not Kit.desktop or not land or _stage == null:
		return false
	return _frame_w() - DESK_GAP - DESK_RAIL_W >= FULL_MIN_W


func desk_keys_text() -> String:
	return "Space spin  ·  Left/Right chip  ·  Backspace undo  ·  C clear  ·  R rebet  ·  I rules"


func desk_key(code: Key) -> bool:
	## A computer: chips with Left and Right, the mat's halves with Tab,
	## Backspace undoes, C clears, R rebets (or doubles).
	match code:
		KEY_LEFT, KEY_RIGHT:
			var i := _denoms.find(_chip)
			var j := clampi(i + (1 if code == KEY_RIGHT else -1), 0, _denoms.size() - 1)
			if j != i and j < _chip_row.get_child_count():
				press_key(_chip_row.get_child(j) as BaseButton)
			return true
		KEY_TAB:
			if not _tabs.is_visible_in_tree():
				return false   # the whole mat shows: nothing to switch
			_tabs.select(1 - _tabs.index)
			_layout_mat()
			return true
		KEY_BACKSPACE:
			return press_key(_undo_b)
		KEY_C, KEY_DELETE:
			return press_key(_clear_b)
		KEY_R:
			return press_key(_again_b)
	return super(code)


func game_id() -> String:
	return "roulette"


func details_text(_extra := "") -> String:
	return super("One zero on the wheel. Pays include your bet back. With chips down, Rebet doubles them.")


func info_content() -> Control:
	return _info(not _full)   # the halves only where the mat has tabs (phones, a game in the inspector)


func rail_info_content() -> Control:
	## The rail shows only beside the whole mat: no halves there.
	return _info(false)


func _info(halves: bool) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var mid := "Numbers and Outside are the two halves of the table." if halves else "Columns sit at the end of the rows; dozens and even bets below."
	box.add_child(how_to(["Pick a chip, tap the mat, then spin.", mid, "Rebet puts your last bets back."]))
	var gap := Control.new()   # a small gap before the pays
	gap.custom_minimum_size.y = 6
	box.add_child(gap)
	for p in [["A number", "36×"], ["Dozen or column", "3×"], ["Red, black, odd, even", "2×"], ["1-18 or 19-36", "2×"]]:
		box.add_child(pay_line(p[0], p[1]))
	return box


# ---- the mat ----------------------------------------------------------------

func _build_mat() -> void:
	## Every bet's cell; _layout_mat() places them once the width is known.
	_cell("straight:0", "0", green_tone(), 20, "straight", 0)
	for n in range(1, 37):
		var col: Color = red_tone() if RouletteMath.color(n) == "red" else UI.ROUL_BLACK
		_cell("straight:%d" % n, str(n), col, 20, "straight", n)
	for d in range(3):
		_cell("dozen:%d" % (d + 1), ["1-12", "13-24", "25-36"][d], UI.FELT, 13, "dozen", d + 1)
	for c in range(3):
		_cell("column:%d" % (c + 1), "Col %d" % (c + 1), UI.FELT, 13, "column", c + 1)
	var evens := [["low", "1-18", UI.FELT], ["even", "Even", UI.FELT], ["red", "Red", red_tone()],
		["black", "Black", UI.ROUL_BLACK], ["odd", "Odd", UI.FELT], ["high", "19-36", UI.FELT]]
	for e in evens:
		_cell(String(e[0]), String(e[1]), e[2], 13, String(e[0]), null)


var _cols := MAT_COLS
var _row_h := ROW_H
var _pad_y := 0.0   # a short tab (Outside) sits in the middle of the felt


func _grid_rect(c: int, r: int, wc := 1, hr := 1) -> Rect2:
	var cw := (_mat.size.x - GAP * float(_cols + 1)) / float(_cols)
	return Rect2(GAP + float(c) * (cw + GAP), _pad_y + GAP + float(r) * (_row_h + GAP),
		float(wc) * cw + float(wc - 1) * GAP, float(hr) * _row_h + float(hr - 1) * GAP)


func _set_grid(cols: int, rows: int) -> void:
	## Rows share the felt's height (48 to 64 px); the mat is never shorter
	## than 48 px rows, so a very short screen scrolls rather than squashes.
	_cols = cols
	var room := _mat_scroll.size.y
	_row_h = clampf((room - GAP * float(rows + 1)) / float(rows), ROW_H, ROW_MAX)
	var need := float(rows) * _row_h + float(rows + 1) * GAP
	_pad_y = maxf(0.0, floorf((room - need) * 0.5))
	if absf(_mat.custom_minimum_size.y - need) > 0.5:
		_mat.custom_minimum_size.y = need


func _layout_mat() -> void:
	## Numbers: six columns, 1-18 on the left (rows of three), 19-36 on the
	## right, so a column bet ("Col 1" = 1, 4, 7 ...) is the same column in
	## both blocks; zero across the top, or a tall cell on the left sideways.
	## Outside: dozens, columns, then the even-money bets in two rows of three.
	if _mat == null or _tabs == null or _mat.size.x < 60.0:
		return
	if _full:
		_layout_full()
		_mat.queue_redraw()
		return
	var nums := _tabs.index == 0
	for k in _cells.keys():
		(_cells[k] as Button).visible = (_tab_of(k) == 0) == nums
	if nums:
		var land := beside
		var x0 := 1 if land else 0
		var y0 := 0 if land else 1
		_set_grid(MAT_COLS + x0, 6 + y0)
		_put("straight:0", _grid_rect(0, 0, 1, 6) if land else _grid_rect(0, 0, MAT_COLS, 1))
		for n in range(1, 37):
			var half := 0 if n <= 18 else 1
			var m := n - 18 * half
			_put("straight:%d" % n, _grid_rect(x0 + (m - 1) % 3 + 3 * half, y0 + (m - 1) / 3))
	else:
		_set_grid(MAT_COLS, 4)
		for d in range(3):
			_put("dozen:%d" % (d + 1), _grid_rect(d * 2, 0, 2))
		for c in range(3):
			_put("column:%d" % (c + 1), _grid_rect(c * 2, 1, 2))
		var ev := ["low", "even", "odd", "red", "black", "high"]
		for i in range(ev.size()):
			_put(ev[i], _grid_rect((i % 3) * 2, 2 + i / 3, 2))
	_mat.queue_redraw()


func _put(key: String, r: Rect2) -> void:
	var b: Button = _cells[key]
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	var m: ChipMark = _marks[key]
	m.z_index = 0
	m.size = Vector2(26, 26)
	m.position = Vector2(r.size.x - 28.0, r.size.y * 0.5 - 13.0)
	if r.size.y > 120.0:   # the tall zero: the chip sits under the number
		m.position = Vector2(r.size.x * 0.5 - 13.0, r.size.y * 0.5 + 18.0)
	elif _full and key.begins_with("straight:"):
		# A number on the whole mat: a smaller chip in its lower right
		# corner, so the number stays readable.
		var d := floorf(clampf(minf(r.size.x, r.size.y) * 0.4, 18.0, 26.0))
		m.size = Vector2(d, d)
		m.position = r.size - Vector2(d + 2.0, d + 2.0)
		m.z_index = 1


# ---- a computer: the whole mat, the wheel above it --------------------------------

static func red_tone() -> Color:
	## The red numbers. A computer takes the sun's own red, deepened toward
	## the ink, so the mat reads as Sol's and not a stock table.
	return UI.RED.lerp(UI.INK, 0.5) if Kit.desktop else UI.ROUL_RED


static func green_tone() -> Color:
	## Zero: a computer's a shade deeper, closer to the felt.
	return UI.ROUL_GREEN.lerp(UI.FELT, 0.35) if Kit.desktop else UI.ROUL_GREEN


func _build_wheel_slot() -> void:
	## The room above the whole mat: the wheel (it spins here, never over the
	## mat), and beside it what the last spin was and the numbers before it.
	_wheel_slot = Control.new()
	_wheel_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wheel_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wheel_slot.visible = false
	_wheel_slot.resized.connect(_place_wheel)
	area.add_child(_wheel_slot)
	_wheel_info = VBoxContainer.new()
	_wheel_info.add_theme_constant_override("separation", 6)
	_wheel_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_last_cap = DeskUI.caption("Last spin")
	_wheel_info.add_child(_last_cap)
	_hist_cap = DeskUI.caption("Before that")
	_wheel_info.add_child(_hist_cap)
	_wheel_info.minimum_size_changed.connect(_place_wheel.call_deferred)
	_wheel_slot.add_child(_wheel_info)


func _set_full(on: bool) -> void:
	## Moves the wheel, the result and the history between the phone's
	## places (over the mat, the result line) and the whole mat's.
	if _wheel_slot == null or on == _full:
		return
	_full = on
	_stage.cap = FULL_MAX if on else TABS_MAX
	_stage.queue_sort()
	_tabs.visible = not on
	_top.visible = not on
	_wheel_slot.visible = on
	if on:
		_move(_win_l, _wheel_info)
		_wheel_info.move_child(_win_l, 1)
		_move(_hist_box, _wheel_info)
		_win_l.add_theme_font_size_override("font_size", Kit.fs_figure())
		_win_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_move(_wheel, _wheel_slot)
		_wheel.custom_minimum_size = Vector2.ZERO
		_over.visible = false
		_board.size_flags_vertical = Control.SIZE_FILL
	else:
		_move(_win_l, _top)
		_top.move_child(_win_l, 0)
		_move(_hist_box, _top)
		_win_l.add_theme_font_size_override("font_size", 15)
		_win_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		_win_l.custom_minimum_size.x = 0.0
		_move(_wheel, _over)
		_wheel.visible = true
		_wheel.custom_minimum_size = Vector2(WHEEL_SIDE, WHEEL_SIDE)
		_wheel.size = Vector2(WHEEL_SIDE, WHEEL_SIDE)
		_wheel.position = (_over.size - _wheel.size) * 0.5
		_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_board.custom_minimum_size.y = 0.0
		for k in _cells.keys():
			var b: Button = _cells[k]
			b.add_theme_font_size_override("font_size", int(b.get_meta("fs")))
	_draw_history()
	_layout_mat()
	_relayout_soon()


func _relayout_soon() -> void:
	## Lays the mat out again once the stage has sorted to its new size (a
	## switch comes mid-resize, before the felt has its new width).
	if not is_inside_tree():
		return   # not shown yet: the first layout sizes it
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(self) and is_inside_tree():
		_layout_mat()


func _place_wheel() -> void:
	## The wheel as big as the room above the mat allows (up to WHEEL_MAX),
	## the result to its right, the pair centred.
	if not _full or _wheel_slot == null:
		return
	var s := _wheel_slot.size
	if s.x < 10.0 or s.y < 10.0:
		return
	var info_w := floorf(clampf(s.x * 0.34, 180.0, 260.0))
	var side := floorf(minf(minf(s.y - 8.0, s.x - info_w - 40.0), WHEEL_MAX))
	_wheel.visible = side >= 120.0   # a very short window: the result alone
	if not _wheel.visible:
		side = 0.0
	var gap := 40.0 if side > 0.0 else 0.0
	var x0 := floorf((s.x - side - gap - info_w) * 0.5)
	_wheel.size = Vector2(side, side)
	_wheel.position = Vector2(x0, floorf((s.y - side) * 0.5))
	_wheel_info.custom_minimum_size.x = info_w
	_win_l.custom_minimum_size.x = info_w
	var ih := _wheel_info.get_combined_minimum_size().y
	_wheel_info.size = Vector2(info_w, ih)
	_wheel_info.position = Vector2(x0 + side + gap, floorf((s.y - ih) * 0.5))
	_wheel.queue_redraw()


func _layout_full() -> void:
	## The whole mat: zero on the left down three rows; the numbers in twelve
	## columns of three (3 at the top, 1 at the bottom); each row's column bet
	## at its end; under them the dozens, then the six even bets. Where each
	## outside bet goes comes from the numbers it covers.
	var w := _mat.size.x
	var cw := (w - GAP * float(FULL_COLS + 1)) / float(FULL_COLS)
	var rh := floorf(clampf(cw * 1.05, 36.0, 76.0))
	var oh := floorf(clampf(rh * 0.72, 30.0, 52.0))
	var need := 3.0 * rh + 2.0 * oh + 6.0 * GAP
	if absf(_board.custom_minimum_size.y - need) > 0.5:
		_board.custom_minimum_size.y = need
		_mat.custom_minimum_size.y = need
	var nfs := 20 if cw >= 46.0 else 16
	for k in _cells.keys():
		var b: Button = _cells[k]
		b.visible = true
		b.add_theme_font_size_override("font_size", nfs if String(k).begins_with("straight:") else int(b.get_meta("fs")))
	var out_y := _full_y(3, rh)
	_put("straight:0", _full_rect(0, 0, _full_y(0, rh), 3.0 * rh + 2.0 * GAP, cw))
	for n in range(1, 37):
		var c := 1 + (n - 1) / 3
		_put("straight:%d" % n, _full_rect(c, c, _full_y(2 - (n - 1) % 3, rh), rh, cw))
	for c in range(1, 4):
		var first: int = RouletteMath.covered("column", c)[0]
		_put("column:%d" % c, _full_rect(FULL_COLS - 1, FULL_COLS - 1, _full_y(2 - (first - 1) % 3, rh), rh, cw))
	for d in range(1, 4):
		var nums: Array = RouletteMath.covered("dozen", d)
		_put("dozen:%d" % d, _full_rect(1 + (int(nums.min()) - 1) / 3, 1 + (int(nums.max()) - 1) / 3, out_y, oh, cw))
	var ev := ["low", "even", "red", "black", "odd", "high"]
	for i in ev.size():
		_put(ev[i], _full_rect(1 + 2 * i, 2 + 2 * i, out_y + oh + GAP, oh, cw))


func _full_y(r: int, rh: float) -> float:
	return GAP + float(r) * (rh + GAP)


func _full_rect(c0: int, c1: int, y: float, h: float, cw: float) -> Rect2:
	## Columns c0 to c1 of the whole mat, at y, h high.
	var x0 := GAP + float(c0) * (cw + GAP)
	return Rect2(x0, y, GAP + float(c1) * (cw + GAP) + cw - x0, h)


func _cell(key: String, text: String, bg: Color, fsize: int, type: String, arg) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = text
	b.clip_text = false
	b.add_theme_font_override("font", UI.SEMI)
	b.add_theme_font_size_override("font_size", fsize)
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # lets the mat scroll; a still tap still presses
	b.set_meta("bg", bg)
	b.set_meta("fs", fsize)
	_paint_cell(b, bg, false)
	if Kit.desktop:
		# What the bet pays, from the maths (36 over the numbers it covers).
		var nums := RouletteMath.covered(type, arg)
		var pays := int(round(36.0 / float(maxi(1, nums.size()))))
		var what := ("Number %s" % text) if type == "straight" else text
		b.tooltip_text = "%s · pays %d× your chip (wins pay %d%%)" % [what, pays, 100 - int(round(Data.JP_TRIM * 100.0))]
	b.pressed.connect(func(): _place(key, type, arg))
	_mat.add_child(b)
	_cells[key] = b
	var m := ChipMark.new()
	m.visible = false
	b.add_child(m)
	_marks[key] = m


func _paint_cell(b: Button, bg: Color, win: bool) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var fill := bg.lerp(UI.INK, 0.2) if st == "pressed" else bg
		if st == "hover" and Kit.desktop:
			fill = bg.lightened(0.12)   # a computer: the cell under the mouse lifts
		var sb := UI.box(fill, 8)
		sb.border_color = UI.GOLD if win else bg.lightened(0.18).lerp(UI.FELT_LINE, 0.5)
		sb.set_border_width_all(3 if win else 1)
		if not win:
			sb.border_color = bg.lightened(0.14)   # a lit edge; the shadow below lifts it off the felt
		sb.shadow_color = Color(UI.INK, 0.4)
		sb.shadow_size = 2
		sb.shadow_offset = Vector2(0, 2)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(k, UI.TEXT)


func _table_total() -> float:
	var t := 0.0
	for k in _bets.keys():
		t += float(_bets[k]["amount"])
	return t


func _bets_list() -> Array:
	var out: Array = []
	for k in _bets.keys():
		out.append(_bets[k])
	return out


func _place(key: String, type: String, arg) -> void:
	if _spinning:
		return
	var b: Button = _cells[key]
	var total := _table_total()
	var mx := Game.casino_max_bet()
	if total + _chip > mx + 0.001:
		Kit.toast("Table limit %s" % Game.money_short(mx))
		Motion.shake(b)
		return
	if total + _chip > Game.chips() + 0.001:
		Kit.toast("Not enough chips · tap Buy")
		Motion.shake(b)
		return
	_clear_winners()
	_undo.append(_bets.duplicate(true))
	if not _bets.has(key):
		_bets[key] = {"type": type, "arg": arg, "amount": 0.0}
	_bets[key]["amount"] = float(_bets[key]["amount"]) + _chip
	Kit.haptic("selection")
	Kit.sound("tap")
	_update_marks()
	refresh()


func _update_marks() -> void:
	var on := [0.0, 0.0]
	for k in _marks.keys():
		var m: ChipMark = _marks[k]
		var amt := float(_bets[k]["amount"]) if _bets.has(k) else 0.0
		m.visible = amt > 0.0
		m.set_amount(amt)
		on[_tab_of(k)] += amt
	# Each tab says what's on it, so chips on the other half are never forgotten.
	var names := ["Numbers", "Outside"]
	for i in 2:
		var b: Button = _tabs._buttons[i]
		b.text = names[i] + ((" · " + Game.money_short(on[i])) if on[i] > 0.0 else "")


func _clear_winners() -> void:
	for k in _winners:
		if _cells.has(k):
			var b: Button = _cells[k]
			_paint_cell(b, b.get_meta("bg"), false)
	_winners = []


func _on_undo() -> void:
	if _spinning or _undo.is_empty():
		Motion.shake(_undo_b)
		return
	Kit.tick()
	_bets = _undo.pop_back()
	_update_marks()
	refresh()


func _on_clear() -> void:
	if _spinning or _bets.is_empty():
		Motion.shake(_clear_b)
		return
	Kit.tick()
	_undo.append(_bets.duplicate(true))
	_bets = {}
	_update_marks()
	refresh()


func _on_again() -> void:
	## Rebet the last spin's bets on an empty table, or double what's there.
	## Rebet turns into ×2 under the finger: a double tap only rebets.
	if _spinning or Time.get_ticks_msec() < _again_until:
		return
	var next := {}
	if _bets.is_empty():
		if _last_bets.is_empty():
			Motion.shake(_again_b)
			return
		next = _last_bets.duplicate(true)
	else:
		next = _bets.duplicate(true)
		for k in next.keys():
			next[k]["amount"] = float(next[k]["amount"]) * 2.0
	var t := 0.0
	for k in next.keys():
		t += float(next[k]["amount"])
	if t > Game.casino_max_bet() + 0.001:
		Kit.toast("Table limit %s" % Game.money_short(Game.casino_max_bet()))
		Motion.shake(_again_b)
		return
	if t > Game.chips() + 0.001:
		Kit.toast("Not enough chips · tap Buy")
		Motion.shake(_again_b)
		return
	Kit.tick()
	_again_until = Time.get_ticks_msec() + TAP_HOLD_MS   # its own hold: Spin right after stays quick
	_clear_winners()
	_undo.append(_bets.duplicate(true))
	_bets = next
	_update_marks()
	refresh()


func _on_spin() -> void:
	if _spinning:
		return
	var total := _table_total()
	if total <= 0.0:
		Kit.toast("Place a bet first")
		Motion.shake(_spin_b)
		return
	if total > Game.chips() + 0.001:
		Kit.toast("Not enough chips · tap Buy")
		Motion.shake(_spin_b)
		return
	var before := Game.chips()
	# Take the bet and pay the result now (both saved), then show it.
	if not Game.casino_stake(total):
		Kit.toast("Table limit %s" % Game.money_short(Game.casino_max_bet()))
		Motion.shake(_spin_b)
		return
	var n := _math.spin()
	var paid := Game.casino_pay(RouletteMath.settle(_bets_list(), n))
	GameLog.info("casino", "Roulette %d: bet %s, back %s" % [n, Game.money(total), Game.money(paid)])
	_last_bets = _bets.duplicate(true)
	_shown_chips = before - total
	_spinning = true
	hold_taps()
	Kit.haptic("medium")
	status.clear_win()
	_win_l.text = "No more bets"
	_win_l.add_theme_color_override("font_color", UI.SUB)
	_show_wheel(true)
	refresh()
	_wheel.spin_to(n, func(): _finish(n, paid, total))


func _show_wheel(on: bool) -> void:
	## The wheel rises over the mat for the spin and fades after the result.
	if _hide_t and _hide_t.is_valid():
		_hide_t.kill()
	if Motion.reduced() or _full:   # the whole mat: the wheel stands above it, never over it
		_over.visible = false
		return
	if on:
		_over.visible = true
		_over.modulate.a = 0.0
		_over.queue_redraw()
		_hide_t = create_tween()
		_hide_t.tween_property(_over, "modulate:a", 1.0, 0.2)
		return
	_hide_t = create_tween()
	_hide_t.tween_interval(1.1)
	_hide_t.tween_property(_over, "modulate:a", 0.0, 0.3)
	_hide_t.tween_callback(func(): _over.visible = false)


func _finish(n: int, paid: float, total: float) -> void:
	if not is_instance_valid(self):
		return
	_spinning = false
	hold_taps()   # a late tap on Spin mustn't land on Rebet's twin or a new spin
	_shown_chips = -1.0
	_history.push_front(n)
	if _history.size() > HISTORY:
		_history.resize(HISTORY)
	_show_wheel(false)
	# Winning bets get a gold edge until the next chip goes down.
	_winners = []
	for k in _bets.keys():
		var bt: Dictionary = _bets[k]
		if RouletteMath.payout(String(bt["type"]), bt["arg"], n) > 0.0:
			_winners.append(k)
	if not _winners.has("straight:%d" % n):
		_winners.append("straight:%d" % n)
	for k in _winners:
		if _cells.has(k):
			var b: Button = _cells[k]
			_paint_cell(b, b.get_meta("bg"), true)
	_bets = {}
	_undo = []
	_update_marks()
	# Stay on this tab if a bet on it won; otherwise show the number.
	var here := false
	for k in _winners:
		if _tab_of(k) == _tabs.index and k != "straight:%d" % n:
			here = true
	if not here:
		show_bet("straight:%d" % n)
	var col := RouletteMath.color(n)
	var said := "%d %s" % [n, col] if n != 0 else "Zero"
	if Game.jackpot_pending() > 0.0:   # win_fx pays it just below
		_win_l.text = said + ", jackpot"
		_win_l.add_theme_color_override("font_color", UI.GOLD)
	elif paid > total + 0.001:
		_win_l.text = said + ", you win"
		_win_l.add_theme_color_override("font_color", UI.GOLD)
	elif paid > 0.0:
		_win_l.text = said + ", some back"
		_win_l.add_theme_color_override("font_color", UI.TEXT)
	else:
		_win_l.text = said + ", no win"
		_win_l.add_theme_color_override("font_color", UI.SUB)
	var at := _wheel.get_global_rect().get_center() if _wheel.is_visible_in_tree() else Vector2.INF
	win_fx(paid, total, 10.0, at)
	_draw_history()
	refresh()


func _pocket_col(n: int) -> Color:
	match RouletteMath.color(n):
		"red": return red_tone()
		"black": return UI.ROUL_BLACK
	return green_tone()


func _draw_history() -> void:
	## The last numbers, newest first and a little bigger (as many as fit).
	for ch in _hist_box.get_children():
		ch.queue_free()
	if _hist_cap != null:   # the whole mat: "Before that" once there is a before
		_last_cap.visible = not _history.is_empty()
		_hist_cap.visible = _full and _history.size() > 1
		_hist_box.visible = not _full or _history.size() > 1
	for i in range(1 if _full else 0, mini(_history.size(), 7 if _full else 6)):
		var n: int = _history[i]
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(32, 28) if i == 0 else Vector2(26, 22)
		p.add_theme_stylebox_override("panel", UI.box(_pocket_col(n), 12))
		var l := UI.label(str(n), 13, UI.TEXT, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		_hist_box.add_child(p)


# ---- chips --------------------------------------------------------------------

func _rebuild_chips() -> void:
	var d := CasinoGame.denoms(Game.casino_max_bet())
	if d == _denoms:
		return
	_denoms = d
	for ch in _chip_row.get_children():
		ch.queue_free()
	if not _denoms.has(_chip):
		# The chip you used last time, else the second smallest.
		var keep := CasinoGame.saved_bet("roulette_chip")
		_chip = keep if _denoms.has(keep) else (_denoms[1] if _denoms.size() > 1 else _denoms[0])
	for i in range(_denoms.size()):
		var v: float = _denoms[i]
		var cb := ChipButton.new(v, i)
		if not Kit.desktop:
			cb.custom_minimum_size = Vector2(48, 52)   # five chips and Clear in one row
		cb.selected = is_equal_approx(v, _chip)
		cb.pressed.connect(func():
			Kit.haptic("selection")
			_chip = v
			CasinoGame.save_bet("roulette_chip", v)
			for o in _chip_row.get_children():
				if o is ChipButton:
					(o as ChipButton).selected = is_equal_approx((o as ChipButton).value, v)
					o.queue_redraw())
		_chip_row.add_child(cb)


func refresh() -> void:
	if _spin_b == null:
		return
	_rebuild_chips()
	var shown := _shown_chips if _shown_chips >= 0.0 else Game.chips()
	status.set_chips(shown)
	_again_b.text = "Rebet" if _bets.is_empty() else "×2"
	var total := _table_total()
	if _spinning:
		_spin_b.text = "Spinning"
	else:
		_spin_b.text = "Spin · " + Game.money_short(total) if total > 0.0 else "Place a bet to spin"
	set_go(_spin_b, not _spinning and total > 0.0)
	for b in [_undo_b, _clear_b, _again_b]:
		(b as Control).modulate.a = 0.4 if _spinning else 1.0


# ---- pieces ---------------------------------------------------------------------

class ChipMark extends Control:
	## The chip stack sitting on a bet, showing how much is on it.
	var amount := 0.0
	var tier := 0

	func _init() -> void:
		size = Vector2(26, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_amount(a: float) -> void:
		amount = a
		tier = CasinoGame.chip_tier(a)
		queue_redraw()

	func _draw() -> void:
		if amount <= 0.0:
			return
		var c := size * 0.5
		var r := size.x * 0.5   # 13 (a smaller one on a computer's whole mat)
		draw_circle(c + Vector2(0, 3), r, Color(UI.INK, 0.5))
		CasinoGame.draw_chip(self, c, r, tier, CasinoGame.chip_text(amount))


class WheelView extends Control:
	## The wheel in real European order. spin_to() turns the wheel one way and
	## runs the ball the other, then drops it into the pocket.
	var wheel_ang := 0.0
	var ball_ang := -PI / 2.0
	var ball_r := 0.0        # 0 = no ball shown, else fraction of the radius
	var _t := 0.0
	var _len := 0.0
	var _w0 := 0.0
	var _w_total := 0.0
	var _b0 := 0.0
	var _b_total := 0.0
	var _done: Callable
	var _running := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	static func pocket_ang(i: int) -> float:
		return TAU * float(i) / 37.0

	func spin_to(n: int, done: Callable) -> void:
		var idx := RouletteMath.pocket_index(n)
		_done = done
		_w0 = wheel_ang
		_w_total = TAU * 2.0 + randf() * PI
		var w_end := _w0 + _w_total
		var target := w_end + pocket_ang(idx)
		# The ball runs the other way, four to five turns, and ends in the pocket.
		_b0 = ball_ang
		_b_total = _b0 - target
		while _b_total < TAU * 4.0:
			_b_total += TAU
		if Motion.reduced():   # Less motion: show the result at once
			wheel_ang = w_end
			ball_ang = target
			ball_r = 0.67
			queue_redraw()
			_done.call()
			return
		_len = 4.6
		_t = 0.0
		ball_r = 0.915
		_running = true
		set_process(true)
		Kit.sound("tap")

	func _process(delta: float) -> void:
		if not _running:
			set_process(false)
			return
		_t = minf(_len, _t + delta)
		var p := _t / _len
		var e := 1.0 - pow(1.0 - p, 3.0)
		wheel_ang = _w0 + _w_total * e
		ball_ang = _b0 - _b_total * (1.0 - pow(1.0 - p, 2.4))
		# The ball rides the rim, then falls into the pockets with small bounces.
		if p < 0.62:
			ball_r = 0.915
		else:
			var q := (p - 0.62) / 0.38
			ball_r = lerpf(0.915, 0.67, minf(1.0, q * 1.6)) + absf(sin(q * 14.0)) * 0.06 * (1.0 - q)
		queue_redraw()
		if _t >= _len:
			_running = false
			ball_r = 0.67
			queue_redraw()
			if _done.is_valid():
				_done.call()

	func _draw() -> void:
		var c := size * 0.5
		var R := minf(size.x, size.y) * 0.5
		var gold_dim := UI.GOLD.lerp(UI.SIDE, 0.45)
		# Bowl: a dark outer edge and a bevelled wooden rim lit from the top left.
		draw_circle(c + Vector2(0, R * 0.03), R, Color(UI.INK, 0.6))
		draw_circle(c, R, UI.SIDE)
		for k in 4:
			var t := float(k) / 4.0
			draw_circle(c, R * (0.985 - t * 0.03), UI.SIDE.lerp(UI.RAISED, 0.55 - t * 0.12))
		draw_arc(c, R * 0.975, PI * 1.0, PI * 1.6, 24, Color(UI.TEXT, 0.22), 1.5, true)
		draw_arc(c, R * 0.975, PI * 0.05, PI * 0.6, 24, Color(UI.INK, 0.5), 1.5, true)
		# Ball track: a dark sloping ring with a thin lip of light.
		draw_circle(c, R * 0.94, UI.SIDE.darkened(0.25))
		draw_circle(c, R * 0.89, UI.SIDE.lerp(UI.FELT, 0.25))
		draw_arc(c, R * 0.935, PI * 1.05, PI * 1.55, 24, Color(UI.TEXT, 0.12), 1.0, true)
		# Deflector diamonds on the track (fixed; the wheel turns under them).
		for k in 8:
			var a := TAU * float(k) / 8.0 + PI / 8.0
			var p := c + Vector2(cos(a), sin(a)) * R * 0.915
			var d := Vector2(cos(a), sin(a)) * R * 0.035
			var e := Vector2(-sin(a), cos(a)) * R * 0.018
			draw_colored_polygon(PackedVector2Array([p - d, p + e, p + d, p - e]), gold_dim)
			draw_line(p - d, p + e, Color(UI.TEXT, 0.4), 1.0, true)
		var r_out := R * 0.86
		var r_num := R * 0.74
		var r_in := R * 0.6
		var f: Font = UI.SEMI
		var fs := int(clampf(R * 0.085, 8.0, 12.0 if not Kit.desktop else 16.0))   # pocket numbers: wheel art, the big number is in the strip
		var bw := maxf(20.0, float(fs) * 1.8)
		for i in 37:
			var n: int = RouletteMath.WHEEL[i]
			var a0 := wheel_ang + pocket_ang(i) - PI / 37.0 - PI / 2.0
			var a1 := a0 + TAU / 37.0
			var col: Color = RoulettePage.green_tone() if n == 0 else (RoulettePage.red_tone() if RouletteMath.color(n) == "red" else UI.ROUL_BLACK)
			var u0 := Vector2(cos(a0), sin(a0))
			var u1 := Vector2(cos(a1), sin(a1))
			# Number band, then the pocket floor a shade deeper.
			draw_colored_polygon(PackedVector2Array([c + u0 * r_num, c + u0 * r_out, c + u1 * r_out, c + u1 * r_num]), col)
			draw_colored_polygon(PackedVector2Array([c + u0 * r_in, c + u0 * r_num, c + u1 * r_num, c + u1 * r_in]), col.darkened(0.35))
			# The fret between pockets: a gold wall with its lit side.
			draw_line(c + u0 * r_in, c + u0 * r_out, gold_dim, 1.6, true)
			draw_line(c + u0 * r_in + u0.orthogonal() * 0.8, c + u0 * r_num + u0.orthogonal() * 0.8, Color(UI.TEXT, 0.18), 0.8, true)
			# Number, upright along the radius.
			var am := (a0 + a1) * 0.5
			draw_set_transform(c + Vector2(cos(am), sin(am)) * R * 0.8, am + PI / 2.0)
			draw_string(f, Vector2(-bw * 0.5, fs * 0.4), str(n), HORIZONTAL_ALIGNMENT_CENTER, bw, fs, UI.TEXT)
			draw_set_transform(Vector2.ZERO, 0.0)
		draw_arc(c, r_out, 0.0, TAU, 96, gold_dim, 1.5, true)
		draw_arc(c, r_num, 0.0, TAU, 96, Color(gold_dim, 0.7), 1.0, true)
		# The cone: wooden, lit from the top left, falling into shade.
		draw_circle(c, r_in, UI.FELT.darkened(0.35))
		for k in 5:
			var t := float(k + 1) / 6.0
			draw_circle(c + Vector2(-1, -1) * R * 0.04 * t, r_in * (1.0 - t * 0.55), UI.FELT.darkened(0.35).lerp(UI.FELT.lightened(0.08), t))
		draw_arc(c, r_in, 0.0, TAU, 72, UI.GOLD.lerp(UI.SIDE, 0.3), 2.0, true)
		# The turret turns with the wheel: four arms with knobs.
		for k in 4:
			var a := wheel_ang + TAU * float(k) / 4.0
			var tip := c + Vector2(cos(a), sin(a)) * r_in * 0.55
			draw_line(c + Vector2(1, 1.5), tip + Vector2(1, 1.5), Color(UI.INK, 0.45), 3.5, true)
			draw_line(c, tip, UI.GOLD, 3.0, true)
			CasinoGame.draw_ball(self, tip, R * 0.035, UI.GOLD)
		CasinoGame.draw_ball(self, c, R * 0.1, UI.GOLD)
		draw_circle(c, R * 0.045, UI.GOLD.darkened(0.3))
		if ball_r > 0.0:
			var bp := c + Vector2(cos(ball_ang - PI / 2.0), sin(ball_ang - PI / 2.0)) * R * ball_r
			CasinoGame.draw_ball(self, bp, maxf(4.5, R * 0.042))
