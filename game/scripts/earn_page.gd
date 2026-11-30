class_name EarnPage
extends Control
## Earn tab, tower first: cash, the big tower to tap, and an action strip
## under it (Level up, Boost, Auto). The tower card is pure art: only small
## chips sit on it, never buttons or captions.
## Wide screens (Kit.wide: phone sideways, tablets): side by side. Cash,
## level, the next step, the away card (when it fits) and the three actions
## (as a column of rows) on the left; the tower art on the right, never wider
## than Kit.art_max(), and the pair centred on very wide screens.
## The same nodes are moved, never rebuilt, so a combo survives a turn.

signal push_page(page: Control)
signal open_tab(i: int)   # the next step line can send you to a tab (main.gd)

const NAV_SPACE := 92.0     # room for the bottom tab bar (a rail needs none)
const STRIP_H := 72.0
const LAND_COL := 340.0     # wide: width of the cash and actions column...
const LAND_COL_MAX := 400.0 # ...growing a little on big screens
const LAND_ROW_H := 56.0    # wide: each action is one row of the strip
const CARD_MAX_TALL := 1.8  # the tower art is never wider than Kit.art_max() or taller than this times its width
const MIN_ROW := 48.0   # the sideways action rows never get shorter (tap targets)
const NEXT_H := 48.0        # the next step line: one quiet line, a 48 px tap area
const GAP_LONG_S := 4.0 * 3600.0   # visits usually this far apart: a "long gap" player

var _worth: CountLabel
var _worth_font: Font = UI.DISPLAY
var _rate: Label
var _level_pill: Label
var _lv_track: ColorRect
var _lv_fill: ColorRect
var _pill: Panel
var _tasks: HeadBtn
var _card: TowerCard
var _chips: VBoxContainer
var _per_tap: Label
var _energy: ColorRect      # tired taps: a thin bar in the /tap chip that refills as you rest
var _energy_fill: ColorRect
var _tired_peak := 0.0
const TIRED_FLOOR := 30.0   # seconds of rest: the bar never jumps from empty to full
var _buff_row: HBoxContainer
var _frenzy: Label
var _rush: Label
var _hint: Control
var _strip: Panel
var _service: Button
var _spend: HeadBtn
var _next: Button           # one quiet line under the cash: what to do next
var _next_l: Label
var _next_chev: Icon
var _next_target := ""
var _next_text := ""
var _away: PanelContainer
var _away_title: Label
var _away_body: Label
var _away_notes: Label
var _away_tip: Label
var _away_sep: ColorRect
var _away_wait: Label
var _away_wait_sub: Label
var _away_btn: Button
var _away_top: HBoxContainer
var _away_wrow: HBoxContainer
var _away_was := false
var _away_key := ""
var _dirty := false   # Game.changed fires ~10 times a second; redraw at 4 Hz
var _level_btn: IconButton
var _boost_btn: IconButton
var _auto_btn: IconButton
var _gaps_n := -1
var _gaps_long := false
var side := false   # wide layout: the tower beside the column (the guide reads it)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	# Top left: Goals and Spend, each a glyph with its word under it.
	_tasks = HeadBtn.new("list", "Goals")
	_tasks.tooltip_text = "Goals"
	_tasks.pressed.connect(_show_tasks)
	add_child(_tasks)

	# Level: "Lv 6" and a thin bar towards the next level (no coloured pips).
	_pill = UI.panel(UI.PANEL, 24)
	add_child(_pill)
	_level_pill = UI.label("", 17, UI.TEXT, true)   # 17 px: still clear on a small phone
	_level_pill.position = Vector2(0, 5)
	_level_pill.size = Vector2(112, 24)
	_level_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pill.add_child(_level_pill)
	_lv_track = ColorRect.new()
	_lv_track.color = UI.TRACK
	_lv_track.size = Vector2(80, 4)
	_lv_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.add_child(_lv_track)
	_lv_fill = ColorRect.new()
	_lv_fill.color = UI.TEXT
	_lv_fill.size = Vector2(0, 4)
	_lv_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lv_track.add_child(_lv_fill)

	# Big number is cash to the penny; net worth sits on the line below.
	_worth = CountLabel.new(Game.cash_text)
	_worth.name = "CashLabel"   # claimed money flies here (Kit.fly_money)
	_worth.fit_width = Kit.art_max()   # _layout refits it to its column
	_worth.add_theme_font_size_override("font_size", 44)
	_worth.add_theme_font_override("font", UI.DISPLAY)
	_worth.add_theme_color_override("font_color", UI.TEXT)
	_worth.set_value(Game.cash, true)
	add_child(_worth)
	_rate = UI.label("", 15, UI.SUB)
	add_child(_rate)

	# The next step: one quiet line; a tap opens where you can do it.
	_next = UI.flat_button()
	_next.name = "NextStep"
	_next.pressed.connect(_on_next)
	add_child(_next)
	_next_l = UI.label("", 15, UI.TEXT)
	_next_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_l.clip_text = true
	_next_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_next_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next.add_child(_next_l)
	_next_chev = Icon.new("chevron", UI.DIM, 16.0)
	_next.add_child(_next_chev)

	_card = TowerCard.new()
	_card.name = "TowerCard"
	add_child(_card)
	# Chips at the top of the art: per tap, golden sun buffs, first-time hint.
	# They ignore the mouse, so a tap on them still taps the tower.
	_chips = VBoxContainer.new()
	_chips.add_theme_constant_override("separation", 6)
	_chips.position = Vector2(12, 12)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_chips)
	_per_tap = _chip(_chips, 15)
	# Tired taps: the chip dims and a thin bar under the number refills as
	# the hand rests (no words: it just shows the taps coming back).
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 3)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pc := _per_tap.get_parent()
	pc.remove_child(_per_tap)
	pc.add_child(pv)
	pv.add_child(_per_tap)
	_energy = ColorRect.new()
	_energy.color = UI.TRACK
	_energy.custom_minimum_size = Vector2(0, 3)
	_energy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy.visible = false
	pv.add_child(_energy)
	_energy_fill = ColorRect.new()
	_energy_fill.color = UI.TEXT
	_energy_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy.add_child(_energy_fill)
	_buff_row = HBoxContainer.new()
	_buff_row.add_theme_constant_override("separation", 6)
	_buff_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.add_child(_buff_row)
	_frenzy = _chip(_buff_row, 13)
	_rush = _chip(_buff_row, 13)
	var hl := _chip(_chips, 15)
	hl.text = "Tap the tower"
	_hint = hl.get_parent()

	# 1.3: one tap services every company under 75% (only shows when needed).
	_service = UI.pill("", UI.TEXT, UI.INK, 13, 23)
	_service.name = "ServiceAll"
	_service.custom_minimum_size = Vector2(0, 48)
	_service.clip_text = true
	_service.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_service.add_theme_constant_override("h_separation", 0)
	_service.visible = false
	_service.pressed.connect(func():
		Kit.tick()
		var n := Game.service_all()
		if n > 0:
			Kit.haptic("success")
			Kit.toast("Serviced %d compan%s: well kept again" % [n, "y" if n == 1 else "ies"])
			Game.flush_changes()
		else:
			Kit.toast("Not enough cash to service yet")
		_refresh())
	Kit.press_fx(_service)
	add_child(_service)

	# 1.3: Spend smart: one tap spends a share of cash on the best buys.
	_spend = HeadBtn.new("coins", "Spend")
	_spend.name = "SpendSmart"
	_spend.tooltip_text = "Spend smart"
	_spend.pressed.connect(_on_spend)
	add_child(_spend)

	# 1.3: "While you were away": a card at the top of Earn, never a pop-up.
	# What you earned (already in your cash) is kept apart from what waits
	# to be claimed, so Claim never looks like it collects the earnings.
	_away = PanelContainer.new()
	_away.name = "AwayCard"
	_away.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 16, 16, 12))
	_away.visible = false
	add_child(_away)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 2)
	_away.add_child(av)
	# Top: what happened (and "Got it" on the right when nothing waits).
	_away_top = HBoxContainer.new()
	_away_top.add_theme_constant_override("separation", 12)
	av.add_child(_away_top)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_away_top.add_child(tv)
	_away_title = _away_line(tv, 15, UI.TEXT, true)
	_away_body = _away_line(tv, 13, UI.SUB)
	_away_notes = _away_line(tv, 13, UI.SUB)
	_away_tip = _away_line(tv, 13, UI.SUB)
	_away_sep = ColorRect.new()
	_away_sep.color = UI.RAISED
	_away_sep.custom_minimum_size = Vector2(0, 1)
	_away_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sepbox := MarginContainer.new()
	sepbox.add_theme_constant_override("margin_top", 6)
	sepbox.add_theme_constant_override("margin_bottom", 4)
	sepbox.add_child(_away_sep)
	av.add_child(sepbox)
	var wr := HBoxContainer.new()
	wr.add_theme_constant_override("separation", 12)
	av.add_child(wr)
	_away_wrow = wr
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 0)
	wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wv.alignment = BoxContainer.ALIGNMENT_CENTER
	wr.add_child(wv)
	_away_wait = _away_line(wv, 15, UI.TEXT, true)
	_away_wait_sub = _away_line(wv, 13, UI.SUB)
	_away_btn = UI.pill("", UI.TEXT, UI.INK, 15, 24)
	_away_btn.custom_minimum_size = Vector2(96, 48)
	_away_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_away_btn.pressed.connect(_on_away)
	Kit.press_fx(_away_btn)
	wr.add_child(_away_btn)

	# The action strip: a solid panel under the art, three equal tiles.
	_strip = UI.panel(UI.PANEL, 16)
	add_child(_strip)
	_level_btn = _action("level", "Level up", _on_level_up)
	_boost_btn = _action("bolt", "Boost ×%d" % int(Game.BOOST_MULT), _on_boost)
	_auto_btn = _action("cpu", "Auto taps", _on_auto)
	Game.auto_tapped.connect(func(_n: int, _v: float):
		if is_visible_in_tree() and not Motion.reduced():
			Motion.pop(_auto_btn, 1.04))

	resized.connect(_layout)
	Kit.layout_changed.connect(func(_l: bool): _layout())
	# Game.changed fires about ten times a second: note it and refresh on the
	# 4 Hz timer instead (the cash readout animates on its own in between).
	Game.changed.connect(func(): _dirty = true)
	var t := Timer.new()
	t.wait_time = 0.25
	t.autostart = true
	t.timeout.connect(func():
		if _dirty:
			_refresh()   # also runs _tick
		else:
			_tick())
	add_child(t)
	_layout()
	_refresh()


func _away_line(parent: Control, fs: int, col: Color, semi := false) -> Label:
	var l := UI.label("", fs, col, semi)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _chip(parent: Control, fs: int) -> Label:
	## A small solid pill on the art, so its text never sits on lit windows.
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 14, 10, 4))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(pc)
	var l := UI.label("", fs, UI.TEXT, true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	return l


func _action(icon: String, title: String, call: Callable) -> IconButton:
	var b := IconButton.new(icon, 40.0, title)
	b.pressed.connect(call)
	_strip.add_child(b)
	return b


func _refit_cash(w: float) -> void:
	## The big number shrinks to fit its column; a new width needs a refit.
	if is_equal_approx(_worth.fit_width, w):
		return
	_worth.fit_width = w
	_worth.text = ""
	_worth.set_value(Game.cash, true)


func _bottom() -> float:
	## Room kept free at the foot: the tab bar, or a small gap beside a rail.
	return 16.0 if Kit.rail else NAV_SPACE


func _layout() -> void:
	# Side by side on a sideways page that fits two columns, or any short
	# sideways window (no height for the stacked look). Upright pages, even
	# wide tablets, stack: cash, the tower, the actions.
	side = size.x > size.y and (Kit.wide or Kit.short)
	if side:
		_layout_land()
		return
	var w := size.x
	var h := size.y
	# One column: the page less its side margins (16 on a phone), never
	# wider than Kit.art_max() and centred on big upright screens.
	var cw := minf(w - Kit.margin() * 2.0, Kit.art_max())
	var x0 := (w - cw) * 0.5
	_refit_cash(cw)
	# Heights first: what sits above the art, then how tall the art may be.
	var top := 148.0
	if _next.visible:
		top = 128.0 + NEXT_H + 4.0
	var away_h := 0.0
	if _away.visible:
		_place_away(cw)
		away_h = _away.size.y + 10.0
	var room := h - _bottom() - STRIP_H - 12.0 - top - away_h
	var ch := maxf(120.0, room)   # at least 120, so a small screen with the away card still fits
	# A very tall screen: the art stops at CARD_MAX_TALL times its width and
	# the whole stack sits in the middle, the actions just under the art.
	var y0 := 0.0
	if ch > cw * CARD_MAX_TALL:
		ch = cw * CARD_MAX_TALL
		y0 = (room - ch) * 0.5
	_tasks.position = Vector2(x0 - 4.0, y0 + 2)
	_tasks.size = Vector2(52, 52)
	_pill.size = Vector2(112, 48)
	_pill.position = Vector2(x0 + cw - 112, y0 + 4)
	_lv_track.position = Vector2(16, 34)
	_worth.position = Vector2(x0 + 4.0, y0 + 58)
	_rate.position = Vector2(x0 + 6.0, y0 + 112)
	_spend.position = Vector2(x0 + 50.0, y0 + 2)
	_spend.size = Vector2(52, 52)
	_place_service(Vector2(x0 + 110.0, y0 + 4), _pill.position.x - 8.0 - (x0 + 110.0))
	if _next.visible:
		_place_next(Vector2(x0, y0 + 128), cw)
	var y := y0 + top
	if _away.visible:
		_away.position = Vector2(x0, y)
		y += away_h
	_card.position = Vector2(x0, y)
	_card.size = Vector2(cw, ch)
	_strip.position = Vector2(x0, y + ch + 12.0)
	_strip.size = Vector2(cw, STRIP_H)
	var tw := (_strip.size.x - 16.0) / 3.0
	for i in 3:
		var b: IconButton = [_level_btn, _boost_btn, _auto_btn][i]
		b.position = Vector2(8.0 + tw * i, 8.0)
		b.size = Vector2(tw, STRIP_H - 16.0)
	_set_titles()
	_refresh()


func _layout_land() -> void:
	## The column on the left, the tower on the right, sized from this
	## page's own width and height (a phone held sideways, a tablet...).
	var w := size.x
	var h := size.y
	var bottom := _bottom()
	# Beside a rail the rail is the left gap; with a bottom bar, side margins.
	var lpad := 0.0 if Kit.rail else Kit.margin()
	var rpad := 16.0 if Kit.rail else Kit.margin()
	var room := w - lpad - rpad
	var col := minf(room * 0.45, clampf(room * 0.36, LAND_COL, LAND_COL_MAX))
	var cw := clampf(room - col - 16.0, 160.0, maxf(160.0, Kit.art_max()))
	var x0 := lpad + maxf(0.0, (room - (col + 16.0 + cw)) * 0.5)   # centred when very wide
	_refit_cash(col - 8.0)
	_tasks.position = Vector2(x0, 6)
	_tasks.size = Vector2(52, 52)
	_pill.size = Vector2(112, 48)
	_pill.position = Vector2(x0 + col - 112.0, 8)
	_lv_track.position = Vector2(16, 34)
	_worth.position = Vector2(x0 + 8, 62)
	_rate.position = Vector2(x0 + 10, 116)
	_spend.position = Vector2(x0 + 54, 6)
	_spend.size = Vector2(52, 52)
	_place_service(Vector2(x0 + 114, 8), col - 112.0 - 8.0 - 114.0)
	var ytop := 148.0
	var strip_min := MIN_ROW * 3.0 + 16.0
	var cx := x0 + col + 16.0
	var ctop := 8.0
	if _next.visible:
		if 134.0 + NEXT_H + 2.0 + strip_min <= h - bottom:
			_place_next(Vector2(x0 + 4, 134), col - 4.0)
			ytop = 134.0 + NEXT_H + 2.0
		else:
			# A very short window: the next goal tops the tower column, so
			# the three actions keep 48 units each.
			_place_next(Vector2(cx, ctop), cw)
			ctop += NEXT_H + 4.0
	# The away card goes in the column when it fits above the actions (tall
	# screens); otherwise at the top of the tower column, the tower shrinking
	# under it until it is claimed.
	if _away.visible:
		_place_away(col)
		if ytop + _away.size.y + 12.0 + strip_min <= h - bottom:
			_away.position = Vector2(x0, ytop)
			ytop += _away.size.y + 12.0
		else:
			_away.position = Vector2(cx, ctop)
			_place_away(cw)
			ctop += _away.size.y + 8.0
	# The three actions stacked as rows at the foot of the column.
	var row_h := clampf((h - bottom - ytop - 16.0) / 3.0, MIN_ROW, LAND_ROW_H)
	var strip_h := row_h * 3.0 + 16.0
	_strip.position = Vector2(x0, maxf(ytop, h - bottom - strip_h))
	_strip.size = Vector2(col, strip_h)
	for i in 3:
		var b: IconButton = [_level_btn, _boost_btn, _auto_btn][i]
		b.position = Vector2(8.0, 8.0 + row_h * i)
		b.size = Vector2(col - 16.0, row_h)
	# A very tall card sits at the foot, level with the actions.
	var ch := minf(maxf(120.0, h - ctop - bottom), cw * CARD_MAX_TALL)
	_card.position = Vector2(cx, maxf(ctop, h - bottom - ch))
	_card.size = Vector2(cw, ch)
	_set_titles()
	_refresh()


func _set_titles() -> void:
	## Each tile says what it does. Portrait tiles are narrow (about 68 px of
	## text), so they get the short form; the wide layout's rows the long one.
	var bx := int(Game.BOOST_MULT)
	if side:
		_level_btn.set_title("Level up · bigger taps")
		_boost_btn.set_title("Boost · taps ×%d for %s" % [bx, _dur(Game.BOOST_LEN_S)])
		_auto_btn.set_title("Auto · taps for you")
	else:
		_level_btn.set_title("Level up")
		_boost_btn.set_title("Boost ×%d" % bx)
		_auto_btn.set_title("Auto taps")


static func _dur(s: float) -> String:
	if s >= 60.0 and int(s) % 60 == 0:
		return "%d min" % (int(s) / 60)
	return "%d s" % int(s)


func _place_next(at: Vector2, width: float) -> void:
	_next.position = at
	_next.size = Vector2(width, NEXT_H)
	_next_l.position = Vector2(6, 0)
	_fit_next()


func _fit_next() -> void:
	## The chevron follows the text; long lines end in "...".
	var room := _next.size.x - 6.0 - 26.0
	var f: Font = _next_l.get_theme_font("font")
	var tw := minf(room, f.get_string_size(_next_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 2.0)
	_next_l.size = Vector2(tw, NEXT_H)
	_next_chev.position = Vector2(6.0 + tw + 6.0, (NEXT_H - 16.0) * 0.5)


func _refresh() -> void:
	if _worth == null or not is_visible_in_tree():
		return   # nothing to update while another tab is showing
	_dirty = false
	var cf := UI.caps_font(Game.cash_text(Game.cash))
	if cf != _worth_font:
		# Huge sums ("£3Qi") swap to Switzer, which keeps small letters.
		_worth_font = cf
		_worth.add_theme_font_override("font", cf)
		_worth.text = ""
		_worth.set_value(Game.cash, true)
	_worth.set_value(Game.cash)
	var parts: Array = []
	if Game.income_per_hour > 0.0:
		parts.append("+%s /h" % Game.money_short(Game.income_per_hour))
	parts.append("Net worth %s" % Game.money_short(Game.net_worth()))
	_rate.text = "  ·  ".join(parts)
	var maxed := Game.level >= Data.MAX_LEVEL
	var prog := 1.0 if maxed else clampf(Game.level_progress(), 0.0, 1.0)
	if maxed:
		_level_pill.text = "Lv %d · max" % Game.level
	elif Game.can_level_up():
		_level_pill.text = "Lv %d · ready" % Game.level
	else:
		_level_pill.text = "Lv %d · %d%%" % [Game.level, int(prog * 100.0)]
	_lv_fill.size = Vector2(_lv_track.size.x * prog, 4)
	# The guide says it already while it runs, so the chip waits for it to end.
	_hint.visible = Game.taps < 10 and bool(Game.ui.get("guide_done", false)) and not (Game.frenzy_active() or Game.rush_active())
	_tasks.set_dot(Game.unclaimed("goal") + Game.unclaimed("streak") > 0)   # a dot only when a reward waits
	var worn: Array = Game.needs_service()
	_service.visible = not worn.is_empty()
	if _service.visible:
		var full := "Service · %s" % Game.money_short(Game.service_all_cost())
		var fw := _service.get_theme_font("font").get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, _service.get_theme_font_size("font_size")).x
		_service.text = full if fw + 30.0 <= _service.size.x else "Service"
	_spend.visible = not Game.biz.is_empty()
	_refresh_away()
	_refresh_next()
	_tick()


# ---- next step ---------------------------------------------------------------

func _long_gaps() -> bool:
	## True when visits are usually hours apart (from the visit notes kept on
	## the phone). Worked out again only when a visit is added.
	var vs: Array = Game.visits
	if vs.size() == _gaps_n:
		return _gaps_long
	_gaps_n = vs.size()
	var gaps: Array = []
	for i in range(1, vs.size()):
		var a: Dictionary = vs[i - 1]
		var b: Dictionary = vs[i]
		gaps.append(float(b.get("start", 0.0)) - float(a.get("start", 0.0)) - float(a.get("len", 0.0)))
	gaps.sort()
	_gaps_long = gaps.size() >= 3 and float(gaps[gaps.size() / 2]) >= GAP_LONG_S
	return _gaps_long


func _refresh_next() -> void:
	## One line: what to do next (Game.next_step). The away card already says
	## what waits, so the line steps aside while it shows.
	var show := not _away.visible
	var txt := ""
	var col := UI.SUB
	var target := ""
	if show:
		var st: Dictionary = Game.next_step()
		var kind := String(st.get("kind", ""))
		txt = String(st.get("text", ""))
		target = String(st.get("target", ""))
		if kind == "wait" and is_inf(float(st.get("wait_s", 0.0))):
			target = ""   # no income yet ("Tap the tower to earn"): nothing to open
		if kind == "ready":
			# Red only when the strip has no red ring and the guide's ring
			# isn't showing (one red per screen).
			col = UI.RED if _best() == "" and bool(Game.ui.get("guide_done", false)) else UI.TEXT
		elif kind != "hint" and kind != "":
			col = UI.TEXT
		# The x2 income boost runs while you're away: worth starting before a
		# long gap. A quiet line, never a pop-up; a ready step comes first.
		if kind != "ready" and not Game.biz.is_empty() and Game.ibost_ready() and not Game.ibost_active() and _long_gaps():
			txt = "Start ×2 before you leave: it runs while away"
			col = UI.SUB
			target = "business"
		show = txt != ""
	if show != _next.visible:
		_next.visible = show
		_layout()
	if not show:
		return
	_next_target = target
	_next.mouse_filter = Control.MOUSE_FILTER_STOP if target != "" else Control.MOUSE_FILTER_IGNORE
	_next_chev.visible = target != ""
	_next_l.add_theme_color_override("font_color", col)
	if txt != _next_text:
		_next_text = txt
		_next_l.text = txt
		_fit_next()


func _on_next() -> void:
	var tg := _next_target
	if tg == "":
		return
	if Time.get_ticks_msec() - _away_shut_ms < 450:
		return   # the away card just closed and this line moved up under the finger
	Kit.tick()
	match tg:
		"goals":
			push_page.emit(GoalsPage.new())
		"achievements":
			push_page.emit(AchievementsPage.new())
		"business":
			open_tab.emit(1)
		"office":
			push_page.emit(HeadOfficePage.new())
		"bank":
			push_page.emit(BankPage.new())
		"rebirth":
			push_page.emit(RebirthPage.new())
		_:
			if Game.biz.has(tg):
				push_page.emit(BusinessDetail.new(tg))
			else:
				open_tab.emit(1)


# ---- away card ---------------------------------------------------------------

func _place_away(width: float) -> void:
	_away.size = Vector2(width, 0)
	_away.size = Vector2(width, _away.get_combined_minimum_size().y)


static func _n(n: int, one: String, many: String) -> String:
	return "%d %s" % [n, one if n == 1 else many]


func _waiting_text(cb: Dictionary) -> String:
	## What the claim holds, in a few words: "Day 3 gift, 3 goals, 24 medals".
	var out: Array = []
	var cal := int(cb.get("calendar", 0))
	if cal == 1:
		for rw in Game.rewards:
			if String(rw.get("key", "")).begins_with("cal:"):
				out.append(String(rw.get("title", "Calendar gift")).get_slice(" · ", 0))
				break
	elif cal > 1:
		out.append(_n(cal, "calendar gift", "calendar gifts"))
	var parts := [["gifts", "gift", "gifts"], ["goals", "goal", "goals"], ["achievements", "medal", "medals"],
		["terms", "term", "terms"], ["jobs", "contract", "contracts"], ["season", "season prize", "season prizes"],
		["days", "days played gift", "days played gifts"], ["other", "more", "more"]]
	for p in parts:
		var k := int(cb.get(p[0], 0))
		if k > 0:
			out.append(_n(k, p[1], p[2]))
	return ", ".join(out)


func _away_notes_lines(a: Dictionary) -> String:
	## Short notes, two facts a line at most, two lines at most.
	var p: Dictionary = a.get("parts", {})
	var notes: Array = []
	if p.is_empty():
		for s in a.get("notes", []):
			if not String(s).begins_with("Capped"):
				notes.append(String(s))
	else:
		var ex := int(p.get("expansions", 0))
		if ex > 0:
			notes.append(_n(ex, "expansion done", "expansions done"))
		var ms := int(p.get("managers_started", 0))
		if ms > 0:
			notes.append("Managers started %s" % _n(ms, "expansion", "expansions"))
		for k in [["dividends", "Dividends"], ["mined", "Mined"], ["staking", "Locked coins"], ["interest", "Interest"], ["deals", "Deals paid"], ["loan_repaid", "Loan repaid"]]:
			var v := float(p.get(k[0], 0.0))
			if v >= 1.0:
				notes.append("%s %s" % [k[1], Game.money_short(v)])
	var lines: Array = []
	var i := 0
	while i < notes.size() and lines.size() < 2:
		lines.append("  ·  ".join(notes.slice(i, i + 2)))
		i += 2
	return "\n".join(lines)


func _refresh_away() -> void:
	var show := Game.away_unseen
	if show:
		var a: Dictionary = Game.away_summary()
		var p: Dictionary = a.get("parts", {})
		var capped := float(a.get("capped_h", 0.0)) > 0.01
		var title := "Away %s" % Game.clock(float(a.get("seconds", 0.0)))
		if capped:
			title += "  ·  paid for %d h" % int(round(float(p.get("cap_h", Game.offline_cap_h()))))
		var earned := float(a.get("earned", 0.0))
		var body := ("Earned %s · already in your cash" % Game.money_short(earned)) if earned >= 1.0 else "Your companies kept going"
		var notes := _away_notes_lines(a)
		var tip := String(a.get("cap_tip", "")) if capped else ""
		var cb: Dictionary = a.get("claim", {})
		var count := int(cb.get("count", a.get("count", 0)))
		var total := float(cb.get("total", a.get("rewards", 0.0)))
		var wait := ""
		if count > 0:
			wait = ("Waiting %s" % Game.money_short(total)) if total >= 0.01 else "Waiting: %s" % _n(count, "reward", "rewards")
		var key := "|".join([title, body, notes, tip, wait, _waiting_text(cb) if count > 0 else ""])
		if key != _away_key:
			_away_key = key
			_away_title.text = title
			_away_body.text = body
			_away_notes.text = notes
			_away_notes.visible = notes != ""
			_away_tip.text = tip
			_away_tip.visible = tip != ""
			_away_wait.text = wait if count > 0 else ""
			_away_wait.visible = count > 0
			_away_wait_sub.text = _waiting_text(cb) if count > 0 else ""
			_away_wait_sub.visible = count > 0
			_away_sep.get_parent().visible = count > 0
			_away_wrow.visible = count > 0
			# The button sits by what it does: Claim by what waits, Got it
			# beside the news when nothing waits.
			var slot: Control = _away_wrow if count > 0 else _away_top
			if _away_btn.get_parent() != slot:
				_away_btn.get_parent().remove_child(_away_btn)
				slot.add_child(_away_btn)
			if count > 0:
				_away_btn.text = "Claim"
				UI.paint(_away_btn, UI.TEXT, UI.INK, 24)
			else:
				_away_btn.text = "Got it"
				UI.paint_outline(_away_btn)
			if show == _away_was:
				_layout()   # the card's height may have changed
		# The calendar gift is in the claim list (and named here), so nothing
		# else needs to show it.
		Game.streak_unseen = []
	if show != _away_was:
		_away_was = show
		_away.visible = show
		_layout()


var _away_shut_ms := -10000   # when the away card closed (see _on_next)


func _on_away() -> void:
	if not Game.away_unseen:
		return   # already taken: a quick second tap
	_away_shut_ms = Time.get_ticks_msec()
	Kit.tick()
	var from := _away_btn.get_global_rect().get_center()
	Game.away_unseen = false
	var got := Game.claim_all()
	if got > 0.0:
		Kit.haptic("success")
		Kit.fly_money(from, got)
	Game.flush_changes()
	_refresh()


# ---- spend smart ---------------------------------------------------------------

func _on_spend() -> void:
	Kit.tick()
	if Game.cash < 1.0:
		Kit.toast("No cash to spend yet")
		return
	var acts: Array = []
	# Three lines, the amount each would spend on the right (no stack of pills).
	for f in [[0.25, "A quarter"], [0.5, "Half"], [1.0, "All of it"]]:
		var frac: float = f[0]
		acts.append({"text": String(f[1]), "value": Game.money_short(Game.cash * frac), "style": "row", "call": func(): _do_spend(frac)})
	acts.append({"text": "Close", "style": "plain"})
	Kit.sheet("Spend smart", "Buys the best-value company upgrades.", acts)


func _do_spend(frac: float) -> void:
	var got: Array = Game.spend_smart(frac)
	if got.is_empty():
		Kit.toast("Nothing worth buying with that yet")
		return
	Kit.haptic("success")
	Game.flush_changes()
	var total := 0.0
	for g in got:
		total += float(g["spent"])
	# Two columns: what was bought on the left, what it cost on the right.
	var inner: float = Kit.sheet_width() - 40.0
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.custom_minimum_size.x = inner
	for i in range(mini(got.size(), 8)):
		list.add_child(_spent_row(String(got[i]["text"]), Game.money_short(float(got[i]["spent"])), inner, false))
	if got.size() > 8:
		var rest := 0.0
		for i in range(8, got.size()):
			rest += float(got[i]["spent"])
		list.add_child(_spent_row("%d more" % (got.size() - 8), Game.money_short(rest), inner, false))
	var sep := ColorRect.new()
	sep.color = UI.RAISED
	sep.custom_minimum_size = Vector2(inner, 1)
	list.add_child(sep)
	list.add_child(_spent_row("Total", Game.money_short(total), inner, true))
	Kit.sheet("Spent smart", "", [{"text": "Done", "style": "primary"}], true, list)
	_refresh()


func _spent_row(what: String, amount: String, width: float, bold: bool) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size.x = width
	var l := UI.label(what, 15, UI.TEXT if bold else UI.SUB, bold)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	var a := UI.label(amount, 15, UI.TEXT, true)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(a)
	return h


func _place_service(at: Vector2, room: float) -> void:
	## The Service pill sits on the top row, between Spend and the level pill.
	_service.position = at
	_service.size = Vector2(maxf(96.0, room), 48)


func _best() -> String:
	## The one action worth taking now gets the red ring (one red per screen):
	## Level up first, then a ready Boost, then a first Auto clicker.
	if Game.level < Data.MAX_LEVEL and Game.can_level_up():
		return "level"
	if Game.boost_ready() and not Game.boost_active() and Game.taps >= 20:
		return "boost"
	if Game.auto_level == 0 and Game.auto_cost() > 0.0 and Game.cash >= Game.auto_cost():
		return "auto"
	return ""


func _tap_mult() -> float:
	var m := Game.BOOST_MULT if Game.boost_active() else 1.0
	if Game.frenzy_active():
		m = maxf(m, Data.FRENZY_MULT)
	return m


static func afford(cost: float) -> String:
	## When you can afford it: Game.afford_text (counts tapping too) when
	## there is one, else the income-only estimate.
	if Game.has_method("afford_text"):
		return String(Game.call("afford_text", cost))
	return Game.eta(cost)


static func tap_excess() -> float:
	## How far tap "heat" is over the tired line (0 = not tired). Heat cools
	## Data.TAP_HEAT_COOL a second; past TAP_HEAT_MAX taps pay a tenth.
	## Read from Game's own fields until it offers an accessor (see report).
	var heat := maxf(0.0, Game._tap_heat - float(Time.get_ticks_msec() - Game._heat_ms) / 1000.0 * Data.TAP_HEAT_COOL)
	return maxf(0.0, heat - Data.TAP_HEAT_MAX)


func _tick() -> void:
	if _boost_btn == null or not is_visible_in_tree():
		return
	var tired := Game.tap_tired()
	_per_tap.text = Game.money_short(Game.tap_value() * _tap_mult() * (Data.TAP_TIRED_MULT if tired else 1.0)) + " /tap"
	# Tired taps: the chip dims and a thin bar fills as they come back (no
	# words). It fills from the most tired point since tiring to fresh again.
	var ex := tap_excess() if tired else 0.0
	if tired:
		_tired_peak = maxf(maxf(_tired_peak, ex), TIRED_FLOOR)
	else:
		_tired_peak = 0.0
	_per_tap.add_theme_color_override("font_color", UI.SUB if tired else UI.TEXT)
	_energy.visible = tired
	if tired:
		_energy_fill.size = Vector2(_energy.size.x * clampf(1.0 - ex / _tired_peak, 0.0, 1.0), 3)
	_frenzy.get_parent().visible = Game.frenzy_active()
	if Game.frenzy_active():
		_frenzy.text = "×%d taps · %s" % [int(Data.FRENZY_MULT), Game.clock(Game.frenzy_until - Game.now())]
	_rush.get_parent().visible = Game.rush_active()
	if Game.rush_active():
		_rush.text = "×2 income · %s" % Game.clock(Game.rush_until - Game.now())
	_buff_row.visible = Game.frenzy_active() or Game.rush_active()
	# One readiness language: a ready action is bright with a full ring; a
	# waiting one is dim and its ring fills as it gets closer. Only the single
	# best action gets the red ring (one red per screen).
	var best := _best()
	var maxed := Game.level >= Data.MAX_LEVEL
	var can := Game.can_level_up()
	var lv_val := "Max" if maxed else Game.money_short(Game.level_cost())
	if side and not maxed and not can:
		var wait := afford(Game.level_cost())
		if wait != "":
			lv_val += " · " + wait   # the wide layout's rows have room for when
	_level_btn.set_state(UI.TEXT if can or maxed else UI.SUB, 1.0 if maxed else Game.level_progress(), false,
		lv_val, UI.RED if best == "level" else UI.TEXT)
	if Game.boost_active():
		_boost_btn.set_state(UI.TEXT, Game.boost_left() / Game.BOOST_LEN_S, false, Game.clock(Game.boost_left()))
	elif Game.boost_ready():
		_boost_btn.set_state(UI.TEXT, 1.0, false, "Ready" if side else _dur(Game.BOOST_LEN_S), UI.RED if best == "boost" else UI.TEXT)
	else:
		_boost_btn.set_state(UI.SUB, Game.boost_wait_progress(), false, Game.clock(Game.boost_cooldown_left()))
	# Auto clicker: the ring fills towards the next auto tap.
	if Game.auto_level == 0:
		_auto_btn.set_state(UI.TEXT if Game.cash >= Game.auto_cost() else UI.SUB, 1.0 if best == "auto" else -1.0, false,
			Game.money_short(Game.auto_cost()), UI.RED)
	elif Game.auto_running():
		_auto_btn.set_state(UI.TEXT, clampf(Game._auto_acc / Game.auto_interval(), 0.0, 1.0), false, auto_rate_text(Game.auto_rate(), side))
	else:
		_auto_btn.set_state(UI.SUB, 0.0, false, "Paused")


func _show_tasks() -> void:
	Kit.tick()
	push_page.emit(GoalsPage.new())


func _on_level_up() -> void:
	if Game.level_up():
		Kit.haptic("success")
		Motion.pop(_pill, 1.12)
		_card.celebrate()
		Kit.toast("Level %d · %s /tap" % [Game.level, Game.money_short(Game.tap_value())], true)
		Game.flush_changes()
	elif Game.level < Data.MAX_LEVEL:
		Motion.shake(_level_btn)
		var wait := afford(Game.level_cost())
		Kit.toast("Level up needs %s more%s" % [Game.money_short(Game.level_cost() - Game.cash), (" · " + wait) if wait != "" else ""])


static func auto_rate_text(rate: float, long := false) -> String:
	## "3 taps a second" (long) or "3 /s" for the small tile; the number is the
	## one the game pays (Data.AUTO_LEVELS).
	var n := ("%d" % int(rate)) if is_equal_approx(rate, roundf(rate)) else ("%.1f" % rate)
	if long:
		return "%s tap%s a second" % [n, "" if is_equal_approx(rate, 1.0) else "s"]
	return "%s /s" % n


static func share_text(share: float) -> String:
	if is_equal_approx(share, 0.5):
		return "half"
	return "%d%% of" % int(round(share * 100.0))


func _on_auto() -> void:
	Kit.tick()
	var lv := Game.auto_level
	var maxed := Game.auto_cost() <= 0.0
	var body := "Taps for you while you play. Each auto tap is %s a tap. Stops after %d minutes idle." % [share_text(Data.AUTO_TAP_SHARE), int(Data.AUTO_IDLE_S / 60.0)]
	if lv > 0:
		body += "\nNow: level %d, %s." % [lv, auto_rate_text(Game.auto_rate(), true)]
	var actions: Array = []
	if not maxed:
		var nxt: Array = Data.AUTO_LEVELS[lv]
		body += "\nNext: %s." % auto_rate_text(float(nxt[1]), true)
		var can := Game.cash >= float(nxt[0])
		actions.append({"text": ("Upgrade · " if lv > 0 else "Buy · ") + Game.money_short(float(nxt[0])) if can else "Need " + Game.money_short(float(nxt[0]) - Game.cash), "style": "primary", "disabled": not can, "call": func():
			if Game.buy_auto():
				Kit.haptic("success")
				Kit.sound("buy")
				Kit.toast("Auto clicker · level %d" % Game.auto_level, true)
				Game.flush_changes()
				_tick()})
	else:
		body += "\nFully upgraded."
	actions.append({"text": "Close", "style": "plain"})
	Kit.sheet("Auto clicker", body, actions)


func _on_boost() -> void:
	if Game.boost_ready() and Game.taps < 20:
		# Don't waste the boost before the player knows to tap.
		Motion.shake(_boost_btn)
		Kit.toast("Tap the tower first")
		return
	if Game.start_boost():
		Kit.haptic("medium")
		Motion.pop(_boost_btn, 1.1)
	else:
		Motion.shake(_boost_btn)
	_tick()


class HeadBtn extends Button:
	## A glyph with its word under it (Goals, Spend): a 52 px square to tap,
	## and a round red dot when a reward waits.
	var dot := false
	var _icon: Icon
	var _l: Label

	func _init(kind: String, word: String) -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		add_theme_stylebox_override("pressed", UI.box(Color(UI.RAISED, 0.6), 14))
		custom_minimum_size = Vector2(52, 52)
		size = custom_minimum_size
		_icon = Icon.new(kind, UI.TEXT, 24.0)
		add_child(_icon)
		_l = UI.label(word, 13, UI.SUB)
		_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_l)
		resized.connect(_lay)
		_lay()
		Kit.press_fx(self)

	func _lay() -> void:
		_icon.position = Vector2((size.x - 24.0) * 0.5, 6.0)
		_l.position = Vector2(0.0, 31.0)
		_l.size = Vector2(size.x, 18.0)
		pivot_offset = size * 0.5

	func set_dot(on: bool) -> void:
		if on != dot:
			dot = on
			queue_redraw()

	func _draw() -> void:
		if dot:
			draw_circle(Vector2(size.x * 0.5 + 14.0, 8.0), 4.0, UI.RED)
