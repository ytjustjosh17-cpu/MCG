class_name CasinoStatsPage
extends Page
## Casino stats, pushed from the casino lobby: the all-time result in big
## type, the totals in two columns, then each game you've played with its
## rounds, how often it paid, its best win and its result.

const TOTALS := [
	["rounds", "Rounds played"],
	["return", "Paid back"],
	["bet", "Bet in total"],
	["won", "Won in total"],
	["best", "Biggest win"],
	["jackpots", "Jackpots"],
	["best_jp", "Best jackpot"],
	["wheel", "Wheel spins"],
	["chips_in", "Chips bought"],
	["chips_out", "Cashed out"],
]

var _net: Label
var _grid: GridContainer
var _net_sub: Label
var _cells := {}
var _games: VBoxContainer
var _sig := ""


func _init() -> void:
	super("Casino stats", true)


var _table: DeskTable   # a computer: every game in a sortable table
var _arts := {}


func build() -> void:
	if Kit.desktop:
		_build_desk()
		return
	var hc := card()
	var hp := padded(hc, 16, 14)
	hp.add_child(UI.label("All-time result", 13, UI.sub()))
	_net = UI.display("", 40, UI.TEXT)
	hp.add_child(_net)
	_net_sub = UI.label("", 13, UI.sub())
	_net_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hp.add_child(_net_sub)
	var tc := card()
	var tp := padded(tc, 16, 0)
	var grid := GridContainer.new()
	grid.columns = StatsPage.cells_across()   # wide: four across, so the totals fit one screen
	_grid = grid
	Kit.layout_changed.connect(func(_l: bool): _grid.columns = StatsPage.cells_across())
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	tp.add_child(grid)
	for s in TOTALS:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 0)
		cell.add_child(UI.label(String(s[1]), 13, UI.sub()))
		var v := UI.label("", 17, UI.TEXT, true)
		v.clip_text = true
		v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.add_child(v)
		grid.add_child(cell)
		_cells[s[0]] = v
	section("By game")
	_games = card()
	refresh()


func _build_desk() -> void:
	## A computer: the result and the totals in one panel (a grid of
	## figures), then every game played in a sortable table.
	var p := DeskPanel.new("All time")
	body.add_child(p)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	p.body.add_child(top)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	top.add_child(nv)
	nv.add_child(DeskUI.caption("Result"))
	_net = UI.display("", 32, UI.TEXT)
	nv.add_child(_net)
	_net_sub = UI.label("", Kit.fs_caption(), UI.sub())
	_net_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_net_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_net_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_net_sub)
	p.body.add_child(DeskUI.hairline())
	_grid = GridContainer.new()
	_grid.columns = 3 if Kit.inspector_width() >= 480.0 or not Kit.pane_open else 2
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 10)
	p.body.add_child(_grid)
	for st in TOTALS:
		var c := DeskPanel.Stat.new(String(st[1]))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(c)
		_cells[st[0]] = c.val
	var gp := DeskPanel.new("By game", true)
	body.add_child(gp)
	_table = DeskTable.new([
		{"key": "name", "title": "Game", "min": 96, "semibold": true},
		{"key": "rounds", "title": "Rounds", "width": 60, "align": "right"},
		{"key": "paid", "title": "Paid", "width": 48, "align": "right", "tip": "How often a round paid something back"},
		{"key": "best", "title": "Best", "width": 64, "align": "right", "tip": "Biggest win"},
		{"key": "net", "title": "Result", "width": 72, "align": "right", "tip": "Won less bet"},
	], "rounds", false)
	_table.selectable = false
	_table.set_empty_text("Play a game and its stats show here.")
	gp.body.add_child(_table)
	resized.connect(_fit_table, CONNECT_DEFERRED)
	Kit.layout_changed.connect(func(_l: bool): _fit_table.call_deferred())
	tree_entered.connect(_fit_table.call_deferred)
	refresh()


func _fit_table() -> void:
	## A narrow inspector: drop How often it paid, then Best, so the table
	## never runs past the pane's edge.
	## The room is the pane's, not the page's own size: a page laid out wider
	## once (all columns showing) can't shrink below its content, so reading
	## size.x kept the table running off the window (36b at 1366).
	if _table == null or not is_inside_tree():
		return
	var w := Kit.inspector_width() if in_inspector() else size.x
	if w < 1.0:
		return
	var sd: Vector2 = Kit.desk_sides(w, in_inspector())
	var side := sd.x + sd.y
	var room := w - side - 2.0 - 2.0 * float(_table.pad)
	var cols := 3 if room >= 360.0 else 2
	if _grid.columns != cols:
		_grid.columns = cols
	var need := 24.0 + 12.0 + 96.0 + 60.0 + 72.0 + 3.0 * 12.0   # picture, name, Rounds, Result
	_table.set_column_visible("best", room >= need + 64.0 + 12.0)
	_table.set_column_visible("paid", room >= need + 64.0 + 48.0 + 24.0)


func _desk_rows() -> void:
	var rows: Array = []
	for gm in CasinoPage.GAMES:
		var gid := String(gm[0])
		var st: Dictionary = Game.casino_game_stats(gid)
		var rounds := float(st.get("rounds", 0.0))
		if rounds <= 0.0:
			continue
		var g_net := float(st.get("won", 0.0)) - float(st.get("bet", 0.0))
		var paid := float(st.get("wins", 0.0)) / rounds
		var jps := int(st.get("jackpots", 0.0))
		if not _arts.has(gid):
			var a := CasinoPage.CasinoArt.new(gid, 24.0)
			a.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # square, not stretched to the row
			_arts[gid] = a
		rows.append({"id": gid, "lead": _arts[gid],
			"tip": "Bet %s, won %s%s.%s" % [Game.money_short(float(st.get("bet", 0.0))), Game.money_short(float(st.get("won", 0.0))),
				(", %d jackpot%s" % [jps, "" if jps == 1 else "s"]) if jps > 0 else "",
				(" Last played " + DeskCasino.last_text(float(st.get("last", 0.0))).to_lower() + ".") if float(st.get("last", 0.0)) > 0.0 else ""],
			"cells": {"name": String(gm[1]), "rounds": Game.group(int(rounds)), "paid": "%d%%" % int(round(paid * 100.0)),
				"best": Game.money_short(float(st.get("best", 0.0))) if float(st.get("best", 0.0)) > 0.0 else "None",
				"net": ("+" if g_net >= 0.0 else "-") + Game.money_short(absf(g_net))},
			"colors": {"net": UI.UP if g_net >= 0.0 else UI.DOWN},
			"sort": {"rounds": rounds, "paid": paid, "best": float(st.get("best", 0.0)), "net": g_net}})
	_table.set_rows(rows)


func refresh() -> void:
	if _net == null:
		return
	var c: Dictionary = Game.counters
	var bet := float(c.get("casino_bet", 0.0))
	var won := float(c.get("casino_won", 0.0))
	var net := won - bet
	# The same up/down marks and colours as shares and coins.
	_net.text = ("+" if net >= 0.0 else "-") + Game.money_short(absf(net))   # colour says up or down (the display font has no arrows)
	_net.add_theme_color_override("font_color", UI.UP if net >= 0.0 else UI.DOWN)
	_net_sub.text = "Won %s from %s bet. The house keeps a small edge, so over time you lose a little." % [Game.money_short(won), Game.money_short(bet)]
	var none := "None yet" if Kit.desktop else "-"   # a computer says it in words
	var best_at := float(c.get("casino_best_at", 0.0))
	var vals := {
		"rounds": Game.group(int(c.get("casino_rounds", 0))),
		"return": ("%.1f%%" % (won / bet * 100.0)) if bet > 0.0 else none,
		"bet": Game.money_short(bet),
		"won": Game.money_short(won),
		"best": (Game.money_short(float(c.get("casino_best", 0.0))) + (("  " + RecordsPage.when_text(best_at, "").trim_prefix("Set ")) if best_at > 0.0 else "")) if float(c.get("casino_best", 0.0)) > 0.0 else none,
		"jackpots": Game.group(int(c.get("jackpots", 0.0))),
		"best_jp": Game.money_short(float(c.get("best_jackpot", 0.0))) if float(c.get("best_jackpot", 0.0)) > 0.0 else none,
		"wheel": Game.group(int(c.get("wheel_spins", 0.0))),
		"chips_in": Game.money_short(float(c.get("chips_in", 0.0))),
		"chips_out": Game.money_short(float(c.get("chips_out", 0.0))) if float(c.get("chips_out", 0.0)) > 0.0 else none,
	}
	for k in vals.keys():
		(_cells[k] as Label).text = String(vals[k])
	if _table != null:
		_desk_rows()
		return
	_games_list()


func _games_list() -> void:
	## One row per game played, most played first. Rebuilt only when it changes.
	var played: Array = []
	for gm in CasinoPage.GAMES:
		var st: Dictionary = Game.casino_game_stats(String(gm[0]))
		if float(st.get("rounds", 0.0)) > 0.0:
			played.append([gm, st])
	played.sort_custom(func(a, b): return float(a[1]["rounds"]) > float(b[1]["rounds"]))
	var sig := JSON.stringify(played.map(func(p): return [p[0][0], p[1]]))
	if sig == _sig:
		return
	_sig = sig
	for ch in _games.get_children():
		ch.queue_free()
	if played.is_empty():
		var m := padded(_games, 16, 0)
		var l := UI.label("Play a game and its stats show here. Counting started in version 1.2.", 15, UI.sub())
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add_child(l)
		return
	for i in range(played.size()):
		var gm: Array = played[i][0]
		var st: Dictionary = played[i][1]
		if i > 0:
			separator(_games, 68)
		var rounds := float(st.get("rounds", 0.0))
		var g_bet := float(st.get("bet", 0.0))
		var g_won := float(st.get("won", 0.0))
		var g_net := g_won - g_bet
		var r := Row.new("", "", false)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_lead(CasinoPage.CasinoArt.new(String(gm[0]), 40.0))
		var sub := "%s rounds · %d%% paid" % [Game.group(int(rounds)), int(round(float(st.get("wins", 0.0)) / rounds * 100.0))]
		if float(st.get("jackpots", 0.0)) > 0.0:
			sub += " · %d jackpot%s" % [int(st["jackpots"]), "" if int(st["jackpots"]) == 1 else "s"]
		var best := ("Biggest win " + Game.money_short(float(st["best"]))) if float(st.get("best", 0.0)) > 0.0 else ""
		r.set_texts(String(gm[1]), sub, ("+" if g_net >= 0.0 else "-") + Game.money_short(absf(g_net)), best)
		_games.add_child(r)
