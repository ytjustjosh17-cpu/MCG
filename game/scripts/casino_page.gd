class_name CasinoPage
extends Page
## Sol Casino: the cage (buy chips, cash out), the table limits and the games.
## Opened by unlock nodes in the RBP tree: Sol Casino (slots) and High
## tables (roulette and blackjack). Tree nodes last through every rebirth.

const GAMES := [
	# id, title, subtitle, page script, arg, gate ("slots" = Sol Casino, "tables" = High tables)
	["forge", "Sun Forge", "Tumbling gems", "res://scripts/forge_page.gd", "forge", "slots"],
	["classic", "Red Sun Classic", "Steady small wins", "res://scripts/slots_page.gd", "classic", "slots"],
	["neon", "Neon Reef", "A balanced slot", "res://scripts/slots_page.gd", "neon", "slots"],
	["vault", "Iron Vault", "Rare big wins", "res://scripts/slots_page.gd", "vault", "slots"],
	["crash", "Crash", "Cash out in time", "res://scripts/crash_page.gd", "", "slots"],
	["plinko", "Plinko", "Drop a ball", "res://scripts/plinko_page.gd", "", "slots"],
	["roulette", "Roulette", "One zero wheel", "res://scripts/roulette_page.gd", "", "tables"],
	["blackjack", "Blackjack", "Beat the dealer", "res://scripts/blackjack_page.gd", "", "tables"],
	["poker", "Video poker", "Jacks or better", "res://scripts/video_poker_page.gd", "", "tables"],
	["races", "Races", "Back a car", "res://scripts/race_page.gd", "", "tables"],
	["tower", "Tower", "Climb, then cash out", "res://scripts/tower_page.gd", "", "tables"],
]

var _locked: VBoxContainer
var _unlock: Button
var _open: VBoxContainer
var _chips: Label
var _jp: Label
var _stats: Row
var _table_rows: Array = []
var _wheel_row: Row


func _init() -> void:
	super("Casino", true)


func build() -> void:
	wide = true   # landscape: wallet on the left, the games on the right
	var sign := CasinoArt.new("sign")
	sign.custom_minimum_size = Vector2(0, 76)
	sign.clip_contents = true
	var sc := card()
	sc.add_child(sign)
	_sign_card = sc.get_parent() as Control
	# The shared jackpot rides on the sign, in gold: the one figure of hope.
	_jp = UI.label("", 15, UI.GOLD, true)
	_jp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_jp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_jp.offset_top = -24
	_jp.offset_bottom = -4
	_jp.add_theme_color_override("font_outline_color", UI.INK)
	_jp.add_theme_constant_override("outline_size", 6)
	sign.add_child(_jp)
	# Locked: one clear way in, and a dimmed look at what's inside.
	_locked = VBoxContainer.new()
	_locked.add_theme_constant_override("separation", 12)
	body.add_child(_locked)
	var l := UI.label("Sol Casino opens with a node in the Rebirth tree.", 15, UI.SUB)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_locked.add_child(l)
	_unlock = UI.pill("", UI.TEXT, UI.INK, 17, 24)
	_unlock.custom_minimum_size = Vector2(0, 52)
	_unlock.pressed.connect(_on_unlock)
	Kit.press_fx(_unlock)
	_locked.add_child(_unlock)
	_locked.add_child(UI.label("Inside: %d games and a free daily wheel" % GAMES.size(), 15, UI.TEXT, true))
	var teaser := _games_grid(false)
	teaser.modulate.a = 0.5
	_locked.add_child(teaser)
	# Open: wallet and wheel (left in landscape), the games (right).
	_open = VBoxContainer.new()
	_open.add_theme_constant_override("separation", 12)
	body.add_child(_open)
	_cols = BoxContainer.new()
	_cols.add_theme_constant_override("separation", 16)
	_open.add_child(_cols)
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", 12)
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cols.add_child(_left)
	_right = VBoxContainer.new()
	_right.add_theme_constant_override("separation", 12)
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cols.add_child(_right)
	_left.add_child(_wallet())
	# The free daily wheel: a banner only while a spin is waiting.
	_wheel_card = PanelContainer.new()
	_wheel_card.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 16))
	_left.add_child(_wheel_card)
	_wheel_row = Row.new("", "", true)
	_wheel_row.set_lead(CasinoArt.new("wheel", 40.0))
	_wheel_row.pressed.connect(func():
		Kit.tick()
		WheelSheet.open())
	_wheel_card.add_child(_wheel_row)
	# Stats under the wallet sideways, under the games upright (so the games
	# are near the top of the page).
	_extra = VBoxContainer.new()
	_extra.add_theme_constant_override("separation", 12)
	_left.add_child(_extra)
	# Your stats: the all-time result here, every game's numbers one tap away.
	var stc := PanelContainer.new()
	stc.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 16))
	_extra.add_child(stc)
	_stats = Row.new("stats", "", true)
	_stats.pressed.connect(func():
		Kit.tick()
		push_page.emit(CasinoStatsPage.new()))
	stc.add_child(_stats)
	# Continue: the last three games you played, with what's waiting in them.
	_recent_head = UI.label("Continue", 17, UI.TEXT, true)
	_right.add_child(_recent_head)
	_recent = HBoxContainer.new()
	_recent.add_theme_constant_override("separation", 10)
	_right.add_child(_recent)
	# The games, grouped the way they open.
	for grp in GROUPS:
		var hh := HBoxContainer.new()
		hh.add_theme_constant_override("separation", 8)
		_right.add_child(hh)
		var gl := UI.label(String(grp[0]), 17, UI.TEXT, true)
		gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hh.add_child(gl)
		if String(grp[0]) == "High tables":
			_tables_lock = UI.label("", 13, UI.SUB)
			hh.add_child(_tables_lock)
		var grid := _games_grid(true, grp[1])
		_grids.append(grid)
		_right.add_child(grid)
	var fine := UI.label("The house keeps a small edge. Each game's info button shows its return.", 13, UI.SUB)
	fine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right.add_child(fine)
	_apply_cols()
	Kit.layout_changed.connect(func(_land: bool): _apply_cols())


const GROUPS := [
	["Slots", ["forge", "classic", "neon", "vault"]],
	["Quick games", ["crash", "plinko"]],
	["High tables", ["roulette", "blackjack", "poker", "races", "tower"]],
]

var _wheel_card: PanelContainer
var _recent_head: Label
var _recent: HBoxContainer
var _recent_sig := "-"
var _tables_lock: Label
var _grids: Array = []
var _cols: BoxContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _sign_card: Control
var _extra: VBoxContainer


func _apply_cols() -> void:
	## Portrait: one column. Landscape: wallet left (fixed), games right; the
	## sign is left out sideways so the games are on the first screen.
	if _cols == null:
		return
	_cols.vertical = not Kit.landscape
	_left.custom_minimum_size.x = 300.0 if Kit.landscape else 0.0
	_left.size_flags_horizontal = Control.SIZE_FILL if Kit.landscape else Control.SIZE_EXPAND_FILL
	if _sign_card != null:
		_sign_card.visible = not Kit.landscape
	for g in _grids:
		(g as GridContainer).columns = 3 if Kit.landscape else 2
	var to: Control = _left if Kit.landscape else _open
	if _extra.get_parent() != to:
		_extra.get_parent().remove_child(_extra)
		to.add_child(_extra)
	_fit_column()


func _title_band() -> void:
	## Upright, "CASINO" sits in the top band beside the cash pill when it
	## fits (it always does unless cash runs very long), so the games start a
	## row higher. Sideways the title is in the left column already.
	var gap := body.get_child(0) as Control if body.get_child_count() > 0 else null
	if gap == null or gap is Label or _title_label == null:
		return
	var on := false
	if not Kit.landscape and is_inside_tree():
		var pill := get_tree().root.find_child("CashPill", true, false) as Control
		var pw := pill.size.x if pill != null and pill.visible else 200.0
		var tw := UI.DISPLAY.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_label.get_theme_font_size("font_size")).x
		on = tw + 16.0 <= Kit.screen().x - 32.0 - pw
	if gap.visible == on:
		gap.visible = not on


const SHORT_NAMES := {"classic": "Red Sun"}   # for a tile too narrow for the full name


static func _fit_name(l: Label, base: int, gid: String) -> void:
	## A game's name on a narrow tile: a size smaller (never under 13), then
	## its short form, so it is never cut off with "...".
	if l.size.x < 2.0:
		return
	var full := String(l.get_meta("full", l.text))
	l.set_meta("full", full)
	var f: Font = l.get_theme_font("font")
	var fs := base
	while fs > 13 and f.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x:
		fs -= 1
	var t := full
	if f.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x:
		t = String(SHORT_NAMES.get(gid, full))
	if l.text != t:
		l.text = t
	if l.get_theme_font_size("font_size") != fs:
		l.add_theme_font_size_override("font_size", fs)


func _fit_chips() -> void:
	## The full amount when it fits beside the two buttons, else the short form.
	if _chips == null:
		return
	var full := Game.money(Game.chips())
	var room := _chips.size.x if _chips.size.x > 0.0 else 140.0
	var t := full if UI.DISPLAY.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x <= room else Game.money_short(Game.chips())
	if _chips.text != t:
		_chips.text = t


func _wallet() -> Control:
	## One compact row for the money: your chips, then Buy chips and Cash out.
	## (The jackpot rides on the sign; sideways, where the sign is hidden, it
	## shows here as one gold line. Limits live in the stats row.)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 16, 16, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", -2)
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(cv)
	cv.add_child(UI.label("Your chips", 13, UI.SUB))
	_chips = UI.display("", 24)
	_chips.clip_text = true
	_chips.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_chips.resized.connect(_fit_chips)
	cv.add_child(_chips)
	var buy := UI.pill("Buy chips", UI.TEXT, UI.INK, 15, 16)
	buy.custom_minimum_size = Vector2(96, 48)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.pressed.connect(func():
		Kit.tick()
		if Game.cash < 0.01:
			Kit.toast("No cash to spend")
			return
		TradeSheet.open("chips", "", "chips_in"))
	Kit.press_fx(buy)
	top.add_child(buy)
	var out := UI.pill("Cash out", UI.RAISED, UI.TEXT, 15, 16)
	out.custom_minimum_size = Vector2(92, 48)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.pressed.connect(func():
		Kit.tick()
		if Game.chips() < 0.01:
			Kit.toast("No chips to cash out")
			return
		TradeSheet.open("chips", "", "chips_out"))
	Kit.press_fx(out)
	top.add_child(out)
	_jp_land = UI.label("", 15, UI.GOLD, true)
	v.add_child(_jp_land)
	return pc


var _jp_land: Label


func _games_grid(live: bool, ids: Array = []) -> GridContainer:
	## The games as tiles, two across: each shows its picture, name and one
	## short line. The whole tile is the button. A teaser grid (locked casino)
	## takes no taps.
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for gm in GAMES:
		if not ids.is_empty() and not ids.has(String(gm[0])):
			continue
		var t := Button.new()
		t.focus_mode = Control.FOCUS_NONE
		t.custom_minimum_size = Vector2(0, 124)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_stylebox_override("normal", UI.box(UI.PANEL, 16))
		t.add_theme_stylebox_override("hover", UI.box(UI.PANEL, 16))
		t.add_theme_stylebox_override("pressed", UI.box(UI.RAISED, 16))
		t.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		t.add_theme_stylebox_override("disabled", UI.box(UI.PANEL, 16))
		var m := MarginContainer.new()
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for sd in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + sd, 12)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(m)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(v)
		var ah := HBoxContainer.new()
		ah.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ah)
		var art := CasinoArt.new(String(gm[0]), 48.0)
		art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ah.add_child(art)
		var asp := Control.new()
		asp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		asp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ah.add_child(asp)
		# One small fact per tile: the jackpot, or a high return.
		var hi_ret := String(gm[0]) in ["blackjack", "poker"]
		var badge := UI.label("99%" if hi_ret else "Jackpot", 13, UI.SUB if hi_ret else UI.GOLD, true)
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ah.add_child(badge)
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(0, 6)
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sp)
		var nm := UI.label(String(gm[1]), 15, UI.TEXT, true)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.resized.connect(_fit_name.bind(nm, 15, String(gm[0])))
		v.add_child(nm)
		var sub := UI.label(String(gm[2]), 13, UI.SUB)
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sub)
		g.add_child(t)
		if not live:
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			continue
		var path: String = gm[3]
		var arg: String = gm[4]
		var table: bool = gm[5] == "tables"
		if table:
			_table_rows.append(t)
		var gid := String(gm[0])
		t.pressed.connect(func():
			Kit.tick()
			if table and not Game.tables_open():
				Kit.sheet("High tables", "Unlock High tables in the Rebirth tree (%d RBP)." % Game.path_cost("u_tables"), [
					{"text": "Open the tree", "style": "primary", "call": func(): push_page.emit(RebirthPage.new())},
					{"text": "Close", "style": "plain"}])
				return
			_open_game(gid, path, arg))
		Kit.press_fx(t)
	return g

func _open_game(gid: String, path: String, arg: String) -> void:
	Game.casino_game = gid   # per-game stats
	# Remember it for "Continue" (the three most recent, newest first).
	var rec: Array = (Game.ui.get("casino_recent", []) as Array).duplicate() if typeof(Game.ui.get("casino_recent")) == TYPE_ARRAY else []
	rec.erase(gid)
	rec.push_front(gid)
	Game.ui["casino_recent"] = rec.slice(0, 3)
	var pg = load(path).new(arg) if arg != "" else load(path).new()
	push_page.emit(pg)


static func _game(gid: String) -> Array:
	for gm in GAMES:
		if String(gm[0]) == gid:
			return gm
	return []


func _waiting(gid: String) -> String:
	## What a game is keeping for you (shown on its Continue tile).
	if gid == "tower" and Game.ui.has("tower_round"):
		return "Climb waiting"
	var f = Game.ui.get("slots_free", {})
	if typeof(f) == TYPE_DICTIONARY and String(f.get("theme", "")) == gid and int(f.get("left", 0)) > 0:
		return "%d free spins" % int(f.get("left", 0))
	return ""


func _refresh_recent() -> void:
	var rec: Array = Game.ui.get("casino_recent", []) if typeof(Game.ui.get("casino_recent")) == TYPE_ARRAY else []
	var ids: Array = []
	for r in rec:
		if not _game(String(r)).is_empty():
			ids.append(String(r))
	var sig := ",".join(ids) + "|" + ",".join(ids.map(func(x): return _waiting(x)))
	if sig == _recent_sig:
		return
	_recent_sig = sig
	for ch in _recent.get_children():
		ch.queue_free()
	_recent_head.visible = not ids.is_empty()
	_recent.visible = not ids.is_empty()
	for gid in ids:
		var gm := _game(gid)
		var t := Button.new()
		t.focus_mode = Control.FOCUS_NONE
		t.custom_minimum_size = Vector2(0, 88)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_stylebox_override("normal", UI.box(UI.PANEL, 16))
		t.add_theme_stylebox_override("hover", UI.box(UI.PANEL, 16))
		t.add_theme_stylebox_override("pressed", UI.box(UI.RAISED, 16))
		t.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var m := MarginContainer.new()
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for sd in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + sd, 10)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(m)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(v)
		var art := CasinoArt.new(gid, 36.0)
		art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(art)
		var nm := UI.label(String(gm[1]), 13, UI.TEXT, true)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.resized.connect(_fit_name.bind(nm, 13, String(gm[0])))
		v.add_child(nm)
		var w := _waiting(gid)
		if w != "":
			var wl := UI.label(w, 13, UI.GOLD)
			wl.clip_text = true
			wl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			wl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(wl)
		var path: String = gm[3]
		var arg: String = gm[4]
		var table: bool = gm[5] == "tables"
		t.pressed.connect(func():
			Kit.tick()
			if table and not Game.tables_open():
				return
			_open_game(gid, path, arg))
		Kit.press_fx(t)
		_recent.add_child(t)


func refresh() -> void:
	if _chips == null:
		return
	_title_band()
	var open := Game.casino_open()
	_locked.visible = not open
	_open.visible = open
	if not open:
		var need := Game.path_cost("u_casino")
		_unlock.text = ("Open the Rebirth tree · %d RBP" % need) if Game.rebirths() > 0 else "Opens after your first rebirth"
		Page.set_enabled(_unlock, Game.rebirths() > 0)   # before a first rebirth there is nothing to tap yet
		return
	# Locked High tables: the cost once, on the header, not five dim tiles.
	if _tables_lock != null:
		_tables_lock.text = "" if Game.tables_open() else "Rebirth tree · %d RBP" % Game.path_cost("u_tables")
	# A jackpot won on a round that was walked away from is paid and shown here.
	var left := Game.settle_jackpot()
	if left > 0.0:
		Kit.celebrate("Jackpot", "Won on your last round", "+" + Game.money_short(left))
	_jp.text = "Jackpot " + Game.money_short(Game.jackpot_pot())
	_jp_land.text = _jp.text
	_jp_land.visible = Kit.landscape
	_fit_chips()
	_wheel_card.visible = Game.wheel_ready()
	_wheel_row.set_texts("Daily wheel", "A free spin is ready", "Spin")
	_refresh_recent()
	var bet := float(Game.counters.get("casino_bet", 0.0))
	var won := float(Game.counters.get("casino_won", 0.0))
	var net := won - bet
	_stats.set_texts("Your stats", "Max bet %s · best win %s" % [Game.money_short(Game.casino_max_bet()), Game.money_short(float(Game.counters.get("casino_best", 0.0)))] if bet > 0.0 else "Max bet %s" % Game.money_short(Game.casino_max_bet()), (("+" if net >= 0.0 else "-") + Game.money_short(absf(net))) if bet > 0.0 else "")


func _on_unlock() -> void:
	Kit.tick()
	push_page.emit(RebirthPage.new())


class CasinoArt extends Control:
	## Small drawings for the casino: the sign, each slot machine, the wheel
	## and a blackjack hand. kind: sign, classic, neon, vault, roulette, blackjack.
	var kind := "sign"
	var _t := 0.0
	var _acc := 0.0

	func _init(k := "sign", side := 0.0) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if side > 0.0:
			custom_minimum_size = Vector2(side, side)

	func _ready() -> void:
		# Godot turns processing on at ready for any script with _process, so
		# set it here: only the sign's marquee animates; thumbnails draw once.
		set_process(kind == "sign")

	func _process(delta: float) -> void:
		if kind != "sign" or not is_visible_in_tree() or Game.reduce_motion:
			return
		# The marquee lights chase at 15 frames a second: plenty, and it saves battery.
		_t += delta
		_acc += delta
		if _acc >= 1.0 / 15.0:
			_acc = 0.0
			queue_redraw()

	func _draw() -> void:
		var s := size
		if kind != "sign":
			# Every game thumbnail sits on a small bevelled tile.
			var tr := Rect2(Vector2.ZERO, s)
			draw_colored_polygon(UI.rounded_rect_poly(tr, 10.0), UI.SIDE)
			draw_polyline(CasinoGame._top_edge(tr.grow(-1.0), 9.0), Color(UI.TEXT, 0.12), 1.0, true)
		match kind:
			"sign":
				# Night sky in soft bands, the red sun glowing behind the casino.
				draw_rect(Rect2(Vector2.ZERO, s), UI.SKY)
				for k in 4:
					draw_rect(Rect2(Vector2(0, s.y * 0.2 * float(k)), Vector2(s.x, s.y * 0.2)), Color(UI.HAZE, 0.06 * float(k)))
				var sun := Vector2(s.x * 0.5, s.y * 0.48)
				draw_circle(sun, s.y * 0.5, Color(UI.RED, 0.06))
				draw_circle(sun, s.y * 0.43, Color(UI.RED, 0.1))
				draw_circle(sun, s.y * 0.36, UI.RED)
				draw_rect(Rect2(Vector2(0, s.y * 0.8), Vector2(s.x, s.y * 0.2)), UI.FAR)
				# The building: a concrete block with columns and lit windows.
				var blk := Rect2(Vector2(s.x * 0.12, s.y * 0.42), Vector2(s.x * 0.76, s.y * 0.58))
				draw_rect(Rect2(blk.position + Vector2(4, 4), blk.size), Color(UI.INK, 0.5))
				draw_rect(blk, UI.SIDE)
				draw_rect(Rect2(blk.position, Vector2(blk.size.x, 3)), UI.TRACK)
				var cols := 6
				for ci in cols + 1:
					var cx := blk.position.x + 6.0 + (blk.size.x - 12.0) * float(ci) / float(cols)
					draw_rect(Rect2(Vector2(cx - 2.0, blk.position.y + s.y * 0.2), Vector2(4.0, blk.size.y - s.y * 0.2)), UI.SIDE.lerp(UI.RAISED, 0.6))
				for wi in cols:
					var wx := blk.position.x + 6.0 + (blk.size.x - 12.0) * (float(wi) + 0.5) / float(cols)
					var lit := wi != 1 and wi != 4
					draw_rect(Rect2(Vector2(wx - 5.0, blk.position.y + s.y * 0.24), Vector2(10.0, 7.0)), Color(UI.GOLD, 0.55) if lit else UI.WINDOW)
				# The marquee: a framed sign with chasing bulbs all round.
				var mq := Rect2(Vector2(blk.position.x + 8.0, blk.position.y - s.y * 0.06), Vector2(blk.size.x - 16.0, s.y * 0.22))
				draw_rect(Rect2(mq.position + Vector2(3, 3), mq.size), Color(UI.INK, 0.5))
				draw_rect(mq, UI.SIDE.lerp(UI.RAISED, 0.3))
				draw_rect(mq.grow(-5.0), UI.INK)
				var perim := 2.0 * (mq.size.x + mq.size.y)
				var nb := int(perim / 12.0)
				for i in nb:
					var d := perim * float(i) / float(nb)
					var bp := Vector2.ZERO
					if d < mq.size.x:
						bp = mq.position + Vector2(d, 2.5)
					elif d < mq.size.x + mq.size.y:
						bp = mq.position + Vector2(mq.size.x - 2.5, d - mq.size.x)
					elif d < 2.0 * mq.size.x + mq.size.y:
						bp = mq.position + Vector2(mq.size.x - (d - mq.size.x - mq.size.y), mq.size.y - 2.5)
					else:
						bp = mq.position + Vector2(2.5, mq.size.y - (d - 2.0 * mq.size.x - mq.size.y))
					var on := fmod(_t * 3.0 + float(i) * 0.5, 2.0) < 1.2
					if on:
						draw_circle(bp, 3.2, Color(UI.GOLD, 0.25))
					draw_circle(bp, 1.8, UI.GOLD if on else UI.TRACK)
				var f: Font = UI.DISPLAY
				draw_string(f, Vector2(mq.position.x, mq.position.y + mq.size.y * 0.74), "SOL CASINO", HORIZONTAL_ALIGNMENT_CENTER, mq.size.x, 28, UI.TEXT)
				# The entrance: warm light through the doors, a canopy and two steps.
				var door := Rect2(Vector2(s.x * 0.5 - s.x * 0.09, s.y * 0.8), Vector2(s.x * 0.18, s.y * 0.2))
				draw_rect(Rect2(door.position - Vector2(4, 0), door.size + Vector2(8, 0)), Color(UI.GOLD, 0.12))
				draw_rect(door, Color(UI.GOLD, 0.55))
				draw_line(Vector2(door.get_center().x, door.position.y), Vector2(door.get_center().x, door.end.y), UI.SIDE, 2.0)
				draw_rect(Rect2(Vector2(door.position.x - 10.0, door.position.y - 5.0), Vector2(door.size.x + 20.0, 5.0)), UI.TRACK)
				draw_rect(Rect2(Vector2(door.position.x - 6.0, s.y - 4.0), Vector2(door.size.x + 12.0, 4.0)), UI.RAISED)
				# Round the corners like every other picture card.
				for piece in Geometry2D.clip_polygons(UI.rect_poly(Rect2(Vector2.ZERO, s)), UI.rounded_rect_poly(Rect2(Vector2.ZERO, s), 16.0)):
					if not Geometry2D.is_polygon_clockwise(piece):
						draw_colored_polygon(piece, UI.BG)
			"forge":
				# A furnace window: an iron frame, a molten seam, gems inside.
				var fr := Rect2(Vector2(s.x * 0.08, s.y * 0.14), Vector2(s.x * 0.84, s.y * 0.72))
				draw_rect(fr, UI.SIDE)
				draw_rect(Rect2(fr.position, Vector2(fr.size.x, 3.0)), UI.RED)
				var inner := fr.grow(-4.0)
				draw_rect(inner, UI.INK)
				var cw := inner.size.x / 3.0
				var ch := inner.size.y / 2.0
				var gems := [6, 8, 0, 10, 3, 9]
				for gi in 6:
					var gc := inner.position + Vector2(cw * (float(gi % 3) + 0.5), ch * (float(gi / 3) + 0.5))
					ForgePage.ForgeGrid.draw_symbol(self, gems[gi], 5, gc, minf(cw, ch) * 1.15, 1.0, 1.0)
			"classic", "neon", "vault":
				# Tonal cabinets (red is for the one thing to tap); the classic keeps a small sun.
				var body: Color = {"classic": UI.TRACK, "neon": UI.FELT_LINE, "vault": UI.DIM}[kind]
				var r := Rect2(Vector2(s.x * 0.16, s.y * 0.1), Vector2(s.x * 0.62, s.y * 0.82))
				draw_colored_polygon(UI.rounded_rect_poly(Rect2(r.position + Vector2(1.5, 2), r.size), 5.0), Color(UI.INK, 0.5))
				draw_colored_polygon(UI.rounded_rect_poly(r, 5.0), body)
				draw_line(r.position + Vector2(3, 1.5), Vector2(r.end.x - 3, r.position.y + 1.5), Color(UI.TEXT, 0.35), 1.0, true)
				# Lamp on top.
				draw_circle(Vector2(r.get_center().x, r.position.y + s.y * 0.07), s.x * 0.05, Color(UI.GOLD, 0.8) if kind != "classic" else Color(UI.RED, 0.7))
				# The screen: three reel windows behind glass with a glare.
				var scr := Rect2(r.position + Vector2(4, s.y * 0.2), Vector2(r.size.x - 8, s.y * 0.3))
				draw_rect(scr, UI.INK)
				var syms: Array = {"classic": ["seven", "sun", "seven"], "neon": ["wild", "bell", "wild"], "vault": ["crown", "bar", "crown"]}[kind]
				for i in 3:
					var cx := scr.position.x + scr.size.x * (0.17 + 0.33 * float(i))
					if i > 0:
						draw_line(Vector2(scr.position.x + scr.size.x * 0.333 * float(i), scr.position.y + 2), Vector2(scr.position.x + scr.size.x * 0.333 * float(i), scr.end.y - 2), Color(UI.TEXT, 0.1), 1.0)
					draw_circle(Vector2(cx, scr.get_center().y), s.x * 0.06, UI.SLOT_COL[syms[i]])
				draw_line(scr.position + Vector2(2, scr.size.y * 0.25), scr.position + Vector2(scr.size.x * 0.4, 2), Color(UI.TEXT, 0.16), 2.0, true)
				# Coin tray.
				draw_rect(Rect2(r.position + Vector2(6, s.y * 0.66), Vector2(r.size.x - 12, 4)), UI.INK)
				# Lever with a ball (not red: red dots mean "claim").
				draw_line(Vector2(r.end.x, s.y * 0.5), Vector2(s.x * 0.9, s.y * 0.5), UI.SUB, 2.0)
				draw_line(Vector2(s.x * 0.9, s.y * 0.5), Vector2(s.x * 0.9, s.y * 0.2), UI.SUB, 2.0)
				CasinoGame.draw_ball(self, Vector2(s.x * 0.9, s.y * 0.17), 3.5, UI.SUB)
			"roulette":
				var c := s * 0.5
				var rad := minf(s.x, s.y) * 0.46
				for i in 37:
					var a0 := TAU * float(i) / 37.0
					var a1 := TAU * float(i + 1) / 37.0
					var col: Color = UI.ROUL_GREEN if i == 0 else (UI.ROUL_RED if i % 2 == 1 else UI.ROUL_BLACK)
					draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a0), sin(a0)) * rad, c + Vector2(cos(a1), sin(a1)) * rad]), col)
				draw_arc(c, rad, 0.0, TAU, 37, UI.GOLD.lerp(UI.SIDE, 0.4), 2.0, true)
				draw_circle(c, rad * 0.55, UI.FELT)
				draw_arc(c, rad * 0.55, 0.0, TAU, 24, UI.GOLD.lerp(UI.SIDE, 0.4), 1.0, true)
				CasinoGame.draw_ball(self, c, rad * 0.18, UI.GOLD)
				CasinoGame.draw_ball(self, c + Vector2(rad * 0.75, -rad * 0.3), 2.6)
			"wheel":
				var c := s * 0.5
				var rad := minf(s.x, s.y) * 0.44
				for i in 8:
					var a0 := TAU * float(i) / 8.0
					var a1 := TAU * float(i + 1) / 8.0
					var pts := PackedVector2Array([c])
					for k in 5:
						var a := lerpf(a0, a1, float(k) / 4.0)
						pts.append(c + Vector2(cos(a), sin(a)) * rad)
					draw_colored_polygon(pts, UI.CHIP_COL[i % UI.CHIP_COL.size()] if i % 2 == 0 else UI.RAISED)
				draw_circle(c, rad * 0.22, UI.GOLD)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -rad - 3), c + Vector2(4, -rad - 3), c + Vector2(0, -rad + 6)]), UI.RED)
			"crash":
				draw_rect(Rect2(Vector2(s.x * 0.08, s.y * 0.1), Vector2(s.x * 0.84, s.y * 0.8)), UI.INK)
				for gk in 3:
					var gy := s.y * (0.3 + 0.2 * float(gk))
					draw_line(Vector2(s.x * 0.1, gy), Vector2(s.x * 0.9, gy), Color(UI.TEXT, 0.07), 1.0)
				var pts2 := PackedVector2Array()
				for k in 12:
					var x := float(k) / 11.0
					pts2.append(Vector2(s.x * (0.14 + 0.72 * x), s.y * (0.82 - 0.62 * x * x)))
				draw_polyline(pts2, Color(UI.GOLD, 0.25), 6.0, true)
				draw_polyline(pts2, UI.GOLD, 2.5, true)
				draw_circle(pts2[pts2.size() - 1], 6.0, Color(UI.RED, 0.25))
				draw_circle(pts2[pts2.size() - 1], 3.5, UI.RED)
			"plinko":
				for row in 4:
					for k in row + 1:
						draw_circle(Vector2(s.x * 0.5 + (float(k) - float(row) * 0.5) * s.x * 0.18, s.y * (0.18 + 0.16 * float(row))), 2.5, UI.SUB)
				for k in 5:
					draw_rect(Rect2(Vector2(s.x * (0.1 + 0.165 * float(k)), s.y * 0.82), Vector2(s.x * 0.14, s.y * 0.1)), UI.GOLD if k == 0 or k == 4 else UI.RAISED)
				CasinoGame.draw_ball(self, Vector2(s.x * 0.56, s.y * 0.42), 3.5)
			"poker":
				var cards := ["cardSpadesA.png", "cardSpadesK.png", "cardSpadesQ.png"]
				var h2 := s.y * 0.78
				var w2 := h2 * 140.0 / 190.0
				for i in 3:
					var tx := load("res://assets/cards/" + cards[i]) as Texture2D
					if tx:
						draw_set_transform(Vector2(s.x * (0.12 + 0.2 * float(i)), s.y * 0.11), 0.0)
						draw_texture_rect(tx, Rect2(Vector2.ZERO, Vector2(w2, h2)), false)
				draw_set_transform(Vector2.ZERO, 0.0)
			"races":
				for k in 3:
					var y := s.y * (0.25 + 0.25 * float(k))
					draw_line(Vector2(s.x * 0.06, y + 6), Vector2(s.x * 0.94, y + 6), UI.TRACK, 1.0)
					var x := s.x * (0.25 + 0.2 * float(k))
					RacePage.draw_car(self, Vector2(x, y), 0.55, RacePage.car_color(k, k == 2))
				draw_rect(Rect2(Vector2(s.x * 0.86, s.y * 0.14), Vector2(3, s.y * 0.72)), UI.TEXT)
			"tower":
				# Three columns of boxes, the climbed ones lit, one red cross.
				var bw := s.x * 0.22
				var bh := s.y * 0.15
				for row in 4:
					for k in 3:
						var rr := Rect2(Vector2(s.x * 0.14 + float(k) * (bw + s.x * 0.04), s.y * 0.8 - float(row + 1) * (bh + s.y * 0.04)), Vector2(bw, bh))
						var col: Color = UI.RAISED
						if row < 2 and k == (row + 1) % 3:
							col = UI.GOLD
						elif row == 2 and k == 0:
							col = Color(UI.RED, 0.85)
						draw_rect(rr, col)
			"blackjack":
				var a := load("res://assets/cards/cardSpadesA.png") as Texture2D
				var k := load("res://assets/cards/cardHeartsK.png") as Texture2D
				var h := s.y * 0.86
				var w := h * 140.0 / 190.0
				if a and k:
					draw_set_transform(Vector2(s.x * 0.3, s.y * 0.1), -0.18)
					draw_texture_rect(a, Rect2(Vector2.ZERO, Vector2(w, h)), false)
					draw_set_transform(Vector2(s.x * 0.42, s.y * 0.06), 0.14)
					draw_texture_rect(k, Rect2(Vector2.ZERO, Vector2(w, h)), false)
					draw_set_transform(Vector2.ZERO, 0.0)



