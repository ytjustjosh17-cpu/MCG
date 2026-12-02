class_name DeskCasino
extends VBoxContainer
## The casino lobby on a computer (Kit.desktop, casino open): a casino floor,
## not a list. CasinoPage builds it into its body and hands it refresh().
##   room     carpet, a dark far wall with warm glows, a vignette: a layer
##            behind the page's scroll (Room), so the floor runs edge to edge
##   top      the chips plaque | the lit sign (neon name, chase bulbs, the
##            jackpot as a big number) | result, daily wheel and Continue
##   floor    every game as a lit piece of the room, grouped as on phones:
##            slot cabinets (neon topper, chase bulbs, reels under glass),
##            quick-game kiosks and felt tables under a downlight. One name
##            and the return on each. Sized from the window, so all twelve
##            are in view from a 1366 x 768 laptop up, with no empty bands.
## Buy chips, Cash out, Stats and Rules are the page's header actions, the
## casino's speaker beside Rules. The wordy parts (what "pays back" means,
## the jackpot's rules) are behind Rules.
## A narrow page (the inspector open beside it, a small window) folds: no
## sign (the jackpot moves to the chips plaque), the groups stack and wrap.

const RATE_TEXT := "Chips 1 to 1, no fee"   # as Game.buy_chips() and Game.cash_out() do (casino_desk_test checks)
const WIDE_AT := 900.0       # under this the lobby folds (see _fit)
const GAP := 14.0
const HEAD_H := 22.0         # a group's floor label
const PLAQUE_W := 280.0
const CARD_MIN := 168.0      # a folded floor wraps cards at this width
const TOP_NAMES := {"forge": "SUN FORGE", "classic": "RED SUN", "neon": "NEON REEF", "vault": "IRON VAULT"}

var page: CasinoPage
var _room: Room
var _top: HBoxContainer
var _sign: Sign
var _wallet: Plaque
var _side: Plaque
var _chips_l: Label
var _bet_l: Label
var _win_l: Label
var _jp_l: Label             # the jackpot in the chips plaque when the sign is folded away
var _result_l: Label
var _wheel_b: Button
var _wheel_l: Label
var _recent_wrap: VBoxContainer
var _recent_box: HBoxContainer
var _recent_sig := "-"
var _rate_l: Label
var _row_a: BoxContainer     # slots | quick games (stacked when folded)
var _groups := {}            # group name -> {"grid": GridContainer, "head": FloorLabel, "n": int}
var _cards := {}             # game id -> Card
var _narrow := -1


func _init(p: CasinoPage) -> void:
	page = p
	add_theme_constant_override("separation", int(GAP))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_header_actions()
	_room = Room.new()
	page.add_child(_room)
	page.move_child(_room, 0)   # behind the header and the scroll
	page.scroll.visibility_changed.connect(func(): _room.visible = page.scroll.visible)   # a game hosted over the lobby draws its own room
	_top_row()
	_floor()
	page.resized.connect(_fit, CONNECT_DEFERRED)
	page.scroll.resized.connect(_fit, CONNECT_DEFERRED)
	resized.connect(_fit, CONNECT_DEFERRED)
	_fit.call_deferred()


func _room_w() -> float:
	## The width the page gives its content: its size less the margins the
	## shell set, so the floor never runs past its right margin.
	var m := page.get("_margin") as MarginContainer
	if m != null:
		return page.size.x - float(m.get_theme_constant("margin_left")) - float(m.get_theme_constant("margin_right"))
	return page.size.x - 2.0 * Kit.margin()


func _fit() -> void:
	## Wide: sign between the plaques, slots and quick games on one row,
	## tables on the next, every card sized from the window's height so the
	## floor fills it. Narrow: no sign, groups stacked, cards wrapping.
	var room := _room_w()
	if room < 1.0 or _top == null:
		return
	var n := 1 if room < WIDE_AT else 0
	if n != _narrow:
		_narrow = n
		_sign.visible = n == 0
		_jp_l.visible = n == 1
		_row_a.vertical = n == 1
		for p in [_wallet, _side]:
			(p as Control).custom_minimum_size.x = 0.0 if n == 1 else PLAQUE_W
			(p as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL if n == 1 else Control.SIZE_FILL
		if _rate_l != null:
			_rate_l.visible = n == 0   # (the Buy chips tooltip and Rules still say it)
	var avail := page.scroll.size.y - 40.0   # the scroll less the margins above and below the body
	var card_h := 190.0
	if n == 0:
		var top_h := clampf(avail * 0.22, 128.0, 212.0)
		_sign.custom_minimum_size.y = top_h
		var pw := clampf(room * 0.2, 236.0, 330.0)
		_wallet.custom_minimum_size.x = pw
		_side.custom_minimum_size.x = pw
		_chips_l.add_theme_font_size_override("font_size", int(clampf(top_h * 0.21, 26.0, 44.0)))
		_result_l.add_theme_font_size_override("font_size", int(clampf(top_h * 0.13, 20.0, 28.0)))
		card_h = clampf((avail - top_h - 2.0 * HEAD_H - 4.0 * GAP - 6.0) * 0.5, 176.0, 420.0)
		for k in _groups.keys():
			var gd: Dictionary = _groups[k]
			(gd["grid"] as GridContainer).columns = int(gd["n"])
	else:
		_sign.custom_minimum_size.y = 0.0
		var cols := clampi(int((room + GAP) / (CARD_MIN + GAP)), 2, 6)
		for k in _groups.keys():
			var gd: Dictionary = _groups[k]
			(gd["grid"] as GridContainer).columns = mini(cols, int(gd["n"]))
	for c in _cards.values():
		if absf((c as Control).custom_minimum_size.y - card_h) > 0.5:
			(c as Control).custom_minimum_size.y = card_h


# ---- the page header: chips, stats, rules, sound ---------------------------------

func _header_actions() -> void:
	if page.header_right == null:
		return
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
	var buy := DeskUI.button("Buy chips", "primary", "Chips play every game. " + RATE_TEXT + ".")
	buy.pressed.connect(func():
		Kit.tick()
		if Game.cash < 0.01:
			Kit.toast("No cash to spend")
			return
		TradeSheet.open("chips", "", "chips_in"))
	page.header_right.add_child(buy)
	var rules := DeskUI.button("Rules", "secondary", "Pays back, limits and the jackpot")
	rules.pressed.connect(func():
		Kit.tick()
		_rules())
	page.header_right.add_child(rules)
	var mute := CasinoDecor.mute_button()
	mute.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	page.header_right.add_child(mute)
	center_icon(mute)


static func center_icon(b: Control) -> void:
	## The speaker's icon in the middle of its button (MuteButton centres it
	## only on resized, which a fixed-size button never sends).
	var fit := func():
		for ch in b.get_children():
			if ch is Control:
				var c := ch as Control
				var cs := c.size if c.size.x > 0.5 else c.get_combined_minimum_size()
				c.position = ((b.size - cs) * 0.5).round()
	b.item_rect_changed.connect(fit)
	for ch in b.get_children():
		if ch is Control:
			(ch as Control).resized.connect(fit)
	b.ready.connect(fit.call_deferred)


func _rules() -> void:
	## The lobby's small print, short lines, figures from Data and Game.
	var outside: Array = CasinoPage.NO_JACKPOT.map(func(gid): return String(CasinoPage._game(String(gid))[1]))
	var lines: PackedStringArray = [
		"Pays back: what £100 of bets returns, on average.",
		"Chips: 1 to 1 with cash, no fee.",
		"Limits: %s bet, %s win a round. They grow with your income." % [Game.money_short(Game.casino_max_bet()), Game.money_short(Game.casino_max_win())],
		"Jackpot: %s. Bets of %s or more, 1 in %s wins it." % [Game.money_short(Game.jackpot_pot()), Game.money_short(Game.jackpot_min_bet()), Game.group(int(round(1.0 / Data.JP_CHANCE)))],
		"A max bet wins all of it, a smaller bet a share. A little of each win feeds it.",
		"No jackpot: " + " and ".join(PackedStringArray(outside)) + ".",
	]
	var n := int(Game.counters.get("jackpots", 0.0))
	if n > 0:
		lines.append("Jackpots won: %s. Biggest %s." % [Game.group(n), Game.money_short(float(Game.counters.get("best_jackpot", 0.0)))])
	Kit.sheet("Casino rules", "\n".join(lines), [{"text": "Close", "style": "plain"}])


# ---- top: chips | sign | result, wheel, Continue ---------------------------------

func _top_row() -> void:
	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation", int(GAP))
	add_child(_top)
	# Chips: the big number, the table limits under it.
	_wallet = Plaque.new()
	_top.add_child(_wallet)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 2)
	wv.alignment = BoxContainer.ALIGNMENT_CENTER
	_wallet.add_child(wv)
	wv.add_child(_cap("Chips"))
	_chips_l = UI.label("", 30, UI.TEXT)
	_chips_l.add_theme_font_override("font", UI.DISPLAY)
	_chips_l.clip_text = true
	_chips_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	wv.add_child(_chips_l)
	_jp_l = UI.label("", Kit.fs_body(), UI.BRASS_HI, true)
	_jp_l.visible = false
	wv.add_child(_jp_l)
	var lim := HBoxContainer.new()
	lim.add_theme_constant_override("separation", 18)
	wv.add_child(lim)
	_bet_l = _mini(lim, "Max bet", "The most one round can stake. Grows with your income.")
	_win_l = _mini(lim, "Max win", "The most one round can pay. Grows with your income.")
	# The sign: the casino's name in neon, the jackpot under it.
	_sign = Sign.new()
	_sign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top.add_child(_sign)
	# Result, the daily wheel, Continue.
	_side = Plaque.new()
	_top.add_child(_side)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	_side.add_child(sv)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 16)
	sv.add_child(sh)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 0)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(rv)
	rv.add_child(_cap("Result"))
	_result_l = UI.label("", 20, UI.TEXT)
	_result_l.add_theme_font_override("font", UI.DISPLAY)
	DeskUI.tip(_result_l, "Won less bet, every casino round. Stats has each game.")
	rv.add_child(_result_l)
	var wh := VBoxContainer.new()
	wh.add_theme_constant_override("separation", 2)
	wh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(wh)
	wh.add_child(_cap("Daily wheel"))
	_wheel_b = DeskUI.button("Spin", "secondary", "One free spin a day: each slice pays your income for that time")
	_wheel_b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_wheel_b.custom_minimum_size.x = 72.0
	_wheel_b.pressed.connect(func():
		Kit.tick()
		WheelSheet.open())
	wh.add_child(_wheel_b)
	_wheel_l = UI.label("Tomorrow", Kit.fs_body(), UI.sub(), true)
	wh.add_child(_wheel_l)
	_recent_wrap = VBoxContainer.new()
	_recent_wrap.add_theme_constant_override("separation", 4)
	_recent_wrap.visible = false
	sv.add_child(_recent_wrap)
	_recent_wrap.add_child(_cap("Continue"))
	_recent_box = HBoxContainer.new()
	_recent_box.add_theme_constant_override("separation", 6)
	_recent_wrap.add_child(_recent_box)


static func _cap(t: String) -> Label:
	## A plaque's quiet label: small brass capitals.
	var l := UI.label(t.to_upper(), Kit.fs_caption(), Color(UI.BRASS_HI, 0.75), true)
	return l


func _mini(parent: Control, cap: String, tip: String) -> Label:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	parent.add_child(v)
	var c := UI.label(cap, Kit.fs_caption(), UI.sub())
	v.add_child(c)
	var l := UI.label("", Kit.fs_body(), UI.TEXT, true)
	DeskUI.tip(v, tip)
	v.add_child(l)
	return l


# ---- the floor: every game, grouped ----------------------------------------------

func _floor() -> void:
	_row_a = BoxContainer.new()
	_row_a.add_theme_constant_override("separation", int(GAP) * 2)
	add_child(_row_a)
	for grp in CasinoPage.GROUPS:
		var gname := String(grp[0])
		var ids: Array = grp[1]
		var gv := VBoxContainer.new()
		gv.add_theme_constant_override("separation", 8)
		gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gv.size_flags_stretch_ratio = float(ids.size())
		if gname == "High tables":
			add_child(gv)
		else:
			_row_a.add_child(gv)
		var head := FloorLabel.new(gname)
		gv.add_child(head)
		var grid := GridContainer.new()
		grid.columns = ids.size()
		grid.add_theme_constant_override("h_separation", int(GAP))
		grid.add_theme_constant_override("v_separation", int(GAP))
		gv.add_child(grid)
		var kind := "table"
		match gname:
			"Slots":
				kind = "slot"
			"Quick games":
				kind = "quick"
		for gid in ids:
			var gm := CasinoPage._game(String(gid))
			if gm.is_empty():
				continue
			var c := Card.new(gm, kind)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			c.pressed.connect(page._on_game.bind(String(gid)))
			grid.add_child(c)
			_cards[String(gid)] = c
		_groups[gname] = {"grid": grid, "head": head, "n": ids.size()}


static func last_text(at: float) -> String:
	## "3 h ago" (Casino stats uses it too).
	if at <= 0.0:
		return "Not played"
	var s := Game.now() - at
	return "Just now" if s < 60.0 else UI.dur(s) + " ago"


func refresh() -> void:
	if _sign == null:
		return
	var jp := Game.money_short(Game.jackpot_pot())
	_sign.set_jackpot(jp)
	_jp_l.text = "Jackpot " + jp
	_chips_l.text = Game.money(Game.chips())
	_chips_l.tooltip_text = "Chips to play with. Cash %s." % Game.money_short(Game.cash)
	_bet_l.text = Game.money_short(Game.casino_max_bet())
	_win_l.text = Game.money_short(Game.casino_max_win())
	var bet := float(Game.counters.get("casino_bet", 0.0))
	var net := float(Game.counters.get("casino_won", 0.0)) - bet
	if bet > 0.0:
		_result_l.text = ("+" if net >= 0.0 else "-") + Game.money_short(absf(net))
		_result_l.add_theme_color_override("font_color", UI.UP if net >= 0.0 else UI.DOWN)
	else:
		_result_l.text = "None yet"
		_result_l.add_theme_color_override("font_color", UI.sub())
	var ready := Game.wheel_ready()
	_wheel_b.visible = ready
	_wheel_l.visible = not ready
	var tables := Game.tables_open()
	var head: FloorLabel = _groups["High tables"]["head"] if _groups.has("High tables") else null
	if head != null:
		head.set_note("" if tables else "%d RBP" % Game.path_cost("u_tables"), not tables)
	for gid in _cards.keys():
		var c: Card = _cards[gid]
		var gm := CasinoPage._game(String(gid))
		c.set_state(String(gm[5]) == "tables" and not tables, page._waiting(String(gid)))
	_refresh_recent()


func _refresh_recent() -> void:
	## Continue: the games opened last (newest first), as small pictures; on
	## a save from before that list, the games played last. None: hidden.
	var rec: Array = (Game.ui.get("casino_recent", []) as Array).duplicate() if typeof(Game.ui.get("casino_recent")) == TYPE_ARRAY else []
	if rec.is_empty():
		var by_last: Array = []
		for gm in CasinoPage.GAMES:
			var at := float(Game.casino_game_stats(String(gm[0])).get("last", 0.0))
			if at > 0.0:
				by_last.append([at, String(gm[0])])
		by_last.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
		for e in by_last.slice(0, 3):
			rec.append(e[1])
	var ids: Array = []
	for r in rec:
		if not CasinoPage._game(String(r)).is_empty():
			ids.append(String(r))
	var sig := ",".join(ids) + "|" + ",".join(ids.map(func(x): return page._waiting(x)))
	if sig == _recent_sig:
		return
	_recent_sig = sig
	for ch in _recent_box.get_children():
		ch.queue_free()
	_recent_wrap.visible = not ids.is_empty()
	for gid in ids:
		var gm := CasinoPage._game(gid)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(40, 40)
		var wait := page._waiting(gid)
		b.tooltip_text = "Back to %s%s" % [String(gm[1]), (" · " + wait) if wait != "" else ""]
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", UI.box(UI.HOVER, 8))
		b.add_theme_stylebox_override("pressed", UI.box(UI.SELECTED, 8))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.set_meta("own_hover", true)
		b.set_meta("id", gid)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var a := CasinoPage.CasinoArt.new(gid, 34.0)
		a.position = Vector2(3, 3)
		b.add_child(a)
		if wait != "":
			var dot := Dot.new()
			dot.position = Vector2(30, 2)
			b.add_child(dot)
		b.pressed.connect(page._on_game.bind(gid))
		_recent_box.add_child(b)


# ---- the parts -----------------------------------------------------------------------

class Room extends Control:
	## The casino floor behind the lobby: patterned carpet, a dark far wall
	## with three warm chandelier glows, and the room's vignette. Drawn once
	## per size (no animation).
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 2.0 or r.size.y < 2.0:
			return
		CasinoDecor.carpet(self, r)
		draw_rect(r, Color(UI.VIGNETTE, 0.45))   # the carpet stays underfoot, not in your face
		# The far wall: dark at the top, fading into the floor.
		var wall := Rect2(r.position, Vector2(r.size.x, r.size.y * 0.42))
		draw_polygon(UI.rect_poly(wall), PackedColorArray([Color(UI.VIGNETTE, 0.92), Color(UI.VIGNETTE, 0.92), Color(UI.VIGNETTE, 0.0), Color(UI.VIGNETTE, 0.0)]))
		for k in 3:
			var x := r.size.x * (0.2 + 0.3 * float(k))
			CasinoDecor.light_pool(self, Vector2(x, r.size.y * 0.02), r.size.x * 0.16, 0.07)
		CasinoDecor.vignette(self, r, 0.7)


class Plaque extends PanelContainer:
	## A small walnut board in a thin brass frame (chips, result, wheel).
	func _init() -> void:
		var sb := StyleBoxEmpty.new()
		for sd in [SIDE_LEFT, SIDE_RIGHT]:
			sb.set_content_margin(sd, 18.0)
		for sd in [SIDE_TOP, SIDE_BOTTOM]:
			sb.set_content_margin(sd, 14.0)
		add_theme_stylebox_override("panel", sb)
		custom_minimum_size.x = PLAQUE_W
		resized.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 24.0 or r.size.y < 24.0:
			return
		draw_colored_polygon(UI.rounded_rect_poly(Rect2(r.position + Vector2(0, 3), r.size), 12.0), Color(UI.INK, 0.5))
		draw_colored_polygon(UI.rounded_rect_poly(r, 12.0), UI.WALNUT_DARK.darkened(0.45))
		draw_colored_polygon(UI.rounded_rect_poly(r.grow(-2.0), 10.0), Color(UI.WALNUT_DARK, 0.6), CasinoDecor._uvs(UI.rounded_rect_poly(r.grow(-2.0), 10.0), r.position, r.size), CasinoDecor.radial_texture(0.8))
		CasinoDecor.brass_rect(self, r, 12.0, 2.0)


class Dot extends Control:
	## A small gold dot: something waits in this game (free spins, a climb).
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(8, 8)
		size = custom_minimum_size

	func _draw() -> void:
		draw_circle(Vector2(4, 4), 4.0, UI.INK)
		draw_circle(Vector2(4, 4), 3.0, UI.GOLD)


class FloorLabel extends Control:
	## A group's name on the floor: brass capitals, a fine brass line to the
	## right, and a note at its end (a locked group's price, with a padlock).
	var text := ""
	var note := ""
	var locked := false

	func _init(t: String) -> void:
		text = t.to_upper()
		custom_minimum_size = Vector2(0, HEAD_H)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_note(n: String, lock: bool) -> void:
		if n == note and lock == locked:
			return
		note = n
		locked = lock
		tooltip_text = "Opens with High tables in the Rebirth tree" if lock else ""
		mouse_filter = Control.MOUSE_FILTER_PASS if lock else Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var f: Font = UI.DISPLAY
		var fs := 17
		var base := size.y * 0.5 + float(fs) * 0.36
		draw_string(f, Vector2(0, base + 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UI.INK, 0.6))
		draw_string(f, Vector2(0, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.BRASS_HI)
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var end := size.x
		if note != "":
			var nf: Font = UI.SEMI
			var nfs := Kit.fs_caption() + 1
			var nw := nf.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
			draw_string(nf, Vector2(size.x - nw, size.y * 0.5 + float(nfs) * 0.36), note, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, UI.BRASS_HI)
			end = size.x - nw - 8.0
			if locked:
				DeskCasino.padlock(self, Vector2(end - 6.0, size.y * 0.5), 6.0, UI.BRASS_HI)
				end -= 18.0
		var y := size.y * 0.5
		if end - tw - 24.0 > 8.0:
			draw_line(Vector2(tw + 12.0, y), Vector2(end - 8.0, y), Color(UI.BRASS, 0.35), 1.0, true)


static func padlock(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	## A small padlock centred on c, s about half its height.
	ci.draw_arc(c + Vector2(0, -s * 0.25), s * 0.55, PI, TAU, 12, col, maxf(1.5, s * 0.25), true)
	ci.draw_colored_polygon(UI.rounded_rect_poly(Rect2(c + Vector2(-s * 0.85, -s * 0.2), Vector2(s * 1.7, s * 1.25)), maxf(1.0, s * 0.2)), col)
	ci.draw_circle(c + Vector2(0, s * 0.35), maxf(1.0, s * 0.18), UI.INK)


class Sign extends Control:
	## The casino's sign: a dark board in a brass frame, chase bulbs round it
	## (CasinoDecor.Lights, the only part that moves), the red sun and SOL
	## CASINO in neon, and the jackpot as a big gold number on a recessed board.
	var jackpot := ""
	var _lights: CasinoDecor.Lights

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = "The shared jackpot: any game but Blackjack and Video poker can win it. Rules has the odds."
		resized.connect(_layout)

	func _ready() -> void:
		_lights = CasinoDecor.Lights.new(18.0, 0.0)
		add_child(_lights)
		_layout()

	func set_jackpot(t: String) -> void:
		if t != jackpot:
			jackpot = t
			queue_redraw()

	func _layout() -> void:
		if _lights != null:
			_lights.position = Vector2(9, 9)
			_lights.size = size - Vector2(18, 18)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 60.0 or r.size.y < 60.0:
			return
		draw_colored_polygon(UI.rounded_rect_poly(Rect2(r.position + Vector2(0, 4), r.size), 14.0), Color(UI.INK, 0.55))
		draw_colored_polygon(UI.rounded_rect_poly(r, 14.0), UI.WALNUT_DARK.darkened(0.55))
		CasinoDecor.brass_rect(self, r, 14.0, 3.0)
		var inner := r.grow(-22.0)
		var h := inner.size.y
		# The title: the red sun, then SOL CASINO in red neon.
		var f: Font = UI.DISPLAY
		var fs := int(clampf(h * 0.3, 22.0, 64.0))
		var title := "SOL CASINO"
		var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var sun_r := float(fs) * 0.36
		var total := sun_r * 2.0 + float(fs) * 0.35 + tw
		if total > inner.size.x:
			fs = int(float(fs) * inner.size.x / total)
			tw = f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			sun_r = float(fs) * 0.36
			total = sun_r * 2.0 + float(fs) * 0.35 + tw
		var x0 := inner.get_center().x - total * 0.5
		var base := inner.position.y + h * 0.36
		var sc := Vector2(x0 + sun_r, base - float(fs) * 0.36)
		draw_texture_rect(CasinoDecor.radial_texture(1.5), Rect2(sc - Vector2(sun_r, sun_r) * 2.6, Vector2(sun_r, sun_r) * 5.2), false, Color(UI.RED, 0.35))
		draw_circle(sc, sun_r, UI.RED)
		CasinoDecor.neon_text(self, f, Vector2(x0 + sun_r * 2.0 + float(fs) * 0.35, base), title, fs, UI.NEON)
		# The jackpot board: a recessed strip, JACKPOT small, the pot big.
		var board := Rect2(Vector2(inner.position.x + inner.size.x * 0.08, inner.position.y + h * 0.5), Vector2(inner.size.x * 0.84, h * 0.5))
		draw_colored_polygon(UI.rounded_rect_poly(board, 8.0), Color(UI.INK, 0.85))
		draw_polyline(CasinoGame._top_edge(board.grow(-1.0), 7.0), Color(UI.INK, 0.9), 2.0, true)
		draw_line(Vector2(board.position.x + 8.0, board.end.y - 0.5), Vector2(board.end.x - 8.0, board.end.y - 0.5), Color(UI.BRASS_HI, 0.25), 1.0, true)
		var jf := int(clampf(board.size.y * 0.62, 18.0, 64.0))
		var cap := "JACKPOT"
		var cf := maxi(10, int(float(jf) * 0.34))
		var cw := f.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, cf).x
		var jw := f.get_string_size(jackpot, HORIZONTAL_ALIGNMENT_LEFT, -1, jf).x
		var gap := float(jf) * 0.4
		var row_w := cw + gap + jw
		if row_w > board.size.x - 24.0:
			jf = int(float(jf) * (board.size.x - 24.0 - cw - gap) / maxf(1.0, jw))
			jw = f.get_string_size(jackpot, HORIZONTAL_ALIGNMENT_LEFT, -1, jf).x
			row_w = cw + gap + jw
		var bx := board.get_center().x - row_w * 0.5
		var by := board.get_center().y + float(jf) * 0.36
		draw_string(f, Vector2(bx, by), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, cf, Color(UI.BRASS_HI, 0.8))
		# The pot in Tanker, gold with a soft glow.
		var jx := bx + cw + gap
		for g in [[12, 0.08], [5, 0.2]]:
			draw_string_outline(f, Vector2(jx, by), jackpot, HORIZONTAL_ALIGNMENT_LEFT, -1, jf, int(g[0]), Color(UI.GOLD, float(g[1])))
		draw_string(f, Vector2(jx, by), jackpot, HORIZONTAL_ALIGNMENT_LEFT, -1, jf, UI.BRASS_HI)


class Card extends Button:
	## One game on the floor, drawn as the thing itself: a slot cabinet
	## (neon topper with chase bulbs, reels under glass), a quick-game kiosk
	## (a screen on a stand) or a felt table under its downlight. Its name
	## and return on a strip at the foot. Under the mouse it lifts a few
	## pixels and its light warms (hover, 0 to 1).
	const LIFT := 5.0
	var gid := ""
	var kind := "table"
	var title_t := ""
	var ret_t := ""
	var locked := false
	var waiting := ""
	var hover := 0.0   # (desktop_test reads it)
	var _art: CasinoPage.CasinoArt
	var _lights: CasinoDecor.Lights
	var _a := Rect2()      # the art's area (above the name strip)
	var _top := Rect2()    # a cabinet's topper (bulbs)
	var _scr := Rect2()    # a cabinet's or kiosk's screen; a table's felt

	func _init(gm: Array, k: String) -> void:
		gid = String(gm[0])
		kind = k
		title_t = String(gm[1])
		ret_t = CasinoPage.return_text(gid)
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		set_meta("own_hover", true)
		set_meta("id", gid)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = _tip()
		custom_minimum_size = Vector2(120, 176)
		mouse_entered.connect(_hover_to.bind(1.0))
		mouse_exited.connect(_hover_to.bind(0.0))
		resized.connect(_layout)

	func _ready() -> void:
		if kind == "slot":
			_lights = CasinoDecor.Lights.new(13.0, 0.0, UI.BULB_ON)
			add_child(_lights)
		else:
			_art = CasinoPage.CasinoArt.new(gid)
			_art.bare = true
			add_child(_art)
		_layout()

	func _tip() -> String:
		var t := "%s · pays back %s on average" % [title_t, ret_t]
		if CasinoPage.NO_JACKPOT.has(gid):
			t += " · no jackpot"
		if locked:
			t = "%s · opens with High tables in the Rebirth tree" % title_t
		elif waiting != "":
			t += " · " + waiting
		return t

	func set_state(lock: bool, wait: String) -> void:
		if lock == locked and wait == waiting:
			return
		locked = lock
		waiting = wait
		tooltip_text = _tip()
		if _art != null:
			_art.modulate = Color(1, 1, 1, 0.45) if locked else Color.WHITE
		queue_redraw()

	func _hover_to(v: float) -> void:
		if Motion.reduced():
			_set_hover(v)
			return   # reduced-checked
		var t := Motion.tween(self, "hover")
		t.tween_method(_set_hover, hover, v, Motion.d(0.18)).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)

	func _set_hover(v: float) -> void:
		hover = v
		_layout()

	func _strip_h() -> float:
		return clampf(size.y * 0.17, 36.0, 52.0)

	func _layout() -> void:
		## Where each part sits for this size (and the lift under the mouse).
		var s := size
		if s.x < 20.0 or s.y < 20.0:
			return
		var lift := -LIFT * hover
		_a = Rect2(Vector2(0, lift), Vector2(s.x, s.y - _strip_h() - 4.0))
		match kind:
			"slot":
				var cw := minf(s.x * 0.84, _a.size.y * 0.7)
				var cab := Rect2(Vector2((s.x - cw) * 0.5, _a.position.y + 6.0), Vector2(cw, _a.size.y - 8.0))
				_top = Rect2(cab.position + Vector2(cw * 0.07, cab.size.y * 0.035), Vector2(cw * 0.86, cab.size.y * 0.2))
				_scr = Rect2(Vector2(cab.position.x + cw * 0.1, cab.position.y + cab.size.y * 0.29), Vector2(cw * 0.8, cab.size.y * 0.33))
				if _lights != null:
					_lights.position = _top.position
					_lights.size = _top.size
			"quick":
				var sw := minf(s.x * 0.86, _a.size.y * 1.25)
				var sh := minf(_a.size.y * 0.66, sw * 0.8)
				_scr = Rect2(Vector2((s.x - sw) * 0.5, _a.position.y + _a.size.y * 0.06), Vector2(sw, sh))
				if _art != null:
					var side := minf(_scr.size.x, _scr.size.y) - 16.0
					_art.position = _scr.get_center() - Vector2(side, side) * 0.5
					_art.size = Vector2(side, side)
			_:
				var tw := minf(s.x * 0.94, _a.size.y * 1.6)
				var th := minf(_a.size.y * 0.9, tw * 0.95)
				var tr := Rect2(Vector2((s.x - tw) * 0.5, _a.position.y + (_a.size.y - th) * 0.5), Vector2(tw, th))
				_scr = tr
				if _art != null:
					var rail := clampf(th * 0.07, 6.0, 14.0)
					var felt := tr.grow(-rail)
					var side := minf(felt.size.y, felt.size.x) * 0.84
					_art.position = felt.get_center() - Vector2(side, side) * 0.5
					_art.size = Vector2(side, side)
		queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x < 40.0 or s.y < 60.0 or _a.size.y < 20.0:
			return
		match kind:
			"slot":
				_draw_cabinet()
			"quick":
				_draw_kiosk()
			_:
				_draw_table()
		if locked:
			var c := _a.get_center()
			draw_circle(c, 18.0, Color(UI.INK, 0.75))
			DeskCasino.padlock(self, c, 8.0, UI.BRASS_HI)
		if waiting != "":
			_tag(waiting)
		_strip()

	func _pool(c: Vector2, r: float) -> void:
		CasinoDecor.light_pool(self, c, r, (0.07 if locked else 0.11) + 0.08 * hover)

	func _floor_shadow(c: Vector2, w: float) -> void:
		var rr := Rect2(c - Vector2(w * 0.5, w * 0.07), Vector2(w, w * 0.14))
		draw_texture_rect(CasinoDecor.radial_texture(0.8), rr, false, Color(UI.INK, 0.7))

	func _strip() -> void:
		## The name and the return on a dark strip at the foot.
		var sh := _strip_h()
		var r := Rect2(Vector2(0, size.y - sh), Vector2(size.x, sh))
		draw_colored_polygon(UI.rounded_rect_poly(r, 8.0), Color(UI.INK, 0.62 + 0.1 * hover))
		draw_line(Vector2(r.position.x + 8.0, r.position.y + 0.5), Vector2(r.end.x - 8.0, r.position.y + 0.5), Color(UI.BRASS_HI, 0.2 + 0.35 * hover), 1.0, true)
		var fs := int(clampf(size.x * 0.075, 13.0, 17.0))
		var rf: Font = UI.SEMI
		var rw := rf.get_string_size(ret_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var room := maxf(10.0, r.size.x - 24.0 - rw - 10.0)
		var name := title_t
		var nfs := fs
		while nfs > 12 and UI.SEMI.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room:
			nfs -= 1
		if UI.SEMI.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room:
			name = String(CasinoPage.SHORT_NAMES.get(gid, name))
		var base := r.get_center().y + float(fs) * 0.36
		var nc: Color = UI.sub() if locked else UI.TEXT.lerp(UI.BRASS_GLINT, 0.4 * hover)
		draw_string(UI.SEMI, Vector2(r.position.x + 12.0, base), name, HORIZONTAL_ALIGNMENT_LEFT, room, nfs, nc)
		draw_string(rf, Vector2(r.end.x - 12.0 - rw, base), ret_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UI.BRASS_HI, 0.55) if locked else UI.BRASS_HI)

	func _tag(t: String) -> void:
		## A small gold tag top right: free spins or a climb waiting.
		var f: Font = UI.SEMI
		var fs := Kit.fs_caption()
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var h := float(fs) + 10.0
		var r := Rect2(Vector2(size.x - tw - 22.0, _a.end.y - h - 2.0), Vector2(tw + 16.0, h))
		draw_colored_polygon(UI.rounded_rect_poly(r, r.size.y * 0.5), UI.GOLD)
		draw_string(f, Vector2(r.position.x + 8.0, r.get_center().y + float(fs) * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.INK)

	# -- a slot cabinet --------------------------------------------------------------

	func _draw_cabinet() -> void:
		var a := _a
		var cw := minf(size.x * 0.84, a.size.y * 0.7)
		var cab := Rect2(Vector2((size.x - cw) * 0.5, a.position.y + 6.0), Vector2(cw, a.size.y - 8.0))
		var neon: Color = {"forge": UI.NEON, "classic": UI.NEON, "neon": UI.NEON_TEAL, "vault": UI.BRASS_HI}.get(gid, UI.NEON)
		_floor_shadow(Vector2(cab.get_center().x, cab.end.y), cw * 1.5)
		_pool(Vector2(cab.get_center().x, cab.position.y + cab.size.y * 0.45), cw * 1.0)
		# A neon wash on the floor in front, the cabinet's own glow.
		CasinoDecor.light_pool(self, Vector2(cab.get_center().x, cab.end.y - 4.0), cw * 0.7, (0.05 if locked else 0.09) + 0.05 * hover)
		# The body: dark lacquer, darker at the sides, a brass frame.
		draw_colored_polygon(UI.rounded_rect_poly(cab, 9.0), UI.WALNUT_DARK.darkened(0.5))
		var side_w := cw * 0.08
		draw_rect(Rect2(cab.position + Vector2(2, 9), Vector2(side_w, cab.size.y - 18.0)), Color(UI.INK, 0.35))
		draw_rect(Rect2(Vector2(cab.end.x - side_w - 2.0, cab.position.y + 9.0), Vector2(side_w, cab.size.y - 18.0)), Color(UI.INK, 0.35))
		CasinoDecor.brass_rect(self, cab, 9.0, 2.0)
		# The topper: a dark glass box, the machine's name in neon (bulbs: Lights).
		var top := _top
		draw_colored_polygon(UI.rounded_rect_poly(top, 6.0), UI.INK)
		var name := String(TOP_NAMES.get(gid, title_t.to_upper()))
		var tf := int(clampf(top.size.y * 0.42, 10.0, 30.0))
		var tws := UI.DISPLAY.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, tf).x
		if tws > top.size.x - 22.0:
			tf = maxi(9, int(float(tf) * (top.size.x - 22.0) / tws))
		CasinoDecor.neon_text(self, UI.DISPLAY, Vector2(top.position.x, top.get_center().y + float(tf) * 0.36), name, tf, neon, 0.45 if locked else 1.0, top.size.x)
		# The screen: a brass bezel, reels as lit drums, glass over them.
		var scr := _scr
		draw_colored_polygon(UI.rounded_rect_poly(scr.grow(4.0), 7.0), Color(UI.INK, 0.9))
		CasinoDecor.brass_rect(self, scr.grow(4.0), 7.0, 2.0)
		if gid == "forge":
			_forge_reels(scr)
		else:
			_reels(scr)
		# Glass: a soft diagonal sheen.
		var sp := PackedVector2Array([scr.position + Vector2(scr.size.x * 0.06, 0), scr.position + Vector2(scr.size.x * 0.34, 0),
			scr.position + Vector2(scr.size.x * 0.12, scr.size.y), scr.position + Vector2(-scr.size.x * 0.0, scr.size.y)])
		draw_colored_polygon(sp, Color(UI.TEXT, 0.06))
		# Payline lamps either side.
		for sx in [scr.position.x - 9.0, scr.end.x + 9.0]:
			draw_circle(Vector2(sx, scr.get_center().y), 3.6, Color(UI.BULB_ON, 0.25))
			draw_circle(Vector2(sx, scr.get_center().y), 2.2, UI.BULB_ON if not locked else UI.BULB_OFF)
		# The button deck: a walnut ledge with three lit buttons.
		var deck := Rect2(Vector2(cab.position.x + cw * 0.06, scr.end.y + cab.size.y * 0.06), Vector2(cw * 0.88, cab.size.y * 0.075))
		draw_colored_polygon(PackedVector2Array([deck.position + Vector2(cw * 0.04, 0), Vector2(deck.end.x - cw * 0.04, deck.position.y), deck.end, Vector2(deck.position.x, deck.end.y)]), UI.WALNUT)
		draw_line(deck.position + Vector2(cw * 0.04, 0.5), Vector2(deck.end.x - cw * 0.04, deck.position.y + 0.5), Color(UI.BRASS_GLINT, 0.35), 1.0, true)
		var br := clampf(deck.size.y * 0.24, 2.0, 5.0)
		for i in 3:
			var bc := Vector2(deck.position.x + deck.size.x * (0.25 + 0.25 * float(i)), deck.get_center().y + 1.0)
			var col: Color = UI.BULB_ON if i == 2 else UI.IVORY
			draw_circle(bc, br + 1.0, Color(UI.INK, 0.6))
			draw_circle(bc, br, col if not locked else col.darkened(0.5))
		# The belly: dark glass with the machine's neon tube as a sweep.
		var belly := Rect2(Vector2(cab.position.x + cw * 0.12, deck.end.y + cab.size.y * 0.05), Vector2(cw * 0.76, cab.end.y - deck.end.y - cab.size.y * 0.12))
		if belly.size.y > 12.0:
			draw_colored_polygon(UI.rounded_rect_poly(belly, 5.0), Color(UI.INK, 0.8))
			var y := belly.get_center().y
			var pts := PackedVector2Array()
			for i in 9:
				var u := float(i) / 8.0
				pts.append(Vector2(belly.position.x + belly.size.x * (0.12 + 0.76 * u), y + sin(u * TAU) * belly.size.y * 0.16))
			CasinoDecor.neon_line(self, pts, neon, 1.6, 0.35 if locked else 0.8)
		# The plinth.
		draw_rect(Rect2(Vector2(cab.position.x + 4.0, cab.end.y - 6.0), Vector2(cw - 8.0, 6.0)), Color(UI.INK, 0.7))

	func _reels(scr: Rect2) -> void:
		var syms: Array = {"classic": ["seven", "sun", "seven"], "neon": ["wild", "bell", "wild"], "vault": ["crown", "bar", "crown"]}.get(gid, ["seven", "seven", "seven"])
		var rw := scr.size.x / 3.0
		for i in 3:
			var col := Rect2(Vector2(scr.position.x + rw * float(i) + 1.5, scr.position.y), Vector2(rw - 3.0, scr.size.y))
			# The drum: ivory in the middle, falling into shadow top and bottom.
			draw_rect(col, UI.IVORY.darkened(0.06))
			var band := col.size.y * 0.28
			draw_polygon(UI.rect_poly(Rect2(col.position, Vector2(col.size.x, band))), PackedColorArray([Color(UI.INK, 0.85), Color(UI.INK, 0.85), Color(UI.INK, 0.0), Color(UI.INK, 0.0)]))
			draw_polygon(UI.rect_poly(Rect2(Vector2(col.position.x, col.end.y - band), Vector2(col.size.x, band))), PackedColorArray([Color(UI.INK, 0.0), Color(UI.INK, 0.0), Color(UI.INK, 0.85), Color(UI.INK, 0.85)]))
			var u := minf(col.size.x, col.size.y * 0.5) * 0.92
			SlotsPage.SlotMachine.draw_symbol(self, String(syms[i]), Rect2(col.get_center() - Vector2(u, u) * 0.5, Vector2(u, u)), 0.45 if locked else 1.0)
		# The payline across the middle.
		draw_line(Vector2(scr.position.x, scr.get_center().y), Vector2(scr.end.x, scr.get_center().y), Color(UI.NEON, 0.35), 1.0, true)

	func _forge_reels(scr: Rect2) -> void:
		## The forge: gems in a 4 x 3 grid over a low molten glow.
		draw_rect(scr, UI.INK)
		for k in 6:
			var bh := scr.size.y * 0.06 * float(k + 1)
			draw_rect(Rect2(Vector2(scr.position.x, scr.end.y - bh), Vector2(scr.size.x, bh)), Color(UI.RED, 0.03))
		var rows := 3
		var cols := 4
		var cell := minf(scr.size.x / float(cols), scr.size.y / float(rows))
		var x0 := scr.get_center().x - cell * float(cols) * 0.5
		var y0 := scr.get_center().y - cell * float(rows) * 0.5
		var seq := [6, 8, 0, 10, 3, 9, 1, 2, 4, 0, 3, 8]
		for r in rows:
			for c in cols:
				var gc := Vector2(x0 + cell * (float(c) + 0.5), y0 + cell * (float(r) + 0.5))
				ForgePage.ForgeGrid.draw_symbol(self, seq[(r * cols + c) % seq.size()], 5, gc, cell * 1.05, 0.45 if locked else 1.0, 1.0)

	# -- a quick-game kiosk -----------------------------------------------------------

	func _draw_kiosk() -> void:
		var scr := _scr
		var cx := scr.get_center().x
		var foot := _a.end.y - 2.0
		_floor_shadow(Vector2(cx, foot), scr.size.x * 0.9)
		_pool(Vector2(cx, scr.get_center().y), scr.size.x * 0.75)
		# The stand: a walnut column on a brass foot.
		var col_w := scr.size.x * 0.14
		draw_rect(Rect2(Vector2(cx - col_w * 0.5, scr.end.y), Vector2(col_w, foot - scr.end.y - 5.0)), UI.WALNUT_DARK.darkened(0.2))
		draw_rect(Rect2(Vector2(cx - col_w * 0.5, scr.end.y), Vector2(col_w * 0.3, foot - scr.end.y - 5.0)), Color(UI.WALNUT_GRAIN, 0.25))
		var base := Rect2(Vector2(cx - scr.size.x * 0.3, foot - 6.0), Vector2(scr.size.x * 0.6, 6.0))
		draw_colored_polygon(UI.rounded_rect_poly(base, 3.0), UI.BRASS_LO)
		draw_line(base.position + Vector2(3, 0.5), Vector2(base.end.x - 3.0, base.position.y + 0.5), Color(UI.BRASS_HI, 0.7), 1.0, true)
		# The screen: a lacquered bezel in brass, a dark glowing display.
		var bez := scr
		draw_colored_polygon(UI.rounded_rect_poly(Rect2(bez.position + Vector2(0, 3), bez.size), 10.0), Color(UI.INK, 0.55))
		draw_colored_polygon(UI.rounded_rect_poly(bez, 10.0), UI.WALNUT_DARK.darkened(0.5))
		CasinoDecor.brass_rect(self, bez, 10.0, 2.0)
		var disp := bez.grow(-8.0)
		draw_colored_polygon(UI.rounded_rect_poly(disp, 5.0), UI.INK)
		draw_colored_polygon(UI.rounded_rect_poly(disp, 5.0), Color(UI.FELT_LAMP, 0.35), CasinoDecor._uvs(UI.rounded_rect_poly(disp, 5.0), disp.position, disp.size), CasinoDecor.radial_texture(1.2))
		var sp := PackedVector2Array([disp.position + Vector2(disp.size.x * 0.55, 0), disp.position + Vector2(disp.size.x * 0.8, 0),
			disp.position + Vector2(disp.size.x * 0.5, disp.size.y), disp.position + Vector2(disp.size.x * 0.25, disp.size.y)])
		draw_colored_polygon(sp, Color(UI.TEXT, 0.035))

	# -- a felt table -------------------------------------------------------------------

	func _draw_table() -> void:
		var tr := _scr
		var cx := tr.get_center().x
		_floor_shadow(Vector2(cx, tr.end.y + 2.0), tr.size.x * 1.08)
		_pool(Vector2(cx, tr.get_center().y), tr.size.x * 0.62)
		var rad := minf(tr.size.y, tr.size.x) * 0.42
		var rail := clampf(tr.size.y * 0.07, 6.0, 14.0)
		var felt := CasinoGame.draw_table(self, tr, rad, rail)
		# A few chips resting on the felt, near the rail (where players sit).
		var cr := clampf(felt.size.y * 0.075, 5.0, 11.0)
		var spots := [Vector2(0.14, 0.72), Vector2(0.86, 0.7), Vector2(0.8, 0.28)]
		var tier := {"roulette": 1, "sicbo": 2, "blackjack": 3, "poker": 0, "races": 4, "tower": 2}.get(gid, 1) as int
		if felt.size.x > cr * 8.0:
			for i in 2:
				var p := felt.position + felt.size * (spots[(i + tier) % spots.size()] as Vector2)
				CasinoGame.draw_chip_stack(self, p, cr, (tier + i) % UI.CHIP_COL.size(), "", 2 + i)
