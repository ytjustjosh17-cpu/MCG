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
var _bank_ic: Icon          # Auto deposit is banking: earnings skip the cash
var _rate_at := Vector2.ZERO   # where the rate line sits without the icon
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
var _level_btn: Button      # IconButtons on a phone; the Tapping panel's buttons on a computer
var _boost_btn: Button
var _auto_btn: Button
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
	if not Kit.desktop:
		# Follows the cash every frame, so fast tapping glides on smoothly
		# instead of in steps four times a second.
		_worth.source = func() -> float: return Game.cash
	add_child(_worth)
	_rate = UI.label("", 15, UI.SUB)
	_rate.name = "RateLine"
	_rate.tooltip_text = "Open the Bank"
	# While earnings go to the bank, a tap on this line opens the Bank.
	_rate.gui_input.connect(func(e: InputEvent):
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and Game.banking() and not Kit.dragged:
			Kit.tick()
			push_page.emit(BankPage.new()))
	add_child(_rate)
	# Auto deposit: a small bank icon starts the line while earnings go to
	# the bank, so the cash above staying still reads as meant.
	_bank_ic = Icon.new("bank", UI.BRASS_HI, 18.0)   # gold: your money is going to the bank
	_bank_ic.name = "CashBank"
	_bank_ic.visible = false
	add_child(_bank_ic)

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
			Kit.toast("Serviced %d compan%s" % [n, "y" if n == 1 else "ies"])
			Game.flush_changes()
		else:
			Kit.toast("Not enough cash")
		_refresh())
	Kit.press_fx(_service)
	add_child(_service)

	# 1.3: Spend smart: one tap spends a share of cash on the best buys.
	_spend = HeadBtn.new("coins", "Spend")
	_spend.name = "SpendSmart"
	_spend.tooltip_text = "Spend smart"
	_spend.pressed.connect(_on_spend)
	_hold_opens_settings(_spend)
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
	_away_body = _away_line(tv, 13 if Kit.desktop else 15, UI.SUB if Kit.desktop else UI.TEXT)   # phone: the main news reads first (a3 M15)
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
	if Kit.desktop:
		_strip.visible = false
		_build_desk()   # a dashboard: the tower, a column of panels, the log
	else:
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
		if Kit.desktop:
			_desk_upkeep(t.wait_time)   # the log follows the game even while another section shows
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
	if Kit.desktop:
		_layout_desk()
		return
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
	_rate_at = Vector2(x0 + 6.0, y0 + 112)
	_place_bank_ic()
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
		var b := [_level_btn, _boost_btn, _auto_btn][i] as IconButton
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
	_rate_at = Vector2(x0 + 10, 116)
	_place_bank_ic()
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
		var b := [_level_btn, _boost_btn, _auto_btn][i] as IconButton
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
	var lv := _level_btn as IconButton
	var bo := _boost_btn as IconButton
	var au := _auto_btn as IconButton
	if side:
		lv.set_title("Level up")
		bo.set_title("Boost ×%d · %s" % [bx, _dur(Game.BOOST_LEN_S)])
		au.set_title("Auto taps")
	else:
		lv.set_title("Level up")
		bo.set_title("Boost ×%d" % bx)
		au.set_title("Auto taps")


static func _dur(s: float) -> String:
	if Kit.desktop:
		return UI.dur(s)   # the one computer style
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


func refresh() -> void:
	## main.gd calls this when the player is back at the PC.
	_refresh()


static func away_body(earned: float, banked: float) -> String:
	## The Away card's line: where the pay went (Auto deposit banks it).
	if earned < 1.0:
		return ""
	if banked >= earned - 0.5:
		return "+%s in your bank" % Game.money_short(earned)
	if banked >= 1.0:
		return "+%s · %s in your bank" % [Game.money_short(earned), Game.money_short(banked)]
	return "+%s in your cash" % Game.money_short(earned)


func _place_bank_ic() -> void:
	## The rate line moves over for the bank icon while it shows.
	if _bank_ic == null:
		return
	_bank_ic.position = _rate_at + Vector2(0.0, 2.0)
	_rate.position = _rate_at + Vector2(22.0 if _bank_ic.visible else 0.0, 0.0)


func _refresh() -> void:
	if _worth == null or not is_visible_in_tree():
		return   # nothing to update while another tab is showing
	_dirty = false
	if Kit.desktop:
		_refresh_desk()
		return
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
	if Game.banking():
		# Auto deposit: say where the money is going, first (a tap opens the Bank).
		parts = ["%s in bank" % Game.money_short(Game.savings())] + parts.slice(0, 1)
	_rate.text = "  ·  ".join(parts)
	_rate.add_theme_color_override("font_color", UI.TEXT if Game.banking() else UI.SUB)
	_rate.mouse_filter = Control.MOUSE_FILTER_STOP if Game.banking() else Control.MOUSE_FILTER_IGNORE
	_rate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if Game.banking() else Control.CURSOR_ARROW
	if _bank_ic.visible != Game.banking():
		_bank_ic.visible = Game.banking()
		_place_bank_ic()
	var maxed := Game.level >= Data.MAX_LEVEL
	var prog := 1.0 if maxed else clampf(Game.level_progress(), 0.0, 1.0)
	if maxed:
		_level_pill.text = "Lv %d · Max" % Game.level
	elif Game.can_level_up():
		_level_pill.text = "Lv %d · Ready" % Game.level
	else:
		_level_pill.text = "Lv %d · %d%%" % [Game.level, int(prog * 100.0)]
	_lv_fill.size = Vector2(_lv_track.size.x * prog, 4)
	# The guide says it already while it runs, so the chip waits for it to end.
	_hint.visible = Game.taps < 10 and bool(Game.ui.get("guide_done", false)) and not (Game.frenzy_active() or Game.rush_active())
	# A dot only when a reward waits, and not while the guide talks (it
	# shows from the guide's Goals step, which points at it).
	_tasks.set_dot(Game.unclaimed("goal") + Game.unclaimed("streak") > 0 and (not _guide_on() or String(Guide.STEPS[clampi(int(Game.ui.get("guide_step", 0)), 0, Guide.STEPS.size() - 1)][0]) == "goals"))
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


func _guide_on() -> bool:
	## The first-time guide is on screen (it marks itself done when it ends).
	return not bool(Game.ui.get("guide_done", false)) and is_inside_tree() and get_tree().get_first_node_in_group("guide") != null


func _refresh_next() -> void:
	## One line: what to do next (Game.next_step). The away card already says
	## what waits, so the line steps aside while it shows.
	# While the first-time guide runs it is the one prompt (a3 M6).
	var show := not _away.visible and not _guide_on()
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
			txt = "Start ×2 before you go"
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
	## What the claim holds, in a few words: "Day 3 gift, 3 goals, 24 achievements".
	var out: Array = []
	var cal := int(cb.get("calendar", 0))
	if cal == 1:
		for rw in Game.rewards:
			if String(rw.get("key", "")).begins_with("cal:"):
				out.append(String(rw.get("title", "Calendar gift")).get_slice(" · ", 0))
				break
	elif cal > 1:
		out.append(_n(cal, "calendar gift", "calendar gifts"))
	var parts := [["gifts", "gift", "gifts"], ["goals", "goal", "goals"], ["achievements", "achievement", "achievements"],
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
			notes.append("Managers: %s" % _n(ms, "expansion", "expansions"))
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


static func cap_line(cap_h: float) -> String:
	## "Paid for 8h, the away limit." and, when Head office can raise it,
	## "Head office can raise it to 9h (£100K)." Numbers from the game.
	var t := "Paid for %s, the away limit." % UI.dur(roundf(cap_h) * 3600.0)
	var st: Dictionary = Game.away_steps()
	if float(st.get("next_price", 0.0)) > 0.0:
		t += "\nHead office can raise it to %s (%s)." % [UI.dur(float(st["next_hours"]) * 3600.0), Game.money_short(float(st["next_price"]))]
	return t


func _refresh_away() -> void:
	var show := Game.away_unseen
	if show:
		var a: Dictionary = Game.away_summary()
		var p: Dictionary = a.get("parts", {})
		var capped := float(a.get("capped_h", 0.0)) > 0.01
		var title := "Away %s" % BusinessPage.clk(float(a.get("seconds", 0.0)))
		var cap_h := float(p.get("cap_h", Game.offline_cap_h()))
		if capped and Kit.desktop:
			title += "  ·  paid for %s" % UI.dur(roundf(cap_h) * 3600.0)   # "8h", like "Away 1d 2h" beside it
		var earned := float(a.get("earned", 0.0))
		var body := away_body(earned, float(p.get("banked", 0.0)))
		var notes := _away_notes_lines(a)
		var tip := String(a.get("cap_tip", "")) if capped else ""
		if capped and not Kit.desktop:
			tip = cap_line(cap_h)   # phone: why only 8h paid, and Head office as an offer (a3 M15)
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
			_away_body.visible = body != ""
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
			var ar := 8 if Kit.desktop else 24
			if count > 0:
				_away_btn.text = "Claim"
				UI.paint(_away_btn, UI.TEXT, UI.INK, ar)
			else:
				_away_btn.text = "Got it"
				UI.paint_outline(_away_btn, UI.TEXT, ar)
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
# 1.4.x: the first press asks what Spend smart may buy and how much (a
# compact sheet, saved once); after that every press spends at once and a
# toast says what it bought. Hold Spend (a computer: right-click, or the
# gear) to change the settings; Settings has them too.

func _on_spend() -> void:
	if _hold_fired:
		_hold_fired = false   # the release of a long press: the sheet is open
		return
	Kit.tick()
	if not Game.smart_spend_set():
		_spend_settings()
		return
	_do_spend()


func _spend_settings() -> Control:
	## The Smart spend settings as a compact sheet: switches, how much, Save.
	var form := SmartSpendForm.new(Game.smart_spend, false, false)
	form.custom_minimum_size.x = Kit.sheet_width() - (48.0 if Kit.desktop else 40.0)
	var first := not Game.smart_spend_set()
	return Kit.sheet("Smart spend", "Quickest payback first. Keeps cash for your next big step.", [
		{"text": "Save", "style": "primary", "call": func():
			Game.set_smart_spend(form.value)
			Kit.haptic("success")
			if first:
				Kit.toast("Saved. %s to change." % ("Right-click Spend smart" if Kit.desktop else "Hold Spend"))
			_refresh()},
		{"text": "Close", "style": "plain"}], true, form)


func _do_spend() -> void:
	if Game.smart_spendable() < 1.0:
		# Savings are never spent by themselves: say where the money is.
		Kit.toast("No cash. Withdraw from the bank first" if Game.savings() >= 1.0 else "No cash to spend yet")
		return
	var got: Array = Game.spend_smart_now()
	if got.is_empty():
		Kit.toast("Nothing worth buying yet")
		return
	Kit.haptic("success")
	Game.flush_changes()
	# A phone toast is one line: at most two parts there ("3 companies, more").
	Kit.toast(Game.smart_summary(got, 4 if Kit.desktop or Kit.wide else 2))
	_refresh()


var _hold_fired := false   # a long press opened the settings: ignore its release


func _clear_hold() -> void:
	_hold_fired = false


func _hold_opens_settings(b: Button) -> void:
	## Phone: hold the button half a second to open the settings (no spend).
	## A computer: right-click does the same.
	b.button_down.connect(func():
		var t0 := Time.get_ticks_msec()
		b.set_meta("down_ms", t0)
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(b) and b.is_pressed() and int(b.get_meta("down_ms", 0)) == t0:
				_hold_fired = true
				Kit.haptic("selection")
				_spend_settings()))
	# A hold whose release never presses the button (the finger slid off,
	# or the sheet took it) must not swallow the next real tap.
	b.button_up.connect(func(): _clear_hold.call_deferred())
	b.gui_input.connect(func(e: InputEvent):
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_RIGHT:
			b.accept_event()
			if not mb.pressed:
				_spend_settings.call_deferred())   # on release, so the press is over first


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
	if Kit.desktop:
		return BusinessPage.eta(cost)   # the same plan, the one computer time style
	if Game.has_method("afford_text"):
		return String(Game.call("afford_text", cost))
	return BusinessPage.eta(cost)


static func tap_excess() -> float:
	## How far tap "heat" is over the tired line (0 = not tired). Heat cools
	## Data.TAP_HEAT_COOL a second; past TAP_HEAT_MAX taps pay a tenth.
	## Read from Game's own fields until it offers an accessor (see report).
	if Game.has_method("tap_heat_excess"):
		return float(Game.call("tap_heat_excess"))
	var heat := maxf(0.0, Game._tap_heat - float(Time.get_ticks_msec() - Game._heat_ms) / 1000.0 * Data.TAP_HEAT_COOL)
	return maxf(0.0, heat - Data.TAP_HEAT_MAX)


func _tick() -> void:
	if _boost_btn == null or not is_visible_in_tree():
		return
	if Kit.desktop:
		_tick_desk()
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
		_frenzy.text = "×%d taps · %s" % [int(Data.FRENZY_MULT), BusinessPage.clk(Game.frenzy_until - Game.now())]
	_rush.get_parent().visible = Game.rush_active()
	if Game.rush_active():
		_rush.text = "×2 income · %s" % BusinessPage.clk(Game.rush_until - Game.now())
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
	(_level_btn as IconButton).set_state(UI.TEXT if can or maxed else UI.SUB, 1.0 if maxed else Game.level_progress(), false,
		lv_val, UI.RED if best == "level" else UI.TEXT)
	if Game.boost_active():
		(_boost_btn as IconButton).set_state(UI.TEXT, Game.boost_left() / Game.BOOST_LEN_S, false, BusinessPage.clk(Game.boost_left()))
	elif Game.boost_ready():
		(_boost_btn as IconButton).set_state(UI.TEXT, 1.0, false, "Ready", UI.RED if best == "boost" else UI.TEXT)   # a word, not only a full bar (a3 M8)
	else:
		(_boost_btn as IconButton).set_state(UI.SUB, Game.boost_wait_progress(), false, BusinessPage.clk(Game.boost_cooldown_left()))
	# Auto clicker: the ring fills towards the next auto tap.
	if Game.auto_level == 0:
		(_auto_btn as IconButton).set_state(UI.TEXT if Game.cash >= Game.auto_cost() else UI.SUB, 1.0 if best == "auto" else -1.0, false,
			Game.money_short(Game.auto_cost()), UI.RED)
	elif Game.auto_running():
		(_auto_btn as IconButton).set_state(UI.TEXT, clampf(Game._auto_acc / Game.auto_interval(), 0.0, 1.0), false, auto_rate_text(auto_now(), side))
	else:
		(_auto_btn as IconButton).set_state(UI.SUB, 0.0, false, "Paused")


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


static func auto_now() -> float:
	## The auto clicker's live rate (W2: it can slow while taps run hot).
	return float(Game.call("auto_rate_now")) if Game.has_method("auto_rate_now") else Game.auto_rate()


static func auto_name() -> String:
	## One name per platform, the one on its button (a3 M14): a phone's
	## strip says "Auto taps", a computer's "Auto clicker".
	return "Auto clicker" if Kit.desktop else "Auto taps"


func _on_auto() -> void:
	Kit.tick()
	var lv := Game.auto_level
	var maxed := Game.auto_cost() <= 0.0
	var body := "Each auto tap: %s a tap.\nStops after %s idle." % [share_text(Data.AUTO_TAP_SHARE), UI.dur(Data.AUTO_IDLE_S) if Kit.desktop else "%d min" % int(Data.AUTO_IDLE_S / 60.0)]
	if lv > 0:
		body += "\nNow: level %d, %s" % [lv, auto_rate_text(auto_now(), true)]
	var actions: Array = []
	if not maxed:
		var nxt: Array = Data.AUTO_LEVELS[lv]
		body += "\nNext: %s" % auto_rate_text(float(nxt[1]), true)
		var can := Game.cash >= float(nxt[0])
		actions.append({"text": ("Upgrade · " if lv > 0 else "Buy · ") + Game.money_short(float(nxt[0])) if can else "Need " + Game.money_short(float(nxt[0]) - Game.cash), "style": "primary", "disabled": not can, "call": func():
			if Game.buy_auto():
				Kit.haptic("success")
				Kit.sound("buy")
				Kit.toast("%s · Level %d" % [auto_name(), Game.auto_level], true)
				Game.flush_changes()
				_tick()})
	else:
		body += "\nMax level"
	actions.append({"text": "Close", "style": "plain"})
	Kit.sheet(auto_name(), body, actions)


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


# ---- desktop (Kit.desktop) -------------------------------------------------------
# A dashboard instead of the phone's stack: the page header (Earn, Service,
# Spend smart); on the left the tower with a strip of figures under it
# (today's top goal with its meter, and this session; income an hour is the
# status bar's); on the
# right one column of panels that ends where the tower does (the away card,
# Tapping with Level up, Boost and the Auto clicker, the daily gift, rewards
# to claim, then Recent; goals have their own section). One arrangement
# at every size, from the left edge up to Kit.content_max(). Space taps the tower
# (key_tap). Phones never build any of this.

const DESK_RCOL_MIN := 320.0
const DESK_RCOL_MAX := 400.0
const DESK_HEAD_H := 56.0
const DESK_LOG_ROWS := 3     # Recent keeps at least this many lines

var _dk_head: HBoxContainer
var _dk_spend: Button
var _dk_spend_set: Button   # the gear beside Spend smart
var _dk_service: Button
var _dk_rcol: ScrollContainer
var _dk_rbox: VBoxContainer
var _dk_tap: DeskPanel
var _dk_pertap: DeskPanel.Stat
var _dk_crit: DeskPanel.Stat
var _dk_combo: DeskPanel.Stat
var _dk_level: EarnDesk.ActionRow
var _dk_boost: EarnDesk.ActionRow
var _dk_auto: EarnDesk.ActionRow
var _dk_gift: EarnDesk.GiftPanel
var _dk_claims: ClaimList
var _dk_log: EarnDesk.EventLog
var _dk_pulse: EarnDesk.Pulse
# The log's bookkeeping (this session only, nothing saved).
var _dk_earned := -1.0      # total_earned when the last income line was written
var _dk_known := 0.0        # earned since then on lines of their own (taps, auto, dividends, claims)
var _dk_income_t := 0.0     # seconds of play since the last income line
var _dk_keys := {}          # rewards waiting: key -> [title, amount]
var _dk_frenzy := false
var _dk_rush := false
const DESK_INCOME_S := 60.0
var _dk_back_ms := -100000   # when the player came back to the PC (the waking click)
const DESK_WAKE_MS := 600


func _dk_waking() -> bool:
	## The click that brings the player back lands on what is under the
	## mouse: it must not buy a level, the auto clicker or a service, or
	## start the hourly Boost. (A tower tap may pass.)
	return Time.get_ticks_msec() - _dk_back_ms < DESK_WAKE_MS


func _build_desk() -> void:
	side = true   # the guide floats its card on the tower, as in the wide layout
	for n in [_tasks, _pill, _worth, _rate, _next, _spend, _service]:
		(n as CanvasItem).visible = false
	_per_tap.get_parent().get_parent().visible = false   # per tap is a figure in the Tapping panel
	(_hint.get_child(0) as Label).text = "Click the tower or press Space"
	# The page header, as on every section: the title, then its actions.
	_dk_head = HBoxContainer.new()
	_dk_head.name = "DeskHeader"
	_dk_head.add_theme_constant_override("separation", 8)
	_dk_head.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_dk_head)
	var title := UI.display("Earn", Kit.fs_title())
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dk_head.add_child(title)
	_dk_service = DeskUI.button("Service", "secondary")
	_dk_service.name = "ServiceAll"
	_dk_service.focus_mode = Control.FOCUS_NONE
	_dk_service.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dk_service.visible = false
	_dk_service.pressed.connect(_on_service_desk)
	_dk_head.add_child(_dk_service)
	_dk_spend = DeskUI.button("Spend smart", "secondary",
		"Spends cash on the buys that pay back fastest. Right-click to set up.")
	_dk_spend.name = "SpendSmart"
	_dk_spend.focus_mode = Control.FOCUS_NONE
	_dk_spend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dk_spend.pressed.connect(_on_spend)
	_hold_opens_settings(_dk_spend)
	_dk_head.add_child(_dk_spend)
	# The gear beside it: what Spend smart may buy and how much.
	_dk_spend_set = DeskUI.icon_button("gear", "Smart spend settings", Kit.ctrl_h())
	_dk_spend_set.name = "SpendSettings"
	_dk_spend_set.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dk_spend_set.pressed.connect(func():
		Kit.tick()
		_spend_settings())
	_dk_head.add_child(_dk_spend_set)
	# The right column: panels in a scroll (a short window scrolls it).
	_dk_rcol = ScrollContainer.new()
	_dk_rcol.name = "DeskPanels"
	_dk_rcol.scroll_deadzone = 10
	_dk_rcol.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_dk_rcol)
	_dk_rbox = VBoxContainer.new()
	_dk_rbox.add_theme_constant_override("separation", 16)
	_dk_rbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dk_rcol.add_child(_dk_rbox)
	# The away card becomes the column's first panel.
	var sb := UI.box(UI.PANEL, Kit.radius(), 16, 14)
	sb.set_border_width_all(1)
	sb.border_color = UI.DESK_EDGE
	_away.add_theme_stylebox_override("panel", sb)
	_away_btn.custom_minimum_size = Vector2(88, Kit.ctrl_h())
	_away_btn.add_theme_font_size_override("font_size", Kit.fs_body())
	_away_title.add_theme_font_size_override("font_size", Kit.fs_section())
	for l in [_away_body, _away_notes, _away_tip, _away_wait_sub]:
		(l as Label).add_theme_font_size_override("font_size", Kit.fs_secondary())
	_away_wait.add_theme_font_size_override("font_size", Kit.fs_body())
	_away_sep.color = UI.DESK_LINE
	remove_child(_away)
	_dk_rbox.add_child(_away)
	# Tapping: three figures, then the three actions.
	_dk_tap = DeskPanel.new("Tapping")
	_dk_tap.name = "TappingPanel"
	_dk_rbox.add_child(_dk_tap)
	_dk_tap.header_right.add_child(_key_hint("Space", "to tap"))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 16)
	_dk_tap.body.add_child(stats)
	_dk_pertap = DeskPanel.Stat.new("Per tap", "", true, 32)
	_dk_crit = DeskPanel.Stat.new("Big taps", "", false, 18)
	_dk_combo = DeskPanel.Stat.new("Combo", "", false, 18)
	_dk_pertap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st in [_dk_pertap, _dk_crit, _dk_combo]:
		stats.add_child(st)
	_dk_crit.size_flags_vertical = Control.SIZE_SHRINK_END
	_dk_combo.size_flags_vertical = Control.SIZE_SHRINK_END
	var line := MarginContainer.new()
	line.add_theme_constant_override("margin_top", 4)
	line.add_theme_constant_override("margin_bottom", 4)
	line.add_child(DeskUI.hairline())
	_dk_tap.body.add_child(line)
	_dk_level = EarnDesk.ActionRow.new("level", "Level up")
	_dk_boost = EarnDesk.ActionRow.new("bolt", "Boost")
	_dk_auto = EarnDesk.ActionRow.new("cpu", "Auto clicker")
	for r in [_dk_level, _dk_boost, _dk_auto]:
		_dk_tap.body.add_child(r)
	_dk_tap.body.add_theme_constant_override("separation", 12)
	_level_btn = _dk_level.btn
	_boost_btn = _dk_boost.btn
	_auto_btn = _dk_auto.btn
	_level_btn.pressed.connect(_on_level_desk)
	_boost_btn.pressed.connect(_on_boost_desk)
	_auto_btn.pressed.connect(_on_auto_desk)
	# The daily gift, rewards to claim (the gift claims in its own panel),
	# today's goals, then Recent in the room the column has left.
	_dk_gift = EarnDesk.GiftPanel.new()
	_dk_rbox.add_child(_dk_gift)
	_dk_claims = EarnClaims.new()
	_dk_rbox.add_child(_dk_claims)
	_dk_log = EarnDesk.EventLog.new()
	_dk_log.name = "RecentLog"
	_dk_rbox.add_child(_dk_log)
	# Under the tower: today's top goal and this session (the status bar has the next step).
	_dk_pulse = EarnDesk.Pulse.new()
	add_child(_dk_pulse)
	_dk_hooks()


func _key_hint(key: String, words: String) -> Control:
	## A quiet key cap and its words ("Space to tap"), so the key is never a secret.
	var h := HBoxContainer.new()
	h.name = "KeyHint"
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(EarnDesk.key_cap(key))
	var l := UI.label(words, Kit.fs_caption(), EarnDesk.sub())
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


func _layout_desk() -> void:
	# The shared edges (Kit.desk_sides): the gutter on the left whether or
	# not the inspector is open, so the page never shifts when it opens.
	var sides := Kit.desk_sides(size.x)
	var m := sides.x
	var w := size.x - sides.y + m   # the content's width plus a gutter each side (the maths below)
	var h := size.y
	if w < 10.0 or h < 10.0:
		return
	_dk_head.position = Vector2(m, 0)
	_dk_head.size = Vector2(w - m * 2.0, DESK_HEAD_H)
	var top := DESK_HEAD_H + 4.0
	var bot := h - 24.0
	var rw := clampf(w * 0.3, DESK_RCOL_MIN, DESK_RCOL_MAX)
	var gap := 16.0
	var ch := bot - top
	var cw := maxf(160.0, w - m * 2.0 - rw - gap)
	# The right column runs the tower's full height; Recent takes what is left.
	_dk_rcol.position = Vector2(m + cw + gap, top)
	_dk_rcol.size = Vector2(rw, ch)
	var ph := float(EarnDesk.Pulse.H)
	_card.position = Vector2(m, top)
	_card.size = Vector2(cw, ch - ph - 12.0)
	_dk_pulse.position = Vector2(m, bot - ph)
	_dk_pulse.fit_width(cw)
	_dk_pulse.size = Vector2(cw, ph)
	_fit_rcol()


func _fit_rcol() -> void:
	## Share the right column's height so it ends where the tower does: the
	## panels above at their own height; Recent takes the rest (at least
	## DESK_LOG_ROWS lines). When the panels above already fill it (the away
	## card, a long To claim), the column scrolls and Recent sits at its
	## smallest at the end. (Goals have their own section on a computer.)
	if _dk_log == null or _dk_rcol.size.y < 10.0:
		return
	var sep := float(_dk_rbox.get_theme_constant("separation"))
	var used := 0.0
	for c in _dk_rbox.get_children():
		var cc := c as Control
		if cc == null or not cc.visible or cc == _dk_log:
			continue
		used += cc.get_combined_minimum_size().y + sep
	var room := _dk_rcol.size.y - used   # for Recent
	var want := floorf(maxf(_dk_log.height_for(DESK_LOG_ROWS), room))
	if absf(_dk_log.custom_minimum_size.y - want) >= 1.0:
		_dk_log.custom_minimum_size.y = want


func key_tap(event: InputEvent = null) -> float:
	## Desktop: Space taps the tower (main.gd sends the key here while Earn
	## shows). Through TowerCard.key_tap and Game.key_tap: a held key (echo)
	## pays nothing and lights nothing; the combo counts fresh presses only.
	if event == null:
		var k := InputEventKey.new()   # an old caller with no event: main has already checked it is a fresh press
		k.keycode = KEY_SPACE
		k.pressed = true
		event = k
	if _card == null:
		return 0.0
	return _card.key_tap(event)


func _refresh_desk() -> void:
	_hint.visible = Game.taps < 10 and bool(Game.ui.get("guide_done", false)) and not (Game.frenzy_active() or Game.rush_active())
	var worn: Array = Game.needs_service()
	_dk_service.visible = not worn.is_empty()
	if _dk_service.visible:
		_dk_service.text = "Service · %s" % Game.money_short(Game.service_all_cost())
		_dk_service.tooltip_text = "Services %d compan%s, as far as your cash goes" % [
			worn.size(), "y" if worn.size() == 1 else "ies"]
	_dk_spend.visible = not Game.biz.is_empty()
	_dk_spend_set.visible = _dk_spend.visible
	_refresh_away()
	_dk_gift.refresh()
	_tick_desk()


func _tick_desk() -> void:
	var tv := Game.tap_value()
	var tired := Game.tap_tired()
	var mult := _tap_mult()
	var shown := tv * mult * (Data.TAP_TIRED_MULT if tired else 1.0)
	_dk_pertap.set_value(Game.money_short(shown), EarnDesk.sub() if tired else UI.TEXT)
	_dk_pertap.cap.text = "Per tap · Tired" if tired else ("Per tap · ×%d" % int(mult) if mult > 1.0 else "Per tap")
	_dk_pertap.tooltip_text = _pertap_tip(tv, tired)
	_dk_crit.set_value("%s%% · ×%d" % [_pct(Game.crit_chance()), int(Game.crit_mult())])
	_dk_crit.tooltip_text = "Each tap has a %s%% chance to be a big tap, paying ×%d (%s now). The chance grows %s%% a level." % [
		_pct(Game.crit_chance()), int(Game.crit_mult()), Game.money_short(tv * Game.crit_mult()), _pct(Data.CRIT_PER_LEVEL)]
	var combo := int(_card._combo) if Time.get_ticks_msec() - int(_card._combo_ms) < TowerCard.COMBO_GAP_MS else 0
	var cm := Game.combo_mult(combo)
	_dk_combo.set_value("×%.1f" % cm if cm > 1.0 else "×1", UI.TEXT if cm > 1.0 else EarnDesk.sub())
	_dk_combo.tooltip_text = "Taps in a row, each within %s s of the last: from %d each tap pays more, up to ×%s at %d.%s" % [
		str(snappedf(TowerCard.COMBO_GAP_MS / 1000.0, 0.1)), Data.COMBO_START, _num(Data.COMBO_MAX_MULT), Data.COMBO_FULL,
		(" Now %d in a row." % combo) if combo > 0 else ""]
	# Golden sun buffs: chips on the art, as on a phone.
	_frenzy.get_parent().visible = Game.frenzy_active()
	if Game.frenzy_active():
		_frenzy.text = "×%d taps · %s" % [int(Data.FRENZY_MULT), BusinessPage.clk(Game.frenzy_until - Game.now())]
	_rush.get_parent().visible = Game.rush_active()
	if Game.rush_active():
		_rush.text = "×2 income · %s" % BusinessPage.clk(Game.rush_until - Game.now())
	_buff_row.visible = Game.frenzy_active() or Game.rush_active()
	var best := _best()
	_tick_level(tv, best)
	_tick_boost(tv, best)
	_tick_auto(tv, best)
	_dk_pulse.refresh()
	_dk_log.render()
	_fit_rcol()


func _pertap_tip(tv: float, tired: bool) -> String:
	var base := Data.tap_base(Game.level)
	var inc := Game.income_per_hour * Data.TAP_INCOME_SHARE
	var lines: Array = ["Level %d: %s a tap, plus %s of an hour's income (%s)." % [Game.level, Game.money_short(base),
		_pct(Data.TAP_INCOME_SHARE), Game.money_short(inc)]]
	var extra := tv / (base + inc) if base + inc > 0.0 else 1.0
	if extra > 1.001:
		lines.append("Head office and rebirth bonuses: ×%s, so %s a tap." % [_num(extra), Game.money_short(tv)])
	lines.append("Boost ×%d or Frenzy ×%d multiply it (the bigger one), a combo adds up to ×%s." % [
		int(Game.BOOST_MULT), int(Data.FRENZY_MULT), _num(Data.COMBO_MAX_MULT)])
	if tired:
		var rest := tap_excess() / Data.TAP_HEAT_COOL
		lines.append("Tired hands: taps pay %s%% until you rest (about %s)." % [_pct(Data.TAP_TIRED_MULT), BusinessPage.clk(rest)])
	return "\n".join(lines)


func _tap_at(lv: int) -> float:
	## Per tap at another level, from Game.tap_value itself (so it is the number paid).
	var keep := Game.level
	Game.level = lv
	var v := Game.tap_value()
	Game.level = keep
	return v


static func level_gain_text(now: float, after: float) -> String:
	## What the next level adds, one way at every income: "+£176 a tap" (the
	## before and after are in the tooltip). A before -> after line read as
	## no change once income made most of a tap ("£11.3M → £11.3M").
	return "+%s a tap" % Game.money_short(maxf(0.0, after - now))


func _tick_level(tv: float, best: String) -> void:
	var lv := Game.level
	if lv >= Data.MAX_LEVEL:
		_dk_level.set_state("Top level", 1.0, "Max", "off",
			"Level %d is the top level. Each tap pays %s." % [lv, Game.money_short(tv)])
		return
	var cost := Game.level_cost()
	var nv := _tap_at(lv + 1)
	var can := Game.can_level_up()
	var tip := "Level %d costs %s.\nPer tap: %s now, %s at level %d (+%s)." % [lv + 1, Game.money_short(cost),
		Game.money_short(tv), Game.money_short(nv), lv + 1, Game.money_short(nv - tv)]
	if can:
		tip += "\nYou can buy it now."
	else:
		var wait := afford(cost)
		tip += "\nYou have %s: %s to go%s." % [Game.money_short(Game.cash), Game.money_short(cost - Game.cash), (", " + wait) if wait != "" else ""]
	# What the level adds a tap (from Game.tap_value, so it is the number
	# paid; before and after are in the tooltip). Not yet:
	# the line says how much is still to go, so the grey button reads as a
	# goal, not a dead end.
	var sub := level_gain_text(tv, nv) if can else ("%s to go" % Game.money_short(maxf(0.0, cost - Game.cash)))
	_dk_level.set_state(sub,
		Game.level_progress(), Game.money_short(cost), "main" if best == "level" else ("line" if can else "off"), tip)


func _tick_boost(tv: float, best: String) -> void:
	var bm := Game.BOOST_MULT
	var tip := "Every tap pays ×%d for %s: %s a tap instead of %s.\nReady again %s after it ends, or after %s of play if that comes first." % [
		int(bm), _dur(Game.BOOST_LEN_S), Game.money_short(tv * bm), Game.money_short(tv), _span(Game.BOOST_COOLDOWN_S), _span(Game.BOOST_PLAY_S)]
	if Game.boost_active():
		_dk_boost.set_state("Taps ×%d · %s left" % [int(bm), BusinessPage.clk(Game.boost_left())],
			Game.boost_left() / Game.BOOST_LEN_S, "On", "off", tip)
	elif Game.boost_ready():
		_dk_boost.set_state("Taps ×%d for %s" % [int(bm), _dur(Game.BOOST_LEN_S)], 1.0, "Start",
			"main" if best == "boost" else "line", tip)
	else:
		_dk_boost.set_state("Ready in %s" % BusinessPage.clk(Game.boost_cooldown_left()), Game.boost_wait_progress(), "Wait", "off", tip, UI.SUB)


func _tick_auto(tv: float, best: String) -> void:
	var lv := Game.auto_level
	var cost := Game.auto_cost()
	var each := tv * Data.AUTO_TAP_SHARE
	var tip := "Taps for you while you play. Each auto tap is %s a tap: %s." % [share_text(Data.AUTO_TAP_SHARE), Game.money_short(each)]
	if lv > 0:
		tip += "\nNow %s: %s a second." % [auto_rate_text(Game.auto_rate(), true), Game.money_short(each * Game.auto_rate())]
	tip += "\nIt stops %s after your last tap." % _span(Data.AUTO_IDLE_S)
	if cost > 0.0:
		var nr := float(Data.AUTO_LEVELS[lv][1])
		tip += "\nLevel %d: %s (%s a second) for %s." % [lv + 1, auto_rate_text(nr, true), Game.money_short(each * nr), Game.money_short(cost)]
	var can := cost > 0.0 and Game.cash >= cost
	var look := "main" if best == "auto" else ("line" if can else "off")
	if lv == 0:
		_dk_auto.set_state("Taps for you", clampf(Game.cash / cost, 0.0, 1.0) if cost > 0.0 else 0.0,
			"Buy · " + Game.money_short(cost), look, tip)
		return
	var state := "running" if Game.auto_running() else "paused"
	var sub := "Lv %d · %s" % [lv, auto_rate_text(auto_now(), false) if Game.auto_running() else state]
	var prog := float(lv) / float(Data.AUTO_LEVELS.size())
	if cost <= 0.0:
		_dk_auto.set_state(sub, 1.0, "Max", "off", tip)
	else:
		_dk_auto.set_state(sub, prog, "Up · " + Game.money_short(cost), look, tip, UI.TEXT if Game.auto_running() else UI.SUB)


static func _pct(f: float) -> String:
	## 0.042 -> "4.2", 0.5 -> "50", 0.0012 -> "0.12".
	var p := f * 100.0
	if is_equal_approx(p, roundf(p)):
		return "%d" % int(roundf(p))
	return str(snappedf(p, 0.01 if p < 1.0 else 0.1))


static func _num(f: float) -> String:
	return ("%d" % int(f)) if is_equal_approx(f, roundf(f)) else str(snappedf(f, 0.01))


static func _span(s: float) -> String:
	## A wait in words: "an hour", "10 min", "2 min".
	if Kit.desktop:
		return UI.dur(s)   # the one computer style ("1h", "10m")
	if s >= 3600.0 and int(s) % 3600 == 0:
		return "an hour" if int(s) == 3600 else "%d hours" % (int(s) / 3600)
	return _dur(s)


# ---- desktop actions ------------------------------------------------------------

func _on_level_desk() -> void:
	if _dk_waking():
		return
	var lv := Game.level
	var cost := Game.level_cost()
	_on_level_up()
	if Game.level > lv:
		_dk_log.add("level", "Level %d" % Game.level, -cost)
	_tick()


func _on_boost_desk() -> void:
	if _dk_waking():
		return
	if Game.boost_active():
		Kit.toast("Boost is on: %s left" % BusinessPage.clk(Game.boost_left()))
		return
	if not Game.boost_ready():
		Motion.shake(_boost_btn)
		Kit.toast("Boost ready in %s" % BusinessPage.clk(Game.boost_cooldown_left()))
		return
	var was := Game.boost_active()
	_on_boost()
	if Game.boost_active() and not was:
		_dk_log.add("boost", "Boost on: taps ×%d for %s" % [int(Game.BOOST_MULT), _dur(Game.BOOST_LEN_S)])


func _on_auto_desk() -> void:
	## Buys or upgrades in place (no sheet on a computer: the tooltip says it all).
	if _dk_waking():
		return
	var cost := Game.auto_cost()
	if cost <= 0.0:
		Kit.toast("Auto clicker at max")
		return
	if Game.buy_auto():
		Kit.sound("buy")
		Kit.toast("Auto clicker · Level %d · %s" % [Game.auto_level, auto_rate_text(Game.auto_rate(), true)], true)
		_dk_log.add("autobuy", "Auto clicker level %d" % Game.auto_level, -cost)
		Game.flush_changes()
		_tick()
		return
	Motion.shake(_auto_btn)
	var wait := afford(cost)
	Kit.toast("Auto clicker needs %s more%s" % [Game.money_short(cost - Game.cash), (" · " + wait) if wait != "" else ""])


func _on_service_desk() -> void:
	if _dk_waking():
		return
	var cost := Game.service_all_cost()
	var n := Game.service_all()
	if n > 0:
		Kit.toast("Serviced %d compan%s" % [n, "y" if n == 1 else "ies"])
		_dk_log.add("service", "Serviced %d compan%s" % [n, "y" if n == 1 else "ies"], -cost)
		Game.flush_changes()
	else:
		Kit.toast("Not enough cash")
	_refresh()


# ---- desktop: the Recent log -----------------------------------------------------

func _dk_hooks() -> void:
	_card.tapped.connect(func(v: float, crit: bool):
		_dk_known += v
		if crit:
			_dk_log.add("crit", "Big taps ×%d", v, 4000)
		else:
			_dk_log.add("tap", "Taps ×%d", v, 4000))
	Game.auto_tapped.connect(func(n: int, v: float):
		_dk_known += v
		_dk_log.add("auto", "Auto clicker ×%d", v, 60000, n))
	Game.dividends_paid.connect(func(v: float):
		if v >= 0.01:
			_dk_known += v
			_dk_log.add("div", "Dividends paid", v))
	Game.golden_sun.connect(func(): _dk_log.add("sun", "A golden sun is up"))
	Game.expansion_done.connect(func(id: String, stage: int):
		if Game.biz.has(id):
			_dk_log.add("exp", "%s reached stage %d" % [String(Game.biz[id]["name"]), stage]))
	Game.rival_beaten.connect(func(i: int):
		_dk_log.add("rival", "Passed %s" % String(Data.RIVALS[i][0])))
	Game.desk_away_changed.connect(_on_desk_away)
	Game.game_reset.connect(_dk_on_reset)
	_dk_on_reset(false)


func _dk_on_reset(clear_log := true) -> void:
	## Start (and Settings > Reset): Recent forgets the old game, so the
	## rewards it had are never read as "claimed".
	if clear_log and _dk_log != null:
		_dk_log.clear()
	_dk_earned = Game.total_earned
	_dk_keys = {}
	for r in Game.rewards:
		_dk_keys[String(r.get("key", ""))] = [String(r.get("title", "")), float(r.get("amount", 0.0))]


func _on_desk_away(away: bool) -> void:
	if away:
		_dk_log.add("away", "Away from the PC")
		return
	# Back: what the time away paid, once; then the income line starts afresh.
	_dk_back_ms = Time.get_ticks_msec()
	if Game.away_unseen:
		_dk_log.add("back", "Back after %s" % BusinessPage.clk(Game.away_seconds), Game.away_earned)
	_dk_earned = Game.total_earned
	_dk_known = 0.0
	_dk_income_t = 0.0
	_refresh()


func _desk_upkeep(dt: float) -> void:
	## Four times a second, on any section: rewards that arrived or were
	## claimed, buffs that started, and a line of income each minute of play.
	if _dk_log == null:
		return
	var now_keys := {}
	var arrived := false
	var waiting := 0       # what Earn's To claim lists (the calendar gift has its own panel)
	var last_title := ""
	for r in Game.rewards:
		var k := String(r.get("key", ""))
		now_keys[k] = [String(r.get("title", "")), float(r.get("amount", 0.0))]
		if not k.begins_with("cal:"):
			waiting += 1
			last_title = String(r.get("title", ""))
		if not _dk_keys.has(k):
			arrived = true
	var gone := false
	for k in _dk_keys.keys():
		if not now_keys.has(k):
			var it: Array = _dk_keys[k]
			_dk_known += float(it[1])
			_dk_log.add("claim", "Claimed: " + String(it[0]), float(it[1]), -1, 1, "Claimed %d rewards")
			gone = true
	if arrived or gone:
		# One running line for what waits, not a new line each time: news
		# moves it to the top, a claim only lowers its count.
		var fmt := ("To claim: " + last_title) if waiting == 1 else "%d rewards to claim"
		_dk_log.running("new", fmt, waiting, arrived)
	_dk_keys = now_keys
	if Game.frenzy_active() and not _dk_frenzy:
		_dk_log.add("frenzy", "Frenzy: taps ×%d for %s" % [int(Data.FRENZY_MULT), _dur(Data.FRENZY_S)])
	if Game.rush_active() and not _dk_rush:
		_dk_log.add("rush", "Rush: " + GoalsPage.rush_text())
	_dk_frenzy = Game.frenzy_active()
	_dk_rush = Game.rush_active()
	if Game.desk_away():
		return
	_dk_income_t += dt
	if _dk_income_t >= DESK_INCOME_S:
		_dk_income_t = 0.0
		# What total_earned grew by that has no line of its own: company
		# income, Rush, interest. The number paid, not an estimate.
		var inc := Game.total_earned - _dk_earned - _dk_known
		_dk_earned = Game.total_earned
		_dk_known = 0.0
		if inc >= 0.01:
			_dk_log.add("inc", "Income, last minute", inc, -1, 1, "Income, last %dm" if Kit.desktop else "Income, last %d min")
	if not is_visible_in_tree():
		return
	_dk_log.render()


class EarnClaims extends ClaimList:
	## Earn's "To claim" on a computer: the calendar gift has its own panel.
	func _mine() -> Array:
		var out: Array = []
		for r in super():
			if not String(r.get("key", "")).begins_with("cal:"):
				out.append(r)
		return out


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
