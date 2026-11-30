class_name DeskCasino
extends VBoxContainer
## The casino lobby on a computer (Kit.desktop, casino open): a games library,
## not a phone list. CasinoPage builds it into its body and hands it refresh().
##   top      the sign (jackpot on its board) beside a panel of figures:
##            chips, jackpot, table limits, your result, the daily wheel
##   middle   the featured games as big picture tiles, Continue beside them
##   bottom   every game in one sortable table: kind, how it plays, pays
##            back, jackpot, rounds, result and when you last played
## Buy chips, Cash out and Stats are the page's actions in its header.

const SIGN_W := 320.0
const FEATURE_H := 176.0
const TABLE_ART := 28.0

var page: CasinoPage
var _jp: Label
var _chips: DeskPanel.Stat
var _jackpot: DeskPanel.Stat
var _limits: DeskPanel.Stat
var _result: DeskPanel.Stat
var _wheel_l: Label
var _wheel_b: Button
var _games: DeskTable
var _recent: DeskTable
var _recent_panel: DeskPanel
var _games_panel: DeskPanel
var _lock_l: Label
var _games_short: DeskTable   # the same games in fewer columns, for a narrow page
var _sign_panel: PanelContainer
var _mid: BoxContainer
var _narrow := -1
const WIDE_AT := 900.0        # under this the lobby folds: sign hidden, rows stacked, short table
var _arts := {}       # game id -> small picture for the table (made once)
var _recent_arts := {}
var _arts_short := {}


func _fold() -> void:
	## A narrow page (the inspector open beside it, a small window): no sign,
	## Featured over Continue, and the games in fewer columns.
	var room := page.size.x - 2.0 * Kit.margin()
	if room < 1.0:
		return
	var n := 1 if room < WIDE_AT else 0
	if n == _narrow:
		return
	_narrow = n
	_sign_panel.visible = n == 0
	_mid.vertical = n == 1
	_games.visible = n == 0
	_games_short.visible = n == 1
	refresh()


func _init(p: CasinoPage) -> void:
	page = p
	add_theme_constant_override("separation", 16)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_header_actions()
	_top_row()
	_middle_row()
	_games_table()


# ---- the page header: what you do with chips -----------------------------------

func _header_actions() -> void:
	if page.header_right == null:
		return
	var stats := DeskUI.button("Stats", "secondary", "Every game's rounds, wins and result")
	stats.pressed.connect(func():
		Kit.tick()
		page.push_page.emit(CasinoStatsPage.new()))
	page.header_right.add_child(stats)
	var out := DeskUI.button("Cash out", "secondary", "Turn chips back into cash")
	out.pressed.connect(func():
		Kit.tick()
		if Game.chips() < 0.01:
			Kit.toast("No chips to cash out")
			return
		TradeSheet.open("chips", "", "chips_out"))
	page.header_right.add_child(out)
	var buy := DeskUI.button("Buy chips", "primary", "Chips are what every game is played with")
	buy.pressed.connect(func():
		Kit.tick()
		if Game.cash < 0.01:
			Kit.toast("No cash to spend")
			return
		TradeSheet.open("chips", "", "chips_in"))
	page.header_right.add_child(buy)


# ---- top: the sign and the figures ---------------------------------------------

func _top_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	_sign_panel = PanelContainer.new()
	# The sign, its jackpot on the board under the marquee (as on phones).
	var sp := _sign_panel
	var sb := UI.box(UI.PANEL, Kit.radius())
	sb.set_border_width_all(1)
	sb.border_color = UI.DESK_EDGE
	sp.add_theme_stylebox_override("panel", sb)
	sp.custom_minimum_size = Vector2(SIGN_W, 0)
	sp.clip_contents = true
	row.add_child(sp)
	var sign := CasinoPage.CasinoArt.new("sign")
	sign.corner = Kit.radius()
	sign.custom_minimum_size = Vector2(SIGN_W, 132)
	sp.add_child(sign)
	_jp = UI.label("", 15, UI.GOLD, true)
	_jp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_jp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_jp.anchor_right = 1.0
	_jp.anchor_top = CasinoPage.CasinoArt.BOARD_TOP
	_jp.anchor_bottom = CasinoPage.CasinoArt.BOARD_BOTTOM
	_jp.add_theme_color_override("font_outline_color", UI.INK)
	_jp.add_theme_constant_override("outline_size", 6)
	sign.add_child(_jp)
	# The figures: one panel, a row of stats with hairlines between them.
	var fp := DeskPanel.new("")
	fp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(fp)
	# The figures flow onto a second line when the page is narrow (the
	# inspector open beside it).
	var figs := HFlowContainer.new()
	figs.add_theme_constant_override("h_separation", 24)
	figs.add_theme_constant_override("v_separation", 12)
	figs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	figs.alignment = FlowContainer.ALIGNMENT_BEGIN
	fp.body.add_child(figs)
	_chips = DeskPanel.Stat.new("Your chips", "", true, 28)
	_jackpot = DeskPanel.Stat.new("Jackpot", CasinoGame.jackpot_note().text, true, 28)
	_limits = DeskPanel.Stat.new("Table limits", "Max bet and max win a round. Both grow with your income.")
	_result = DeskPanel.Stat.new("All-time result", "What every casino round has won or lost, after the stakes. Open Stats for each game.")
	for st in [_chips, _jackpot, _limits, _result]:
		(st as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(st as Control).custom_minimum_size.x = 120.0
		figs.add_child(st)
	_limits.custom_minimum_size.x = 170.0
	# The free daily wheel: a quiet line, or a button while a spin waits.
	var wv := VBoxContainer.new()
	wv.alignment = BoxContainer.ALIGNMENT_CENTER
	wv.add_theme_constant_override("separation", 4)
	wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wv.custom_minimum_size.x = 140.0
	figs.add_child(wv)
	var wh := HBoxContainer.new()
	wh.add_theme_constant_override("separation", 8)
	wv.add_child(wh)
	var wa := CasinoPage.CasinoArt.new("wheel", 24.0)
	wa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wh.add_child(wa)
	wh.add_child(DeskUI.caption("Daily wheel"))
	_wheel_l = DeskUI.value("")
	wv.add_child(_wheel_l)
	_wheel_b = DeskUI.button("Spin the wheel", "secondary", "One free spin a day: each slice pays your income for that time")
	_wheel_b.pressed.connect(func():
		Kit.tick()
		WheelSheet.open())
	wv.add_child(_wheel_b)


# ---- middle: featured games and Continue ----------------------------------------

func _middle_row() -> void:
	var row := BoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	_mid = row
	var fp := DeskPanel.new("Featured")
	fp.size_flags_stretch_ratio = 2.0
	row.add_child(fp)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 12)
	fp.body.add_child(tiles)
	for gid in CasinoPage.FEATURED:
		tiles.add_child(_feature_tile(CasinoPage._game(String(gid))))
	_recent_panel = DeskPanel.new("Continue", true)
	_recent_panel.size_flags_stretch_ratio = 1.0
	row.add_child(_recent_panel)
	_recent = DeskTable.new([
		{"key": "name", "title": "Game", "sortable": false},
		{"key": "when", "title": "Last played", "width": 110, "align": "right", "sortable": false},
	])
	_recent.selectable = false
	_recent.set_empty_text("The games you play show here.")
	_recent.row_clicked.connect(func(id): page._on_game(String(id)))
	_recent_panel.body.add_child(_recent)


func _feature_tile(gm: Array) -> Button:
	## A big picture tile: the game's own scene, its name, how it plays and
	## what it pays back. Lifts a shade under the mouse.
	var gid := String(gm[0])
	var t := Button.new()
	t.focus_mode = Control.FOCUS_NONE
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.custom_minimum_size = Vector2(0, FEATURE_H + 52.0)
	t.tooltip_text = "Play %s · pays back %s on average" % [String(gm[1]), CasinoPage.return_text(gid)]
	var r := Kit.radius()
	var base := UI.box(UI.RAISED.lerp(UI.PANEL, 0.6), r)
	var hov := UI.box(UI.RAISED.lerp(UI.PANEL, 0.3), r)
	hov.set_border_width_all(1)
	hov.border_color = UI.DIM
	t.add_theme_stylebox_override("normal", base)
	t.add_theme_stylebox_override("hover", hov)
	t.add_theme_stylebox_override("pressed", UI.box(UI.RAISED, r))
	t.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	t.set_meta("own_hover", true)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(v)
	var art := CasinoPage.CasinoArt.new(gid)
	art.feature = true
	art.bg = UI.PANEL
	art.corner = Kit.radius()
	art.clip_contents = true
	art.custom_minimum_size = Vector2(0, FEATURE_H)
	v.add_child(art)
	var m := MarginContainer.new()
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", -2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tv)
	var nm := UI.label(String(gm[1]), Kit.fs_body() + 1, UI.TEXT, true)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(nm)
	var sub := UI.label(String(gm[2]), Kit.fs_caption(), UI.SUB)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(sub)
	var rv := VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", -2)
	rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(rv)
	var val := UI.label(CasinoPage.return_text(gid), Kit.fs_body() + 1, UI.TEXT, true)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rv.add_child(val)
	var cap := UI.label("pays back", Kit.fs_caption(), UI.SUB)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rv.add_child(cap)
	t.pressed.connect(page._on_game.bind(gid))
	return t


# ---- bottom: every game ---------------------------------------------------------------

static func kind_of(gid: String) -> String:
	for grp in CasinoPage.GROUPS:
		if (grp[1] as Array).has(gid):
			match String(grp[0]):
				"Slots":
					return "Slots"
				"Quick games":
					return "Quick game"
	return "High table"


func _games_table() -> void:
	_games_panel = DeskPanel.new("All games", true)
	add_child(_games_panel)
	_lock_l = DeskUI.caption("")
	_games_panel.header_right.add_child(_lock_l)
	_games = DeskTable.new([
		{"key": "name", "title": "Game", "min": 150, "semibold": true},
		{"key": "kind", "title": "Kind", "width": 88},
		{"key": "plays", "title": "How it plays", "min": 170, "ratio": 1.4},
		{"key": "ret", "title": "Pays back", "width": 80, "align": "right", "tip": "What you win back from every £100 bet, on average"},
		{"key": "jp", "title": "Jackpot", "width": 64, "align": "center", "tip": "Bets on these games can win the shared jackpot"},
		{"key": "rounds", "title": "Rounds", "width": 60, "align": "right"},
		{"key": "net", "title": "Result", "width": 80, "align": "right", "tip": "Won less bet, all time"},
		{"key": "last", "title": "Last played", "width": 92, "align": "right"},
	], "", true)
	_games.selectable = false
	_games.row_clicked.connect(func(id): page._on_game(String(id)))
	_games_panel.body.add_child(_games)
	_games_short = DeskTable.new([
		{"key": "name", "title": "Game", "min": 140, "semibold": true},
		{"key": "ret", "title": "Pays back", "width": 80, "align": "right", "tip": "What you win back from every £100 bet, on average"},
		{"key": "rounds", "title": "Rounds", "width": 60, "align": "right"},
		{"key": "net", "title": "Result", "width": 80, "align": "right", "tip": "Won less bet, all time"},
		{"key": "last", "title": "Last played", "width": 92, "align": "right"},
	], "", true)
	_games_short.selectable = false
	_games_short.row_clicked.connect(func(id): page._on_game(String(id)))
	_games_short.visible = false
	_games_panel.body.add_child(_games_short)
	page.resized.connect(_fold)
	resized.connect(_fold)
	var fine := DeskUI.caption("Pays back: what you win back from every £100 bet, on average. Click a game to play.")
	var fm := MarginContainer.new()
	fm.add_theme_constant_override("margin_left", DeskPanel.PAD)
	fm.add_theme_constant_override("margin_top", 8)
	fm.add_child(fine)
	_games_panel.body.add_child(fm)


static func last_text(at: float) -> String:
	if at <= 0.0:
		return "-"
	var a := NewsPage.ago(at)
	return "Just now" if a == "now" else a + " ago"


func _art(store: Dictionary, gid: String) -> Control:
	## The game's name with its small picture before it, as one cell (so the
	## column header stays over the names).
	if not store.has(gid):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var a := CasinoPage.CasinoArt.new(gid, TABLE_ART)
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(a)
		var l := UI.label(String(CasinoPage._game(gid)[1]), Kit.fs_body(), UI.TEXT, true)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
		store[gid] = h
	var cell: Control = store[gid]
	return cell


func _dim_name(cell: Control, dim: bool) -> void:
	(cell.get_child(1) as Label).add_theme_color_override("font_color", UI.SUB if dim else UI.TEXT)


func refresh() -> void:
	if _games == null:
		return
	_jp.text = "Jackpot " + Game.money_short(Game.jackpot_pot())
	_chips.set_value(Game.money(Game.chips()))
	_chips.tooltip_text = "Chips to play with. Cash %s." % Game.money_short(Game.cash)
	_jackpot.set_value(Game.money_short(Game.jackpot_pot()), UI.GOLD)
	_limits.set_value("%s bet · %s win" % [Game.money_short(Game.casino_max_bet()), Game.money_short(Game.casino_max_win())])
	var bet := float(Game.counters.get("casino_bet", 0.0))
	var net := float(Game.counters.get("casino_won", 0.0)) - bet
	if bet > 0.0:
		_result.set_value(("+" if net >= 0.0 else "-") + Game.money_short(absf(net)), UI.UP if net >= 0.0 else UI.DOWN)
	else:
		_result.set_value("No bets yet", UI.SUB)
	var ready := Game.wheel_ready()
	_wheel_b.visible = ready
	_wheel_l.visible = not ready
	_wheel_l.text = "Next spin tomorrow"
	var tables := Game.tables_open()
	_lock_l.text = "" if tables else "High tables open in the Rebirth tree · %d RBP" % Game.path_cost("u_tables")
	var rows: Array = []
	for gm in CasinoPage.GAMES:
		var gid := String(gm[0])
		var st: Dictionary = Game.casino_game_stats(gid)
		var rounds := float(st.get("rounds", 0.0))
		var g_net := float(st.get("won", 0.0)) - float(st.get("bet", 0.0))
		var locked := String(gm[5]) == "tables" and not tables
		var jp := not CasinoPage.NO_JACKPOT.has(gid)
		var nm := _art(_arts, gid)
		_dim_name(nm, locked)
		rows.append({"id": gid, "dim": locked,
			"tip": ("Opens with High tables in the Rebirth tree" if locked else "Play %s" % String(gm[1])),
			"cells": {"name": nm, "kind": kind_of(gid), "plays": String(gm[2]), "ret": CasinoPage.return_text(gid),
				"jp": "Yes" if jp else "No", "rounds": Game.group(int(rounds)) if rounds > 0.0 else "-",
				"net": (("+" if g_net >= 0.0 else "-") + Game.money_short(absf(g_net))) if rounds > 0.0 else "-",
				"last": last_text(float(st.get("last", 0.0)))},
			"colors": {"net": (UI.UP if g_net >= 0.0 else UI.DOWN) if rounds > 0.0 else UI.SUB, "jp": UI.TEXT if jp else UI.SUB,
				"last": UI.SUB, "kind": UI.SUB, "plays": UI.SUB},
			"sort": {"name": String(gm[1]), "ret": float(Data.CASINO_RETURN.get(gid, 0.0)), "rounds": rounds, "net": g_net if rounds > 0.0 else -INF,
				"last": float(st.get("last", 0.0))}})
	_games.set_rows(rows)
	if _games_short.visible:
		var short: Array = []
		for r in rows:
			var c: Dictionary = (r as Dictionary).duplicate()
			var cells: Dictionary = (c["cells"] as Dictionary).duplicate()
			cells["name"] = _art(_arts_short, String(c["id"]))
			_dim_name(cells["name"], bool(c["dim"]))
			c["cells"] = cells
			short.append(c)
		_games_short.set_rows(short)
	# Continue: the last games you opened, with what is waiting in them.
	var rec: Array = Game.ui.get("casino_recent", []) if typeof(Game.ui.get("casino_recent")) == TYPE_ARRAY else []
	var rr: Array = []
	for r in rec:
		var gm := CasinoPage._game(String(r))
		if gm.is_empty():
			continue
		var gid := String(gm[0])
		var wait := page._waiting(gid)
		var st: Dictionary = Game.casino_game_stats(gid)
		rr.append({"id": gid, "tip": "Back to %s" % String(gm[1]),
			"cells": {"name": _art(_recent_arts, gid), "when": wait if wait != "" else last_text(float(st.get("last", 0.0)))},
			"colors": {"when": UI.GOLD if wait != "" else UI.SUB}})
	_recent.set_rows(rr)
