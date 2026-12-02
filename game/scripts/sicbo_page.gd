class_name SicBoPage
extends CasinoGame
## Sic Bo: three dice under a glass dome. Bet on boxes printed on the felt,
## then roll. Rules and pays live in SicBoMath (every label reads them).
##
## A computer (Kit.desktop, beside its rail): one whole table, as in Macau.
## The top band holds the sign and the last roll, the dome on its brass
## plinth, and the history rail; below it five printed rows:
##   Small · Odd · Even · Big
##   six doubles · any triple · six triples
##   ten totals (4 to 8, 13 to 17)
##   fifteen two-face boxes
##   six single numbers
## A phone (and a game in the inspector): the result line, then three tabs
## (Main, Totals, Triples) so each fits with no scrolling; the dome rises
## over the felt while it rolls, then steps aside (like roulette's wheel).
##
## Money: the whole table is staked with one Game.casino_stake() and the
## result paid with Game.casino_pay() BEFORE the dice are shown, so both are
## saved at once and closing the app mid-roll can't undo a loss.
##
## Art drawn here that should move to CasinoDecor once it lands: the felt
## and walnut rail (_Table._draw), brass rings (dome plinth), the neon sign
## and its bulbs (_Table), the vignette. Colours: tones() below mixes the
## nearest UI tokens until UI.WALNUT / UI.BRASS / UI.IVORY exist.

const ROW_H := 48.0
const GAP := 4.0
const ROW_MAX := 72.0
const HISTORY := 12
const DOME_SIDE := 230.0          # the phone's dome over the felt
const BIG_X := 20.0               # a win this many times the stake lights the sign
const FULL_MAX := Vector2(1240, 980)
const FULL_MIN_W := 640.0         # the whole table needs this; else the tabs
const TABS_MAX := Vector2(760, 5.0 * ROW_MAX + 6.0 * GAP + 24.0)
const TAB_NAMES := ["Main", "Totals", "Triples"]

var _math := SicBoMath.new()
var _top: HBoxContainer       # phone: last roll and the history
var _last_dice: DiceRow
var _win_l: Label
var _hist_box: HBoxContainer
var _tabs: Segmented
var _trim: Label
var _board: Control           # the table: felt, print, cells (and on a computer the band)
var _table: _Table
var _mat_scroll: ScrollContainer
var _mat: Control
var _over: Control            # phone: the dome over the felt while it rolls
var _dome: DomeView
var _chip_row: HBoxContainer
var _undo_b: Button
var _clear_b: Button
var _again_b: Button
var _roll_b: Button
# A computer's top band.
var _band_box: VBoxContainer  # the last roll in words
var _band_total: Label
var _band_tags: Label
var _band_cap: Label
var _rail_hist: HistoryRail

var _cells := {}              # bet key -> Cell
var _marks := {}              # bet key -> ChipMark
var _bets := {}               # bet key -> {type, arg, amount}
var _undo: Array = []
var _last_bets := {}
var _chip := 0.0
var _denoms: Array = []
var _rolling := false
var _again_until := 0
var _shown_chips := -1.0
var _winners: Array = []      # keys that won last roll (lit until the next bet)
var _paid := {}               # winning bet key -> what it paid (its chip stays, gold)
var _history: Array = []      # newest first: [d1, d2, d3]
var _last: Array = []         # the last roll's dice
var _full := false
var _sweep_t: Tween
var _over_t: Tween


func _init() -> void:
	super("Sic Bo", true)


func game_id() -> String:
	return "sicbo"


func go_word() -> String:
	return "roll"


# ---- build ------------------------------------------------------------------

func build_game() -> void:
	area.add_theme_constant_override("separation", 6)
	# The last roll and the history (a phone's result line).
	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation", 8)
	_top.custom_minimum_size = Vector2(0, 32)
	area.add_child(_top)
	_last_dice = DiceRow.new()
	_last_dice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_top.add_child(_last_dice)
	_win_l = UI.label("Place your bets", 15, UI.TEXT, true)
	_win_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_top.add_child(_win_l)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(sp)
	_hist_box = HBoxContainer.new()
	_hist_box.add_theme_constant_override("separation", 4)
	_hist_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_top.add_child(_hist_box)
	_tabs = Segmented.new(TAB_NAMES, "tabs")
	_tabs.changed.connect(func(_i: int): _layout())
	area.add_child(_tabs)
	# The table: walnut rail, felt, the printed boxes.
	_board = Control.new()
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.mouse_filter = Control.MOUSE_FILTER_PASS
	_board.clip_contents = false
	area.add_child(_board)
	_table = _Table.new(self)
	_table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board.add_child(_table)
	_mat_scroll = ScrollContainer.new()
	_mat_scroll.scroll_deadzone = 10
	_mat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_mat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_board.add_child(_mat_scroll)
	_mat = Control.new()
	_mat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mat.mouse_filter = Control.MOUSE_FILTER_PASS
	_mat.resized.connect(_layout)
	_mat_scroll.add_child(_mat)
	_mat_scroll.resized.connect(_layout)
	_board.resized.connect(_layout)
	var vb := _mat_scroll.get_v_scroll_bar()
	vb.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())
	vb.add_theme_stylebox_override("grabber", UI.box(Color(UI.TEXT, 0.35), 3))
	vb.add_theme_stylebox_override("grabber_highlight", UI.box(Color(UI.TEXT, 0.5), 3))
	vb.add_theme_stylebox_override("grabber_pressed", UI.box(Color(UI.TEXT, 0.5), 3))
	vb.custom_minimum_size.x = 5
	for b in SicBoMath.all_bets():
		_cell(String(b[0]), b[1])
	# The dome: over the felt on a phone, in the top band on a computer.
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.visible = false
	_over.draw.connect(func(): _over.draw_colored_polygon(UI.rounded_rect_poly(Rect2(Vector2.ZERO, _over.size), 16.0), Color(UI.INK, 0.72)))
	_board.add_child(_over)
	_dome = DomeView.new()
	_dome.size = Vector2(DOME_SIDE, DOME_SIDE)
	_over.add_child(_dome)
	_over.resized.connect(func():
		if _dome.get_parent() == _over:
			_dome.position = ((_over.size - _dome.size) * 0.5).floor())
	if Kit.desktop:
		_build_band()
		resized.connect(func():
			if _top != null and beside and _wants_full(true) != _full:
				_set_full(not _full))
	_trim = trim_line()   # the printed pays are before the jackpot's share
	area.add_child(_trim)
	# Dock: the chips and Clear, then [Undo][Roll][Rebet].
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
	_roll_b = primary("Roll", _on_roll)
	for b in [_undo_b, _again_b]:
		(b as Button).size_flags_horizontal = Control.SIZE_FILL
		(b as Button).custom_minimum_size = Vector2(72, PRIMARY_H)
	dock_row([_undo_b, _roll_b, _again_b])
	if Kit.desktop:
		_undo_b.tooltip_text = "Undo the last chip  (Backspace)"
		_clear_b.tooltip_text = "Take every chip off  (C)"
		_again_b.tooltip_text = "Rebet the last roll, or double the table  (R)"
	_draw_history()


func _build_band() -> void:
	## A computer's top band: the last roll in words on the left, the history
	## rail on the right (the dome sits between them).
	_band_box = VBoxContainer.new()
	_band_box.add_theme_constant_override("separation", 2)
	_band_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band_box.visible = false
	_band_cap = UI.label("Last roll", Kit.fs_caption(), _Table.ink(0.8), true)
	_band_cap.visible = false
	_band_box.add_child(_band_cap)
	_band_total = UI.label("", 56, _Table.ivory())
	_band_total.add_theme_font_override("font", UI.DISPLAY)
	_band_box.add_child(_band_total)
	_band_tags = UI.label("Place your bets", Kit.fs_body(), _Table.ink(0.95), true)
	_band_box.add_child(_band_tags)
	_board.add_child(_band_box)
	_rail_hist = HistoryRail.new()
	_rail_hist.visible = false
	_board.add_child(_rail_hist)


# ---- layout -------------------------------------------------------------------

func desk_board_max() -> Vector2:
	return FULL_MAX


func board_max() -> Vector2:
	return Vector2(620, 660)


func _wants_full(land: bool) -> bool:
	## The whole table beside the rail, when the stage gets the width for it.
	if not Kit.desktop or not land or _stage == null:
		return false
	return _frame_w() - DESK_GAP - DESK_RAIL_W >= FULL_MIN_W


func layout_changed_game(land: bool) -> void:
	## Sideways (or a computer's rail) the result line, the tabs and the
	## jackpot line go to the side column, so the felt gets the height.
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
	_layout()


func _set_full(on: bool) -> void:
	if _band_box == null or on == _full:
		return
	_full = on
	if _stage != null:
		_stage.cap = FULL_MAX if on else TABS_MAX
		_stage.queue_sort()
	_tabs.visible = not on
	_top.visible = not on
	_band_box.visible = on
	_rail_hist.visible = on
	if on:
		_move(_dome, _board)
		_dome.visible = true
		_over.visible = false
	else:
		_move(_dome, _over)
		_dome.size = Vector2(DOME_SIDE, DOME_SIDE)
		_dome.position = ((_over.size - _dome.size) * 0.5).floor()
	_draw_history()
	_layout()
	_relayout_soon()


func _relayout_soon() -> void:
	if not is_inside_tree():
		return
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(self) and is_inside_tree():
		_layout()


func _tab_of(key: String) -> int:
	var kind := String(SicBoMath.parse(key)[0])
	match kind:
		"small", "big", "odd", "even", "single":
			return 0
		"total", "pair":
			return 1
	return 2


func show_bet(key: String) -> void:
	if _full or _tabs.index == _tab_of(key):
		return
	_tabs.select(_tab_of(key))
	_layout()


func _rows_for(tab: int) -> Array:
	## The rows of one phone tab, each a list of [key, width share].
	var rows: Array = []
	match tab:
		0:
			rows = [[["small", 1.0], ["big", 1.0]], [["odd", 1.0], ["even", 1.0]],
				[["single:1", 1.0], ["single:2", 1.0], ["single:3", 1.0]],
				[["single:4", 1.0], ["single:5", 1.0], ["single:6", 1.0]]]
		1:
			var lo: Array = []
			var hi: Array = []
			for t in SicBoMath.TOTALS:
				(lo if int(t) <= 10 else hi).append(["total:%d" % int(t), 1.0])
			rows = [lo, hi]
			var pr: Array = []
			for a in range(1, 7):
				for b in range(a + 1, 7):
					pr.append(["pair:%d-%d" % [a, b], 1.0])
			for i in 3:
				rows.append(pr.slice(i * 5, i * 5 + 5))
		2:
			rows = [[["double:1", 1.0], ["double:2", 1.0], ["double:3", 1.0]],
				[["double:4", 1.0], ["double:5", 1.0], ["double:6", 1.0]],
				[["triple:1", 1.0], ["triple:2", 1.0], ["triple:3", 1.0]],
				[["triple:4", 1.0], ["triple:5", 1.0], ["triple:6", 1.0]],
				[["any_triple", 1.0]]]
	return rows


func _full_rows() -> Array:
	## The whole table, top to bottom, with each row's height share.
	var r2: Array = []
	for f in range(1, 7):
		r2.append(["double:%d" % f, 1.0])
	r2.append(["any_triple", 1.6])
	for f in range(1, 7):
		r2.append(["triple:%d" % f, 1.0])
	var r3: Array = []
	for t in SicBoMath.TOTALS:
		r3.append(["total:%d" % int(t), 1.0])
	var r4: Array = []
	for a in range(1, 7):
		for b in range(a + 1, 7):
			r4.append(["pair:%d-%d" % [a, b], 1.0])
	var r5: Array = []
	for f in range(1, 7):
		r5.append(["single:%d" % f, 1.0])
	return [[[["small", 3.0], ["odd", 2.0], ["even", 2.0], ["big", 3.0]], 1.15],
		[r2, 1.0], [r3, 0.95], [r4, 1.0], [r5, 1.1]]


func _layout() -> void:
	if _mat == null or _table == null or _board.size.x < 60.0:
		return
	if _full:
		_layout_full()
	else:
		_layout_tabs()
	_table.queue_redraw()


func _layout_tabs() -> void:
	## A phone: the tab's rows share the felt's height (48 to 72 px); never
	## shorter than 48 px rows, so a very short screen scrolls, not squashes.
	var inset := 10.0
	_mat_scroll.position = Vector2(inset, inset)
	_mat_scroll.size = _board.size - Vector2(inset, inset) * 2.0
	_table.felt_rect = Rect2(Vector2.ZERO, _board.size)
	_table.band_rect = Rect2()
	var rows := _rows_for(_tabs.index)
	for k in _cells.keys():
		(_cells[k] as Control).visible = _tab_of(k) == _tabs.index
	var n := rows.size()
	var room := _mat_scroll.size.y
	var rh := clampf((room - GAP * float(n + 1)) / float(n), ROW_H, ROW_MAX)
	var need := float(n) * rh + float(n + 1) * GAP
	if absf(_mat.custom_minimum_size.y - need) > 0.5:
		_mat.custom_minimum_size.y = need
	var y := maxf(0.0, floorf((room - need) * 0.5)) + GAP
	var w := _mat_scroll.size.x
	for row in rows:
		_put_row(row, y, rh, 0.0, w)
		y += rh + GAP
	_table.mat_rect = Rect2(_mat_scroll.position, _mat_scroll.size)


func _layout_full() -> void:
	## A computer: the table keeps a table's shape (never taller than wide
	## allows), the top band over five printed rows.
	_mat_scroll.position = Vector2.ZERO
	_mat_scroll.size = _board.size
	_mat.custom_minimum_size.y = 0.0
	var s := _board.size
	var h := minf(s.y, s.x * 0.82)
	var r := Rect2(Vector2(0, floorf((s.y - h) * 0.5)), Vector2(s.x, h))
	_table.felt_rect = r
	var rail := clampf(r.size.x * 0.018, 14.0, 24.0)
	var felt := r.grow(-rail)
	var pad := clampf(felt.size.x * 0.025, 14.0, 30.0)
	var inner := felt.grow(-pad)
	var band_h := floorf(clampf(inner.size.y * 0.34, 150.0, 300.0))
	_table.band_rect = Rect2(inner.position, Vector2(inner.size.x, band_h))
	var mat := Rect2(inner.position + Vector2(0, band_h + 10.0), Vector2(inner.size.x, inner.size.y - band_h - 10.0 - pad * 0.3))
	_table.mat_rect = mat
	for k in _cells.keys():
		(_cells[k] as Control).visible = true
	var rows := _full_rows()
	var share := 0.0
	for row in rows:
		share += float(row[1])
	var unit := (mat.size.y - GAP * float(rows.size() - 1)) / share
	var y := mat.position.y
	for row in rows:
		var rh := floorf(unit * float(row[1]))
		_put_row(row[0], y, rh, mat.position.x, mat.size.x)
		y += rh + GAP
	# The band: the dome in the middle, the last roll left, history right.
	var band := _table.band_rect
	var d := floorf(band.size.x * 0.34)
	_dome.size = Vector2(d, band.size.y)
	_dome.position = Vector2(floorf(band.get_center().x - d * 0.5), band.position.y)
	var side_w := floorf((band.size.x - d) * 0.5) - 24.0
	var sign_h := _table.sign_h(band)
	var big := int(clampf((band.size.y - sign_h) * 0.4, 34.0, 84.0))
	_band_total.add_theme_font_size_override("font_size", big)
	_band_cap.add_theme_font_size_override("font_size", Kit.fs_caption())
	_band_cap.modulate.a = 1.0 if band.size.y >= 200.0 else 0.0   # a short band: the number says enough
	_band_box.custom_minimum_size.x = side_w
	var bh := _band_box.get_combined_minimum_size().y
	_band_box.size = Vector2(side_w, bh)
	_band_box.position = Vector2(band.position.x + 8.0, band.position.y + sign_h + floorf((band.size.y - sign_h - bh) * 0.5))
	_rail_hist.position = Vector2(band.end.x - side_w, band.position.y)
	_rail_hist.size = Vector2(side_w, band.size.y)
	_rail_hist.queue_redraw()
	_table.sign_rect = Rect2(Vector2(band.position.x + 8.0, band.position.y + 4.0), Vector2(minf(side_w, 260.0), sign_h - 10.0))


func _put_row(row: Array, y: float, h: float, x0: float, w: float) -> void:
	var share := 0.0
	for c in row:
		share += float(c[1])
	var unit := (w - GAP * float(row.size() - 1)) / share
	var x := x0
	for i in row.size():
		var cw := floorf(unit * float(row[i][1])) if i < row.size() - 1 else x0 + w - x
		_put(String(row[i][0]), Rect2(x, y, cw, h))
		x += cw + GAP


func _put(key: String, r: Rect2) -> void:
	var b: Cell = _cells[key]
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	b.queue_redraw()
	var m: ChipMark = _marks[key]
	var d := floorf(clampf(minf(r.size.x, r.size.y) * 0.46, 18.0, 28.0))
	m.size = Vector2(d, d)
	m.home = r.size - Vector2(d + 3.0, d + 3.0)
	m.position = m.home


# ---- cells --------------------------------------------------------------------

func _cell(kind: String, arg) -> void:
	var key := SicBoMath.key(kind, arg)
	var b := Cell.new(kind, arg)
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # lets the felt scroll; a still tap still presses
	if Kit.desktop:
		b.tooltip_text = "%s · pays %s  (wins pay %d%%)" % [Cell.long_name(kind, arg), Cell.pay_text(kind, arg, true), 100 - int(round(Data.JP_TRIM * 100.0))]
	b.pressed.connect(func(): _place(key, kind, arg))
	_mat.add_child(b)
	_cells[key] = b
	var m := ChipMark.new()
	m.visible = false
	b.add_child(m)
	_marks[key] = m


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


func _place(key: String, kind: String, arg) -> void:
	if _rolling:
		return
	var b: Cell = _cells[key]
	var total := _table_total()
	var mx := Game.casino_max_bet()
	if not _bets.has(key) and _bets.size() >= SicBoMath.MAX_SPOTS:
		Kit.toast("%d bets a roll at most" % SicBoMath.MAX_SPOTS)
		Motion.shake(b)
		return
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
		_bets[key] = {"type": kind, "arg": arg, "amount": 0.0}
	_bets[key]["amount"] = float(_bets[key]["amount"]) + _chip
	Kit.haptic("selection")
	Kit.sound("chip")
	_update_marks()
	(_marks[key] as ChipMark).drop()
	refresh()


func _update_marks() -> void:
	var on := [0.0, 0.0, 0.0]
	for k in _marks.keys():
		var m: ChipMark = _marks[k]
		var amt := float(_bets[k]["amount"]) if _bets.has(k) else 0.0
		var won := float(_paid.get(k, 0.0))
		m.won = amt <= 0.0 and won > 0.0
		m.visible = amt > 0.0 or won > 0.0
		(_cells[k] as Cell).queue_redraw()
		m.set_amount(amt if amt > 0.0 else won)
		m.position = m.home
		m.modulate.a = 1.0
		on[_tab_of(k)] += amt
	for i in 3:
		_tabs.set_label(i, TAB_NAMES[i] + ((" · " + Game.money_short(on[i])) if on[i] > 0.0 else ""))


func _clear_winners() -> void:
	for k in _winners:
		if _cells.has(k):
			(_cells[k] as Cell).set_won(false)
	_winners = []
	if not _paid.is_empty():
		_paid = {}
		_update_marks()


func _on_undo() -> void:
	if _rolling or _undo.is_empty():
		Motion.shake(_undo_b)
		return
	Kit.tick()
	_bets = _undo.pop_back()
	_update_marks()
	refresh()


func _on_clear() -> void:
	if _rolling or _bets.is_empty():
		Motion.shake(_clear_b)
		return
	Kit.tick()
	_undo.append(_bets.duplicate(true))
	_bets = {}
	_update_marks()
	refresh()


func _on_again() -> void:
	## Rebet the last roll's bets on an empty table, or double what's there.
	if _rolling or Time.get_ticks_msec() < _again_until:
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
	Kit.sound("chip_stack")
	_again_until = Time.get_ticks_msec() + TAP_HOLD_MS
	_clear_winners()
	_undo.append(_bets.duplicate(true))
	_bets = next
	_update_marks()
	refresh()


# ---- a roll --------------------------------------------------------------------

func _on_roll() -> void:
	if _rolling:
		return
	var total := _table_total()
	if total <= 0.0:
		Kit.toast("Place a bet first")
		Motion.shake(_roll_b)
		return
	if total > Game.chips() + 0.001:
		Kit.toast("Not enough chips · tap Buy")
		Motion.shake(_roll_b)
		return
	var before := Game.chips()
	if not Game.casino_stake(total):
		Kit.toast("Table limit %s" % Game.money_short(Game.casino_max_bet()))
		Motion.shake(_roll_b)
		return
	var dice := _math.roll()
	var paid := Game.casino_pay(SicBoMath.settle(_bets_list(), dice))
	GameLog.info("casino", "Sic Bo %s: bet %s, back %s" % [str(dice), Game.money(total), Game.money(paid)])
	_last_bets = _bets.duplicate(true)
	_shown_chips = before - total
	_rolling = true
	for k in _winners:   # last roll's lit boxes go dark for this one
		(_cells[k] as Cell).set_won(false)
	_winners = []
	hold_taps()
	Kit.haptic("medium")
	status.clear_win()
	_say("No more bets", UI.SUB)
	_show_dome(true)
	refresh()
	_dome.roll_to(dice, func(): _finish(dice, paid, total))


func _show_dome(on: bool) -> void:
	## A phone: the dome rises over the felt for the roll, then fades.
	if _over_t and _over_t.is_valid():
		_over_t.kill()
	if _full:
		return
	if on:
		_over.visible = true
		_over.modulate.a = 1.0 if Motion.reduced() else 0.0
		_over.queue_redraw()
		if not Motion.reduced():
			_over_t = create_tween()
			_over_t.tween_property(_over, "modulate:a", 1.0, 0.2)
		return
	_over_t = create_tween()
	_over_t.tween_interval(1.2)
	_over_t.tween_property(_over, "modulate:a", 0.0, 0.3)
	_over_t.tween_callback(func(): _over.visible = false)


func _finish(dice: Array, paid: float, total: float) -> void:
	if not is_instance_valid(self):
		return
	_rolling = false
	hold_taps()
	_shown_chips = -1.0
	_last = dice.duplicate()
	_history.push_front(dice.duplicate())
	if _history.size() > HISTORY:
		_history.resize(HISTORY)
	_show_dome(false)
	# Winning boxes light up; their chips stay, gold, until the next bet.
	# Every box the roll would have paid gets a soft glow too.
	_winners = []
	_paid = {}
	var losers: Array = []
	for b in SicBoMath.all_bets():
		var k := SicBoMath.key(String(b[0]), b[1])
		if SicBoMath.wins(String(b[0]), b[1], dice):
			_winners.append(k)
	for k in _bets.keys():
		var bt: Dictionary = _bets[k]
		var back := float(bt["amount"]) * SicBoMath.payout(String(bt["type"]), bt["arg"], dice)
		if back > 0.0:
			_paid[k] = back
		else:
			losers.append(k)
	for k in _winners:
		(_cells[k] as Cell).set_won(true, _paid.has(k))
	_sweep(losers)
	_bets = {}
	_undo = []
	# Show the tab with a winning bet, else the one you were on.
	for k in _paid.keys():
		show_bet(k)
		break
	var tags := _tags(dice)
	var col: Color = UI.GOLD if paid > total + 0.001 or Game.jackpot_pending() > 0.0 else (UI.TEXT if paid > 0.0 else UI.SUB)
	_say(tags, col)
	_draw_history()
	var at := _dome.get_global_rect().get_center() if _dome.is_visible_in_tree() else Vector2.INF
	if is_real_win(paid, total):
		Kit.sound("chip_pay")
		Kit.sound("win_big" if paid >= total * BIG_X else "win_small")
		if paid >= total * BIG_X:
			_table.flash()
	win_fx(paid, total, 10.0, at)
	refresh()


func _sweep(keys: Array) -> void:
	## Losing chips slide to the dome and fade (Less motion: they just go).
	if _sweep_t and _sweep_t.is_valid():
		_sweep_t.kill()
	var marks: Array = []
	for k in keys:
		var m: ChipMark = _marks[k]
		if m.visible:
			marks.append(m)
	if marks.is_empty():
		_update_marks.call_deferred()
		return
	if Motion.reduced():   # reduced-checked
		_update_marks()
		return
	_sweep_t = create_tween().set_parallel(true)
	var to := _dome.get_global_rect().get_center()
	for m in marks:
		var mm: ChipMark = m
		var target := mm.position + (to - mm.get_global_rect().get_center()) * 0.35
		_sweep_t.tween_property(mm, "position", target, Motion.d(0.4)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_sweep_t.tween_property(mm, "modulate:a", 0.0, Motion.d(0.4))
	_sweep_t.chain().tween_callback(func():
		if is_instance_valid(self):
			_update_marks())


func _tags(dice: Array) -> String:
	## The roll in a few words: "11 · Big · Odd", "Triple 4s".
	var t := SicBoMath.total(dice)
	if SicBoMath.is_triple(dice):
		return "%d · Triple %ds" % [t, int(dice[0])]
	return "%d · %s · %s" % [t, "Small" if t <= 10 else "Big", "Odd" if t % 2 == 1 else "Even"]


func _say(text: String, col: Color) -> void:
	_win_l.text = text
	_win_l.add_theme_color_override("font_color", col)
	_last_dice.dice = _last
	_last_dice.queue_redraw()
	if _band_box != null:
		var parts := text.split(" · ")
		var has_total := parts.size() > 1 and parts[0].is_valid_int()
		_band_total.text = parts[0] if has_total else ""
		_band_total.visible = has_total
		_band_tags.text = " · ".join(parts.slice(1)) if has_total else text
		_band_tags.add_theme_color_override("font_color", col if col != UI.SUB else _Table.ink(0.8))
		_band_cap.visible = has_total


func _draw_history() -> void:
	for ch in _hist_box.get_children():
		ch.queue_free()
	for i in range(1, mini(_history.size(), 6)):
		var d: Array = _history[i]
		var t := SicBoMath.total(d)
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(28, 24)
		var trip := SicBoMath.is_triple(d)
		p.add_theme_stylebox_override("panel", UI.box(UI.GOLD if trip else (UI.FELT_LINE if t >= 11 else UI.RAISED), 12))
		var l := UI.label(str(t), 13, UI.INK if trip else UI.TEXT, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		_hist_box.add_child(p)
	if _rail_hist != null:
		_rail_hist.rolls = _history
		_rail_hist.queue_redraw()


# ---- chips and the dock -------------------------------------------------------------

func _rebuild_chips() -> void:
	var d := CasinoGame.denoms(Game.casino_max_bet())
	if d == _denoms:
		return
	_denoms = d
	for ch in _chip_row.get_children():
		ch.queue_free()
	if not _denoms.has(_chip):
		var keep := CasinoGame.saved_bet("sicbo_chip")
		_chip = keep if _denoms.has(keep) else (_denoms[1] if _denoms.size() > 1 else _denoms[0])
	for i in range(_denoms.size()):
		var v: float = _denoms[i]
		var cb := ChipButton.new(v, i)
		if not Kit.desktop:
			cb.custom_minimum_size = Vector2(48, 52)
		cb.selected = is_equal_approx(v, _chip)
		cb.pressed.connect(func():
			Kit.haptic("selection")
			Kit.sound("chip_stack")
			_chip = v
			CasinoGame.save_bet("sicbo_chip", v)
			for o in _chip_row.get_children():
				if o is ChipButton:
					(o as ChipButton).selected = is_equal_approx((o as ChipButton).value, v)
					o.queue_redraw())
		_chip_row.add_child(cb)


func refresh() -> void:
	if _roll_b == null:
		return
	_rebuild_chips()
	var shown := _shown_chips if _shown_chips >= 0.0 else Game.chips()
	status.set_chips(shown)
	_again_b.text = "Rebet" if _bets.is_empty() else "×2"
	var total := _table_total()
	if _rolling:
		_roll_b.text = "Rolling"
	else:
		_roll_b.text = "Roll · " + Game.money_short(total) if total > 0.0 else "Place a bet to roll"
	set_go(_roll_b, not _rolling and total > 0.0)
	for b in [_undo_b, _clear_b, _again_b]:
		(b as Control).modulate.a = 0.4 if _rolling else 1.0


func desk_keys_text() -> String:
	return "Space roll  ·  Left/Right chip  ·  Backspace undo  ·  C clear  ·  R rebet  ·  I rules"


func desk_key(code: Key) -> bool:
	match code:
		KEY_LEFT, KEY_RIGHT:
			var i := _denoms.find(_chip)
			var j := clampi(i + (1 if code == KEY_RIGHT else -1), 0, _denoms.size() - 1)
			if j != i and j < _chip_row.get_child_count():
				press_key(_chip_row.get_child(j) as BaseButton)
			return true
		KEY_TAB:
			if not _tabs.is_visible_in_tree():
				return false
			_tabs.select((_tabs.index + 1) % TAB_NAMES.size())
			_layout()
			return true
		KEY_BACKSPACE:
			return press_key(_undo_b)
		KEY_C, KEY_DELETE:
			return press_key(_clear_b)
		KEY_R:
			return press_key(_again_b)
	return super(code)


# ---- rules ---------------------------------------------------------------------------

func details_text(_extra := "") -> String:
	var hi := 0.0
	var lo := 1.0
	for b in SicBoMath.all_bets():
		var r := SicBoMath.rtp(String(b[0]), b[1])
		hi = maxf(hi, r)
		lo = minf(lo, r)
	return super("Pays include your bet back. Each bet pays back %.1f%% or %.1f%%. Up to %d bets a roll." % [lo * 100.0, hi * 100.0, SicBoMath.MAX_SPOTS])


func info_content() -> Control:
	return _info()


func rail_info_content() -> Control:
	return _info()


func _info() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.add_child(how_to(["Pick a chip, tap a box, then roll.", "Three dice. A triple loses Small, Big, Odd and Even.", "Rebet puts your last bets back."]))
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	box.add_child(gap)
	var s := SicBoMath.SINGLE_PAYS
	var rows := [["Small, Big, Odd, Even", Cell.pay_text("small", null)],
		["A number: 1, 2 or 3 dice", "%d× %d× %d×" % [s[0] + 1, s[1] + 1, s[2] + 1]],
		["Two faces", Cell.pay_text("pair", [1, 2])],
		["A double", Cell.pay_text("double", 1)],
		["Any triple", Cell.pay_text("any_triple", null)],
		["A triple", Cell.pay_text("triple", 1)]]
	for t in [4, 5, 6, 7, 8]:
		rows.append(["Total %d or %d" % [t, 21 - t], Cell.pay_text("total", t)])
	for p in rows:
		box.add_child(pay_line(String(p[0]), String(p[1])))
	return box


# ---- pieces --------------------------------------------------------------------------

static func draw_die(ci: CanvasItem, c: Vector2, s: float, face: int, rot := 0.0, a := 1.0) -> void:
	## An ivory die seen from above, lit from the top left: red pips on 1 and
	## 4 (as in Macau), deep teal on the rest.
	var body := _Table.ivory()
	ci.draw_set_transform(c, rot)
	var half := s * 0.5
	var rr := s * 0.2
	ci.draw_colored_polygon(UI.rounded_rect_poly(Rect2(Vector2(-half, -half) + Vector2(s * 0.06, s * 0.1), Vector2(s, s)), rr), Color(UI.INK, 0.45 * a))
	ci.draw_colored_polygon(UI.rounded_rect_poly(Rect2(Vector2(-half, -half), Vector2(s, s)), rr), Color(body.darkened(0.22), a))
	ci.draw_colored_polygon(UI.rounded_rect_poly(Rect2(Vector2(-half, -half), Vector2(s * 0.97, s * 0.95)), rr * 0.95), Color(body, a))
	ci.draw_arc(Vector2(-half + rr, -half + rr), rr * 0.7, PI * 1.05, PI * 1.45, 6, Color(UI.TEXT.lightened(0.6), 0.6 * a), maxf(1.0, s * 0.03), true)
	var pip: Color = UI.ROUL_RED if face == 1 or face == 4 else UI.FELT.darkened(0.25)
	var pr := s * (0.12 if face == 1 else 0.085)
	var o := s * 0.25
	var spots: Array = []
	match face:
		1: spots = [Vector2.ZERO]
		2: spots = [Vector2(-o, -o), Vector2(o, o)]
		3: spots = [Vector2(-o, -o), Vector2.ZERO, Vector2(o, o)]
		4: spots = [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, o), Vector2(o, o)]
		5: spots = [Vector2(-o, -o), Vector2(o, -o), Vector2.ZERO, Vector2(-o, o), Vector2(o, o)]
		6: spots = [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, 0), Vector2(o, 0), Vector2(-o, o), Vector2(o, o)]
	for p in spots:
		ci.draw_circle(p + Vector2(0, s * 0.012), pr, Color(UI.INK, 0.25 * a))
		ci.draw_circle(p, pr, Color(pip, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0)


class Cell extends Button:
	## One printed box on the felt: cream ink, its name or dice, what it pays.
	var kind := ""
	var arg = null
	var won := false
	var mine := false     # one of your bets won here
	var _hover := false
	var _pulse := 0.0

	func _init(k: String, a) -> void:
		kind = k
		arg = a
		focus_mode = Control.FOCUS_NONE
		flat = true
		text = ""
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func():
			_hover = true
			queue_redraw())
		mouse_exited.connect(func():
			_hover = false
			queue_redraw())
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)
		set_process(false)

	static func pay_text(k: String, a, long := false) -> String:
		if k == "single":
			var s := SicBoMath.SINGLE_PAYS
			return ("%d×, %d× or %d×" if long else "%d·%d·%d×") % [s[0] + 1, s[1] + 1, s[2] + 1]
		return "%d×" % SicBoMath.back_x(k, a)

	static func long_name(k: String, a) -> String:
		match k:
			"small": return "Small: 4 to 10"
			"big": return "Big: 11 to 17"
			"odd": return "Odd total"
			"even": return "Even total"
			"single": return "Number %d on 1, 2 or 3 dice" % int(a)
			"pair": return "%d and %d both show" % [int(a[0]), int(a[1])]
			"double": return "Two or more %ds" % int(a)
			"any_triple": return "Any triple"
			"triple": return "Three %ds" % int(a)
			"total": return "Total %d" % int(a)
		return k

	func set_won(on: bool, yours := false) -> void:
		won = on
		mine = on and yours
		_pulse = 1.6 if on and yours and not Motion.reduced() else 0.0
		set_process(_pulse > 0.0)
		queue_redraw()

	func _process(d: float) -> void:
		_pulse = maxf(0.0, _pulse - d)
		queue_redraw()
		if _pulse <= 0.0:
			set_process(false)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 12.0 or r.size.y < 12.0:
			return
		var ink := SicBoPage._Table.ink(0.75)
		var rad := minf(8.0, r.size.y * 0.18)
		var fill := Color(UI.INK, 0.16)
		if is_pressed():
			fill = Color(UI.INK, 0.32)
		elif _hover:
			fill = Color(UI.TEXT, 0.07)
		if won:
			fill = Color(UI.GOLD, 0.16 if mine else 0.08)
		draw_colored_polygon(UI.rounded_rect_poly(r.grow(-1.0), rad), fill)
		var edge: Color = UI.GOLD if mine else (Color(UI.GOLD, 0.7) if won else ink)
		draw_polyline(_closed(UI.rounded_rect_poly(r.grow(-1.0), rad)), edge, 2.5 if mine else 1.2, true)
		if mine and _pulse > 0.0:
			var a := 0.5 * absf(sin(_pulse * 6.0))
			draw_polyline(_closed(UI.rounded_rect_poly(r.grow(-4.0), maxf(2.0, rad - 3.0))), Color(UI.GOLD, a), 3.0, true)
		var cream := SicBoPage._Table.ivory()
		var pay := pay_text(kind, arg)
		var pay_fs := int(clampf(r.size.y * 0.2, 11.0, 15.0))
		var show_pay := r.size.y >= 42.0 and r.size.x >= 34.0
		var top_h := r.size.y - (float(pay_fs) + 6.0 if show_pay else 0.0)
		var mid := Vector2(r.size.x * 0.5, top_h * 0.5 + 2.0)
		match kind:
			"small", "big", "odd", "even":
				var word := kind.to_upper()
				var fs := int(clampf(minf(r.size.y * 0.34, r.size.x / float(word.length()) * 0.95), 14.0, 34.0))
				_text(UI.DISPLAY, word, Vector2(0, mid.y + fs * 0.35 - (fs * 0.18 if kind in ["small", "big"] and r.size.y > 60.0 else 0.0)), fs, cream)
				if kind in ["small", "big"] and r.size.y > 60.0:
					var sub := "4 to 10" if kind == "small" else "11 to 17"
					_text(UI.SEMI, sub, Vector2(0, mid.y + fs * 0.35 + fs * 0.55), int(clampf(fs * 0.4, 11.0, 14.0)), ink)
			"total":
				var fs := int(clampf(minf(top_h * 0.62, r.size.x * 0.5), 14.0, 34.0))
				_text(UI.DISPLAY, str(int(arg)), Vector2(0, mid.y + fs * 0.36), fs, cream)
			"single":
				var s := clampf(minf(top_h * 0.66, r.size.x * 0.5), 14.0, 38.0)
				SicBoPage.draw_die(self, mid, s, int(arg))
			"pair":
				var s := clampf(minf(top_h * 0.5, r.size.x * 0.34), 10.0, 24.0)
				SicBoPage.draw_die(self, mid + Vector2(-s * 0.58, 0), s, int(arg[0]))
				SicBoPage.draw_die(self, mid + Vector2(s * 0.58, 0), s, int(arg[1]))
			"double":
				var s := clampf(minf(top_h * 0.42, r.size.x * 0.36), 10.0, 22.0)
				SicBoPage.draw_die(self, mid + Vector2(-s * 0.55, 0), s, int(arg))
				SicBoPage.draw_die(self, mid + Vector2(s * 0.55, 0), s, int(arg))
			"triple":
				var s := clampf(minf(top_h * 0.4, r.size.x * 0.28), 9.0, 20.0)
				SicBoPage.draw_die(self, mid + Vector2(0, -s * 0.5), s, int(arg))
				SicBoPage.draw_die(self, mid + Vector2(-s * 0.55, s * 0.45), s, int(arg))
				SicBoPage.draw_die(self, mid + Vector2(s * 0.55, s * 0.45), s, int(arg))
			"any_triple":
				var s := clampf(minf(top_h * 0.34, r.size.x * 0.2), 9.0, 18.0)
				if r.size.x > s * 5.0 and r.size.y >= 44.0:
					for i in 3:
						SicBoPage.draw_die(self, mid + Vector2((float(i) - 1.0) * s * 1.15, -s * 0.35), s, i * 2 + 1)
					_text(UI.SEMI, "ANY TRIPLE", Vector2(0, mid.y + s * 0.65 + 8.0), int(clampf(s * 0.62, 10.0, 13.0)), cream)
				else:
					var fs := int(clampf(r.size.y * 0.26, 12.0, 18.0))
					_text(UI.DISPLAY, "ANY TRIPLE", Vector2(0, mid.y + fs * 0.35), fs, cream)
		if show_pay:
			# A chip in the corner: the pay moves left of it, never under it.
			var room := r.size.x
			for ch in get_children():
				if ch is Control and (ch as Control).visible:
					room = minf(room, (ch as Control).position.x - 2.0)
			var pw := UI.SEMI.get_string_size(pay, HORIZONTAL_ALIGNMENT_LEFT, -1, pay_fs).x
			var x := (r.size.x - pw) * 0.5
			if x + pw > room:
				x = maxf(4.0, room - pw)
			draw_string(UI.SEMI, Vector2(x, r.size.y - 6.0), pay, HORIZONTAL_ALIGNMENT_LEFT, -1, pay_fs, UI.GOLD if won else ink)

	func _text(f: Font, t: String, at: Vector2, fs: int, col: Color) -> void:
		draw_string(f, Vector2(0, at.y), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)

	static func _closed(p: PackedVector2Array) -> PackedVector2Array:
		var q := p.duplicate()
		if q.size() > 0:
			q.append(q[0])
		return q


class ChipMark extends Control:
	## The chips on a box: how much is on it. After a win the chip that won
	## stays with a gold ring until the next bet.
	var amount := 0.0
	var tier := 0
	var won := false
	var home := Vector2.ZERO

	func _init() -> void:
		size = Vector2(26, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_amount(a: float) -> void:
		amount = a
		tier = CasinoGame.chip_tier(a)
		queue_redraw()

	func drop() -> void:
		## The chip lands from a little above (Less motion: it is just there).
		if Motion.reduced():   # reduced-checked
			return
		position = home - Vector2(0, 14)
		modulate.a = 0.0
		var t := create_tween().set_parallel(true)
		t.tween_property(self, "position", home, Motion.d(0.25)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(self, "modulate:a", 1.0, Motion.d(0.12))

	func _draw() -> void:
		if amount <= 0.0:
			return
		var c := size * 0.5
		var r := size.x * 0.5
		if won:
			draw_circle(c, r + 3.0, UI.GOLD)
		CasinoGame.draw_chip_stack(self, c, r, tier, CasinoGame.chip_text(amount), 2 if amount >= 2.0 * float(CasinoGame.denoms(Game.casino_max_bet())[0]) else 1)


class DiceRow extends Control:
	## A phone's result line: the last roll's three dice, small.
	var dice: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		custom_minimum_size.x = 76.0 if dice.size() == 3 else 0.0
		if dice.size() != 3:
			return
		for i in 3:
			SicBoPage.draw_die(self, Vector2(11.0 + 25.0 * float(i), size.y * 0.5), 21.0, int(dice[i]))


class HistoryRail extends Control:
	## A computer's band: the last rolls, newest at the top, each its three
	## dice, the total and a printed tag (S, B or T for a triple).
	var rolls: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ink := SicBoPage._Table.ink(0.75)
		var cream := SicBoPage._Table.ivory()
		var fs_cap := Kit.fs_caption()
		draw_string(UI.SEMI, Vector2(0, fs_cap + 2.0), "History", HORIZONTAL_ALIGNMENT_RIGHT, size.x, fs_cap, ink)
		if rolls.is_empty():
			draw_string(UI.REG, Vector2(0, fs_cap * 2.0 + 14.0), "No rolls yet", HORIZONTAL_ALIGNMENT_RIGHT, size.x, Kit.fs_secondary(), Color(ink, 0.6))
			return
		var top := float(fs_cap) + 12.0
		var row_h := clampf((size.y - top) / 6.0, 18.0, 30.0)
		var cols := 2 if size.x >= 300.0 else 1
		var per := int(floorf((size.y - top) / row_h))
		var col_w := size.x / float(cols)
		for i in mini(rolls.size(), per * cols):
			var d: Array = rolls[i]
			var ci := i / per
			var ri := i % per
			var x1 := size.x - float(ci) * col_w
			var y := top + float(ri) * row_h + row_h * 0.5
			var s := row_h * 0.62
			var a := 1.0 if i == 0 else 0.78
			var t := SicBoMath.total(d)
			var trip := SicBoMath.is_triple(d)
			var tag := "T" if trip else ("B" if t >= 11 else "S")
			var tag_col: Color = UI.GOLD if trip else (cream if t >= 11 else UI.FELT_LINE.lightened(0.25))
			draw_circle(Vector2(x1 - s * 0.6, y), s * 0.6, Color(tag_col, 0.22 * a))
			draw_string(UI.SEMI, Vector2(x1 - s * 1.2, y + s * 0.36), tag, HORIZONTAL_ALIGNMENT_CENTER, s * 1.2, int(s * 0.9), Color(tag_col, a))
			draw_string(UI.DISPLAY, Vector2(x1 - s * 3.6, y + s * 0.42), str(t), HORIZONTAL_ALIGNMENT_RIGHT, s * 2.0, int(s * 1.1), Color(cream, a))
			for k in 3:
				SicBoPage.draw_die(self, Vector2(x1 - s * 4.4 - float(2 - k) * s * 1.12, y), s, int(d[k]), 0.0, a)


class DomeView extends Control:
	## The dice under a glass dome on a brass plinth. roll_to() puts the dome
	## on, rattles the dice under it, lifts it away and lets each die settle.
	var faces: Array = [1, 4, 6]
	var _rot := [0.2, -0.3, 0.1]
	var _off := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var _land := [1.0, 1.0, 1.0]    # 0 to 1: each die's settle (1 = at rest)
	var dome := 0.0                 # 0 = on the plinth, 1 = slid away
	var lift := 0.0
	var _t := 0.0
	var _final: Array = []
	var _done: Callable
	var _running := false
	var _tick := 0.0
	var _landed := [false, false, false]
	var _shook := false
	var _from_dome := 0.0
	const T_ON := 0.22
	const T_SHAKE := 0.9
	const T_OFF := 0.35
	const T_LAND := 0.08

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func _len() -> float:
		return T_ON + T_SHAKE + T_OFF + T_LAND * 2.0 + 0.3

	func roll_to(d: Array, done: Callable) -> void:
		_final = d.duplicate()
		_done = done
		if Motion.reduced():   # reduced-checked: no rattle, the faces show
			faces = _final.duplicate()
			_rot = [0.0, 0.0, 0.0]
			_off = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
			_land = [1.0, 1.0, 1.0]
			dome = 1.0
			lift = 0.0
			queue_redraw()
			Kit.sound("dice_land")
			_done.call()
			return
		_t = 0.0
		_tick = 0.0
		_from_dome = dome
		_landed = [false, false, false]
		_shook = false
		_running = true
		set_process(true)

	func _process(delta: float) -> void:
		if not _running:
			set_process(false)
			return
		_t += delta / maxf(0.05, Motion.d(1.0))
		var t := _t
		# 1. The dome comes back on.
		if t < T_ON:
			dome = lerpf(_from_dome, 0.0, _ease_out(t / T_ON))
		elif t < T_ON + T_SHAKE:
			# 2. The rattle: the dome lifts a little and shakes; the dice tumble.
			dome = 0.0
			if not _shook:
				_shook = true
				Kit.sound("dice_shake")
			var u := (t - T_ON) / T_SHAKE
			lift = 6.0 * sin(u * PI) + 2.0 * sin(t * 60.0)
			_tick -= delta
			if _tick <= 0.0:
				_tick = 0.06
				for i in 3:
					faces[i] = randi_range(1, 6)
					_rot[i] = randf_range(-0.8, 0.8)
					_off[i] = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.08
					_land[i] = 0.0
		else:
			# 3. The dome slides away; each die settles with a small bounce.
			lift = 0.0
			var v := (t - T_ON - T_SHAKE) / T_OFF
			dome = _ease_quint(clampf(v, 0.0, 1.0))
			for i in 3:
				var start := T_ON + T_SHAKE + float(i) * T_LAND
				var p := clampf((t - start) / 0.25, 0.0, 1.0)
				if p > 0.0 and not _landed[i]:
					_landed[i] = true
					faces[i] = int(_final[i])
					Kit.sound("dice_land")
				if _landed[i]:
					_land[i] = p
					_rot[i] = lerpf(_rot[i], 0.0, p)
					_off[i] = (_off[i] as Vector2).lerp(Vector2.ZERO, p)
		queue_redraw()
		if t >= _len():
			_running = false
			dome = 1.0
			for i in 3:
				faces[i] = int(_final[i])
				_rot[i] = 0.0
				_off[i] = Vector2.ZERO
				_land[i] = 1.0
			queue_redraw()
			if _done.is_valid():
				_done.call()

	static func _ease_out(x: float) -> float:
		return 1.0 - pow(1.0 - x, 3.0)

	static func _ease_quint(x: float) -> float:
		return 1.0 - pow(1.0 - x, 5.0)

	func _draw() -> void:
		var R := minf(size.x * 0.5, size.y * 0.72)
		if R < 20.0:
			return
		var c := Vector2(size.x * 0.5, size.y * 0.56)
		var brass := SicBoPage._Table.brass()
		var brass_hi := UI.GOLD
		var brass_lo := SicBoPage._Table.brass().darkened(0.45)
		var walnut := SicBoPage._Table.walnut()
		# Plinth: a soft shadow on the felt, a walnut foot, a brass ring, the tray.
		var ey := 0.42   # the plinth is seen from a little above
		_ellipse(c + Vector2(0, R * 0.14), R * 0.86, R * 0.86 * ey, Color(UI.INK, 0.45))
		_ellipse(c + Vector2(0, R * 0.08), R * 0.8, R * 0.8 * ey, walnut.darkened(0.3))
		_ellipse(c + Vector2(0, R * 0.05), R * 0.8, R * 0.8 * ey, walnut)
		_ellipse(c, R * 0.76, R * 0.76 * ey, brass_lo)
		_ellipse(c - Vector2(0, R * 0.015), R * 0.74, R * 0.74 * ey, brass)
		_ellipse_arc(c - Vector2(0, R * 0.02), R * 0.73, R * 0.73 * ey, PI * 1.05, PI * 1.95, Color(brass_hi, 0.85), 1.6)
		_ellipse(c - Vector2(0, R * 0.02), R * 0.62, R * 0.62 * ey, UI.FELT.darkened(0.45))
		_ellipse(c - Vector2(0, R * 0.01), R * 0.58, R * 0.58 * ey, UI.FELT.darkened(0.3))
		# The dice, in a triangle in the tray.
		var s := R * 0.3
		var spots := [Vector2(-0.3, 0.04), Vector2(0.3, 0.04), Vector2(0.0, -0.2)]
		var order := [2, 0, 1]   # the back die first
		for i in order:
			var p: Vector2 = c + Vector2(spots[i].x * R + (_off[i] as Vector2).x * R, (spots[i].y + (_off[i] as Vector2).y) * R - s * 0.2)
			var bounce := 0.0 if float(_land[i]) >= 1.0 else absf(sin(float(_land[i]) * PI * 2.0)) * (1.0 - float(_land[i])) * s * 0.35
			SicBoPage.draw_die(self, p - Vector2(0, bounce), s, int(faces[i]), float(_rot[i]))
		# The dome: clear glass with a brass band and knob. It slides up and fades.
		var da := 1.0 - dome
		if da <= 0.01:
			return
		var dc := c - Vector2(0, R * 0.02 + lift + dome * R * 0.5)
		var dr := R * 0.66
		var pts := PackedVector2Array()
		for k in 33:
			var a := PI + PI * float(k) / 32.0
			pts.append(dc + Vector2(cos(a) * dr, sin(a) * dr * 0.95))
		for k in 17:
			var a := PI * float(k) / 16.0
			pts.append(dc + Vector2(cos(a) * dr, sin(a) * dr * ey))
		draw_colored_polygon(pts, Color(UI.TEXT, 0.1 * da))
		var rim := PackedVector2Array()
		for k in 33:
			var a := PI + PI * float(k) / 32.0
			rim.append(dc + Vector2(cos(a) * dr, sin(a) * dr * 0.95))
		draw_polyline(rim, Color(UI.TEXT, 0.45 * da), 1.5, true)
		# Glints on the glass.
		_arc_on(dc, dr * 0.86, dr * 0.82, PI * 1.12, PI * 1.38, Color(UI.TEXT.lightened(0.5), 0.55 * da), maxf(2.0, R * 0.035))
		_arc_on(dc, dr * 0.7, dr * 0.66, PI * 1.62, PI * 1.72, Color(UI.TEXT.lightened(0.5), 0.3 * da), maxf(1.5, R * 0.02))
		# The brass band at its foot and the knob on top.
		_ellipse_arc(dc, dr, dr * ey, 0.0, TAU, Color(brass, da), maxf(3.0, R * 0.05))
		_ellipse_arc(dc - Vector2(0, R * 0.012), dr, dr * ey, PI * 1.05, PI * 1.95, Color(brass_hi, da), 1.4)
		var kp := dc - Vector2(0, dr * 0.95 + R * 0.05)
		draw_circle(kp + Vector2(0, R * 0.05), R * 0.05, Color(brass_lo, da))
		draw_circle(kp, R * 0.07, Color(brass, da))
		draw_circle(kp - Vector2(R * 0.022, R * 0.025), R * 0.025, Color(brass_hi, da))

	func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for k in 48:
			var a := TAU * float(k) / 48.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _ellipse_arc(c: Vector2, rx: float, ry: float, a0: float, a1: float, col: Color, w: float) -> void:
		var pts := PackedVector2Array()
		for k in 41:
			var a := lerpf(a0, a1, float(k) / 40.0)
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, col, w, true)

	func _arc_on(c: Vector2, rx: float, ry: float, a0: float, a1: float, col: Color, w: float) -> void:
		_ellipse_arc(c, rx, ry * 0.95, a0, a1, col, w)


class _Table extends Control:
	## The table under the boxes: a walnut rail with a brass inlay, deep felt
	## under a pool of light, the printed frame, and on a computer the band's
	## neon sign. Static: it redraws only on a resize or a big win's flash.
	var page: SicBoPage
	var felt_rect := Rect2()
	var band_rect := Rect2()
	var mat_rect := Rect2()
	var sign_rect := Rect2()
	var _flash := 0.0

	func _init(p: SicBoPage) -> void:
		page = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	# Tones mixed from UI tokens until the foundation's UI.WALNUT, UI.BRASS
	# and UI.IVORY exist (then swap these bodies for them).
	static func walnut() -> Color:
		return UI.WARN.darkened(0.7)

	static func brass() -> Color:
		return UI.GOLD.darkened(0.22)

	static func ivory() -> Color:
		return UI.TEXT.lerp(UI.SHIB_FACE, 0.3).lightened(0.3)

	static func ink(a := 0.7) -> Color:
		## The printed felt ink: cream, a little see-through.
		return Color(UI.GOLD.lerp(UI.TEXT, 0.45), a)

	func sign_h(band: Rect2) -> float:
		return floorf(clampf(band.size.y * 0.3, 44.0, 72.0))

	func flash() -> void:
		## A big win: the sign's bulbs chase for a moment (still under Less motion).
		_flash = 2.4
		set_process(true)

	func _process(d: float) -> void:
		_flash = maxf(0.0, _flash - d)
		queue_redraw()
		if _flash <= 0.0:
			set_process(false)

	func _draw() -> void:
		var r := felt_rect
		if r.size.x < 60.0 or r.size.y < 60.0:
			return
		var full := page._full
		var rail := clampf(r.size.x * 0.018, 14.0, 24.0) if full else 7.0
		var radius := clampf(r.size.y * 0.06, 16.0, 40.0) if full else 18.0
		var wal := walnut()
		# Walnut rail: a dark edge, the wood, a lit top edge, a brass inlay.
		draw_colored_polygon(UI.rounded_rect_poly(r.grow(2.0), radius + 2.0), Color(UI.INK, 0.6))
		draw_colored_polygon(UI.rounded_rect_poly(r, radius), wal.darkened(0.35))
		draw_colored_polygon(UI.rounded_rect_poly(r.grow(-2.0), radius - 2.0), wal)
		if full:   # grain: long soft streaks along the rail
			for k in 5:
				var g := r.grow(-3.0 - float(k) * rail * 0.18)
				draw_polyline(_closed(UI.rounded_rect_poly(g, maxf(4.0, radius - 3.0 - float(k) * rail * 0.18))), Color(wal.lightened(0.25), 0.12), 1.0, true)
		draw_polyline(CasinoGame._top_edge(r.grow(-2.5), radius - 2.5), Color(UI.TEXT, 0.18), 1.2, true)
		var felt := r.grow(-rail)
		var fr := maxf(6.0, radius - rail)
		draw_colored_polygon(UI.rounded_rect_poly(felt.grow(1.5), fr + 1.5), brass().darkened(0.3))
		draw_colored_polygon(UI.rounded_rect_poly(felt.grow(0.5), fr + 0.5), Color(UI.INK, 0.7))
		draw_colored_polygon(UI.rounded_rect_poly(felt, fr), UI.FELT.darkened(0.3))
		# A warm pool of light in the middle (soft steps), darker to the edges.
		var pool := Color(UI.FELT.lightened(0.12).lerp(UI.GOLD, 0.06), 0.075)
		for k in 18:
			var t := float(k + 1) / 19.0
			var rr := Rect2(felt.position + felt.size * t * 0.22, felt.size * (1.0 - t * 0.44))
			draw_colored_polygon(UI.rounded_rect_poly(rr, maxf(4.0, minf(rr.size.x, rr.size.y) * 0.45)), pool)
		# The weave, faint.
		var weave := Color(UI.TEXT, 0.022)
		var x := felt.position.x - felt.size.y
		while x < felt.end.x:
			var a := Vector2(x, felt.end.y)
			var b := Vector2(x + felt.size.y, felt.position.y)
			var lo := maxf(0.0, (felt.position.x - a.x) / felt.size.y)
			var hi := minf(1.0, (felt.end.x - a.x) / felt.size.y)
			if hi > lo:
				draw_line(a.lerp(b, lo), a.lerp(b, hi), weave, 1.0)
			x += 9.0
		if not full:
			return
		# Printed: a double line round the boxes, a single one under the band.
		var m := mat_rect.grow(8.0)
		draw_polyline(_closed(UI.rounded_rect_poly(m, 10.0)), ink(0.45), 1.2, true)
		draw_polyline(_closed(UI.rounded_rect_poly(m.grow(4.0), 13.0)), ink(0.25), 1.0, true)
		# The band: a spotlight under the dome, the sign on the left.
		var dc := page._dome.position + page._dome.size * Vector2(0.5, 0.6)
		var lr := minf(page._dome.size.x * 0.6, dc.y - felt.position.y - 4.0)   # the light stays on the felt
		for k in 6:
			var t := float(k + 1) / 6.0
			draw_circle(dc, lr * (1.0 - t * 0.5), Color(UI.FELT.lightened(0.18), 0.07))
		_sign()

	func _sign() -> void:
		## SIC BO in red neon: a soft glow, the hot core, a row of bulbs under
		## it that chase on a big win (lit and still otherwise).
		var s := sign_rect
		if s.size.x < 80.0:
			return
		var fs := int(clampf(s.size.y * 0.62, 22.0, 44.0))
		var f: Font = UI.DISPLAY
		var word := "SIC BO"
		var base := Vector2(s.position.x + 6.0, s.position.y + fs * 0.92)
		for k in 3:   # glow
			draw_string_outline(f, base, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10 - k * 3, Color(UI.RED, 0.10 + 0.05 * float(k)))
		draw_string_outline(f, base, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, Color(UI.RED, 0.9))
		draw_string(f, base, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.FLASH)
		var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var sub_fs := int(clampf(fs * 0.36, 11.0, 15.0))
		draw_string(UI.SEMI, Vector2(base.x + w + 12.0, base.y), "THREE DICE", HORIZONTAL_ALIGNMENT_LEFT, -1, sub_fs, ink(0.8))
		# Bulbs under the word.
		var n := int(clampf(w / 14.0, 6.0, 18.0))
		var y := base.y + 9.0
		var phase := int(_flash * 12.0)
		for i in n:
			var p := Vector2(base.x + 4.0 + (w - 8.0) * float(i) / float(maxi(1, n - 1)), y)
			var on := _flash <= 0.0 or Motion.reduced() or (i + phase) % 3 != 0
			var bulb := UI.GOLD.lerp(UI.FLASH, 0.4) if on else UI.GOLD.darkened(0.7)
			if on and _flash > 0.0:
				draw_circle(p, 5.0, Color(UI.GOLD, 0.25))
			draw_circle(p, 2.2, bulb)

	static func _closed(p: PackedVector2Array) -> PackedVector2Array:
		var q := p.duplicate()
		if q.size() > 0:
			q.append(q[0])
		return q
