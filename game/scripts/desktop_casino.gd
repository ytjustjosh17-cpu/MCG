class_name DeskCasino
extends VBoxContainer
## The casino lobby on a computer (Kit.desktop, casino open): a games library,
## not a phone list. CasinoPage builds it into its body and hands it refresh().
##   top      the sign (jackpot on its board) beside a panel of figures:
##            chips, table limits, your result, the daily wheel
##   below    every game in one sortable table (kind, how it plays, pays
##            back, jackpot, and once you have played: rounds, result and
##            when), the jackpot's figures under it, and Continue and the
##            featured games in a column beside it, so the whole library is
##            in view on a 1366 x 768 laptop
## Buy chips, Cash out and Stats are the page's actions in its header, with
## what a chip is worth beside them.
## A narrow page (the inspector open beside it, a small window) folds: no
## sign, the column under the table, and the table drops its wordy columns.

const SIGN_W := 320.0
const FEATURE_H := 150.0
const TABLE_ART := 28.0
const SIDE_COL := 360.0      # Continue and Featured beside the table
const WIDE_AT := 900.0       # under this the lobby folds (see _fold)
const RATE_TEXT := "Chips swap 1 to 1 with cash, no fee"   # as Game.buy_chips() and Game.cash_out() do (casino_desk_test checks)

var page: CasinoPage
var _jp: Label
var _chips: DeskPanel.Stat
var _limits: DeskPanel.Stat
var _result: DeskPanel.Stat
var _wheel_l: Label
var _wheel_b: Button
var _games: DeskTable
var _recent: DeskTable
var _recent_panel: DeskPanel
var _feature_panel: DeskPanel
var _feature_tiles: BoxContainer
var _games_panel: DeskPanel
var _lock_l: Label
var _rate_l: Label
var _sign_panel: PanelContainer
var _main: BoxContainer      # [games table | side column], stacked when folded
var _side: VBoxContainer
var _narrow := -1
var _played := false         # any game has a round: the Rounds, Result and Last played columns show
var _arts := {}       # game id -> small picture for the table (made once)
var _recent_arts := {}
var _chevs := {}      # game id -> the row's chevron (a cell is a Control, one per row)
var _jp_figs := {}    # the Jackpot panel's figures


func _room() -> float:
	## The width the page gives its content: its size less the margins the
	## shell set (they may be wider than Kit.margin() to cap or place the
	## column), so the lobby never runs past its right margin.
	var m := page.get("_margin") as MarginContainer
	if m != null:
		return page.size.x - float(m.get_theme_constant("margin_left")) - float(m.get_theme_constant("margin_right"))
	return page.size.x - 2.0 * Kit.margin()


func _fold() -> void:
	## A narrow page: no sign, Continue and Featured under the table (their
	## tiles side by side), and the table's columns fitted to what's left.
	## Deferred, so the page has set its margins for this size first.
	var room := _room()
	if room < 1.0:
		return
	var n := 1 if room < WIDE_AT else 0
	if n != _narrow:
		_narrow = n
		_sign_panel.visible = n == 0
		_main.vertical = n == 1
		_side.custom_minimum_size.x = 0.0 if n == 1 else SIDE_COL
		_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL if n == 1 else Control.SIZE_FILL
		_feature_tiles.vertical = n == 0
		if _rate_l != null:
			_rate_l.visible = n == 0   # (the chips' tooltip still says it)
	_fit_columns()


const DROP := [["kind", 88.0], ["plays", 170.0], ["jp", 64.0], ["last", 92.0], ["rounds", 60.0]]   # the columns that go first when the table is tight


func _fit_columns() -> void:
	## Show the columns that say something, and only as many as fit: Kind
	## goes first, then How it plays, Jackpot, Last played and Rounds.
	if _games == null:
		return
	var want := {"kind": true, "plays": true, "jp": _jp_varies(), "rounds": _played, "net": _played, "last": _played}
	var w := _room() - (SIDE_COL + 16.0 if _narrow == 0 else 0.0) - 2.0   # the panel's edge
	var need := 2.0 * float(_games.pad) - 12.0
	for c in _games.columns:
		var key := String((c as Dictionary).get("key", ""))
		if want.get(key, true):
			need += 12.0 + float((c as Dictionary).get("width", (c as Dictionary).get("min", 80)))
	for d in DROP:
		if need <= w:
			break
		if want.get(d[0], false):
			want[d[0]] = false
			need -= 12.0 + float(d[1])
	for k in want.keys():
		_games.set_column_visible(String(k), bool(want[k]))


static func _jp_varies() -> bool:
	## The Jackpot column only when its answer differs between games.
	var yes := 0
	for gm in CasinoPage.GAMES:
		if not CasinoPage.NO_JACKPOT.has(String(gm[0])):
			yes += 1
	return yes > 0 and yes < CasinoPage.GAMES.size()


func _init(p: CasinoPage) -> void:
	page = p
	add_theme_constant_override("separation", 16)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_header_actions()
	_top_row()
	_main = BoxContainer.new()
	_main.add_theme_constant_override("separation", 16)
	add_child(_main)
	_games_table()
	_side_column()
	page.resized.connect(_fold, CONNECT_DEFERRED)
	resized.connect(_fold, CONNECT_DEFERRED)


# ---- the page header: what you do with chips -----------------------------------

func _header_actions() -> void:
	if page.header_right == null:
		return
	# What a chip is worth, beside the buttons that buy and sell them.
	_rate_l = DeskUI.caption(RATE_TEXT)
	_rate_l.tooltip_text = "Buy chips with cash and cash them out at the same rate, any time"
	_rate_l.mouse_filter = Control.MOUSE_FILTER_PASS
	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_right", 8)
	rm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rm.add_child(_rate_l)
	page.header_right.add_child(rm)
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
	_limits = DeskPanel.Stat.new("Table limits", "Max bet and max win a round. Both grow with your income.")
	_result = DeskPanel.Stat.new("All-time result", "What every casino round has won or lost, after the stakes. Open Stats for each game.")
	for st in [_chips, _limits, _result]:   # (the jackpot: on the sign, and its own panel)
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
	wa.mono = true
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


# ---- beside the table: Continue and the featured games ----------------------------

func _side_column() -> void:
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 16)
	_side.custom_minimum_size.x = SIDE_COL
	_main.add_child(_side)
	# Continue: the games you played last (hidden until there are any).
	_recent_panel = DeskPanel.new("Continue", true)
	_recent_panel.visible = false
	_side.add_child(_recent_panel)
	_recent = DeskTable.new([
		{"key": "name", "title": "Game", "sortable": false},
		{"key": "when", "title": "Last played", "width": 110, "align": "right", "sortable": false},
	])
	_recent.selectable = false
	_recent.row_clicked.connect(func(id): page._on_game(String(id)))
	_recent_panel.body.add_child(_recent)
	_feature_panel = DeskPanel.new("Featured")
	_side.add_child(_feature_panel)
	_feature_tiles = BoxContainer.new()
	_feature_tiles.vertical = true
	_feature_tiles.add_theme_constant_override("separation", 12)
	_feature_panel.body.add_child(_feature_tiles)
	for gid in CasinoPage.FEATURED:
		_feature_tiles.add_child(_feature_tile(CasinoPage._game(String(gid))))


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
	var sub := UI.label(String(gm[2]), Kit.fs_caption(), UI.sub())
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
	var cap := UI.label("pays back", Kit.fs_caption(), UI.sub())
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
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 16)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main.add_child(left)
	left.add_child(_games_panel)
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
		{"key": "go", "title": "", "width": 28, "align": "right", "sortable": false},
	], "", true)
	_games.selectable = false
	_games.row_clicked.connect(func(id): page._on_game(String(id)))
	_games_panel.body.add_child(_games)
	var fine := DeskUI.caption("Pays back: what you win back from every £100 bet, on average. Click a game to play.")
	fine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fm := MarginContainer.new()
	fm.add_theme_constant_override("margin_left", DeskPanel.PAD)
	fm.add_theme_constant_override("margin_right", DeskPanel.PAD)
	fm.add_theme_constant_override("margin_top", 8)
	fm.add_child(fine)
	_games_panel.body.add_child(fm)
	left.add_child(_jackpot_panel())


func _jackpot_panel() -> DeskPanel:
	## How the shared jackpot works, in figures (from Data and the game's own
	## rules), and what it has paid you: the room under the table says
	## something instead of nothing.
	var jp := DeskPanel.new("Jackpot")
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 24)
	row.add_theme_constant_override("v_separation", 12)
	jp.body.add_child(row)
	_jp_figs = {}
	var outside: Array = CasinoPage.NO_JACKPOT.map(func(gid): return String(CasinoPage._game(String(gid))[1]))
	for k in [["pot", "In the pot", "Shared by every game but " + " and ".join(PackedStringArray(outside))], ["odds", "Chance", "Each bet that qualifies has this chance to win it"],
			["min", "Bets that can win", "Smaller bets never win it (and don't count towards it)"], ["won", "Jackpots won", ""], ["best", "Biggest jackpot", ""]]:
		var st := DeskPanel.Stat.new(String(k[1]), String(k[2]))
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		st.custom_minimum_size.x = 110.0
		row.add_child(st)
		_jp_figs[k[0]] = st
	var note := DeskUI.caption("A max bet wins all of it, a smaller one a share. A small part of each win feeds it.")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	jp.body.add_child(note)
	return jp


func _paint_jackpot() -> void:
	if _jp_figs.is_empty():
		return
	(_jp_figs["pot"] as DeskPanel.Stat).set_value(Game.money_short(Game.jackpot_pot()))
	(_jp_figs["odds"] as DeskPanel.Stat).set_value("1 in %s bets" % Game.group(int(round(1.0 / Data.JP_CHANCE))))
	(_jp_figs["min"] as DeskPanel.Stat).set_value("%s or more" % Game.money_short(Game.jackpot_min_bet()))
	var n := int(Game.counters.get("jackpots", 0.0))
	(_jp_figs["won"] as DeskPanel.Stat).set_value(Game.group(n), UI.TEXT if n > 0 else UI.sub())
	var best := float(Game.counters.get("best_jackpot", 0.0))
	(_jp_figs["best"] as DeskPanel.Stat).set_value(Game.money_short(best) if best > 0.0 else "None yet", UI.TEXT if best > 0.0 else UI.sub())


func _chev(gid: String) -> Control:
	## The row's ">" at its right end: rows open their game.
	if not _chevs.has(gid):
		var ic := Icon.new("chevron", UI.sub(), 14.0)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_chevs[gid] = ic
	return _chevs[gid]


func _point_rows() -> void:
	## The hand cursor over every row that opens a game (rows are made as
	## they are first needed, so new ones get it as they come).
	for t in [_games, _recent]:
		for b in (t as DeskTable).find_children("*", "Button", true, false):
			var bb := b as Button
			if bb.has_meta("id") and bb.mouse_default_cursor_shape != Control.CURSOR_POINTING_HAND:
				bb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func last_text(at: float) -> String:
	if at <= 0.0:
		return "Not played"
	var s := Game.now() - at
	return "Just now" if s < 60.0 else UI.dur(s) + " ago"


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
	(cell.get_child(1) as Label).add_theme_color_override("font_color", UI.sub() if dim else UI.TEXT)


func refresh() -> void:
	if _games == null:
		return
	_jp.text = "Jackpot " + Game.money_short(Game.jackpot_pot())
	_chips.set_value(Game.money(Game.chips()))
	_chips.tooltip_text = "Chips to play with. Cash %s. %s." % [Game.money_short(Game.cash), RATE_TEXT]
	_limits.set_value("%s bet · %s win" % [Game.money_short(Game.casino_max_bet()), Game.money_short(Game.casino_max_win())])
	var bet := float(Game.counters.get("casino_bet", 0.0))
	var net := float(Game.counters.get("casino_won", 0.0)) - bet
	if bet > 0.0:
		_result.set_value(("+" if net >= 0.0 else "-") + Game.money_short(absf(net)), UI.UP if net >= 0.0 else UI.DOWN)
	else:
		_result.set_value("No bets yet", UI.sub())
	var ready := Game.wheel_ready()
	_wheel_b.visible = ready
	_wheel_l.visible = not ready
	_wheel_l.text = "Next spin tomorrow"
	var tables := Game.tables_open()
	_lock_l.text = "" if tables else "High tables open in the Rebirth tree · %d RBP" % Game.path_cost("u_tables")
	var rows: Array = []
	var played := false
	var by_last: Array = []   # [last played, id] of every game played
	for gm in CasinoPage.GAMES:
		var gid := String(gm[0])
		var st: Dictionary = Game.casino_game_stats(gid)
		var rounds := float(st.get("rounds", 0.0))
		var g_net := float(st.get("won", 0.0)) - float(st.get("bet", 0.0))
		var at := float(st.get("last", 0.0))
		if rounds > 0.0:
			played = true
		if at > 0.0:
			by_last.append([at, gid])
		var locked := String(gm[5]) == "tables" and not tables
		var jp := not CasinoPage.NO_JACKPOT.has(gid)
		var nm := _art(_arts, gid)
		_dim_name(nm, locked)
		rows.append({"id": gid, "dim": locked,
			"tip": ("Opens with High tables in the Rebirth tree" if locked else "Play %s" % String(gm[1])),
			"cells": {"name": nm, "kind": kind_of(gid), "plays": String(gm[2]), "ret": CasinoPage.return_text(gid),
				"jp": "Yes" if jp else "No", "rounds": Game.group(int(rounds)) if rounds > 0.0 else "",
				"net": (("+" if g_net >= 0.0 else "-") + Game.money_short(absf(g_net))) if rounds > 0.0 else "",
				"last": last_text(at), "go": _chev(gid)},
			# The odd ones out read brighter: "No" jackpot, a game you have played.
			"colors": {"net": (UI.UP if g_net >= 0.0 else UI.DOWN) if rounds > 0.0 else UI.sub(), "jp": UI.sub() if jp else UI.TEXT,
				"last": UI.sub(), "kind": UI.sub(), "plays": UI.sub()},
			"sort": {"name": String(gm[1]), "ret": float(Data.CASINO_RETURN.get(gid, 0.0)), "rounds": rounds, "net": g_net if rounds > 0.0 else -INF,
				"last": at, "jp": 1 if jp else 0}})
	_games.set_rows(rows)
	if played != _played:
		_played = played
		_fit_columns()
	# Continue: the games you opened last, with what is waiting in them; on
	# a save from before that list, the games played last. None: no panel.
	var rec: Array = (Game.ui.get("casino_recent", []) as Array).duplicate() if typeof(Game.ui.get("casino_recent")) == TYPE_ARRAY else []
	if rec.is_empty():
		by_last.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
		for e in by_last.slice(0, 3):
			rec.append(e[1])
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
			"colors": {"when": UI.TEXT if wait != "" else UI.sub()}})
	_recent.set_rows(rr)
	_recent_panel.visible = not rr.is_empty()
	_point_rows()
	_paint_jackpot()
