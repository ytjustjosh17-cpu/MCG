class_name EarnPage
extends Control
## Earn tab, tower first: cash, the big tower to tap, and an action strip
## under it (Level up, Boost, Auto). The tower card is pure art: only small
## chips sit on it, never buttons or captions.
## Landscape (1.2): side by side. Cash, level and the three actions (as a
## column of rows) on the left; the tower fills the height on the right.
## The same nodes are moved, never rebuilt, so a combo survives a turn.

signal push_page(page: Control)

const NAV_SPACE := 92.0
const STRIP_H := 72.0
const LAND_COL := 340.0     # landscape: width of the cash and actions column
const LAND_ROW_H := 56.0    # landscape: each action is one row of the strip

var _worth: CountLabel
var _rate: Label
var _level_pill: Label
var _lv_track: ColorRect
var _lv_fill: ColorRect
var _pill: Panel
var _tasks: IconButton
var _card: TowerCard
var _chips: VBoxContainer
var _per_tap: Label
var _buff_row: HBoxContainer
var _frenzy: Label
var _rush: Label
var _hint: Control
var _strip: Panel
var _service: Button
var _spend: IconButton
var _away: Panel
var _away_box: VBoxContainer
var _away_body: Label
var _away_btn: Button
var _away_title: Label
var _away_was := false
var _dirty := false   # Game.changed fires ~10 times a second; redraw at 4 Hz
var _level_btn: IconButton
var _boost_btn: IconButton
var _auto_btn: IconButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_tasks = IconButton.new("list", 48.0)
	_tasks.fill = UI.RAISED   # a live control, not a dim disc
	_tasks.tooltip_text = "Goals"
	_tasks.pressed.connect(_show_tasks)
	add_child(_tasks)

	# Level: "Lv 6" and a thin bar towards the next level (no coloured pips).
	_pill = UI.panel(UI.PANEL, 24)
	add_child(_pill)
	_level_pill = UI.label("", 15, UI.TEXT, true)
	_level_pill.position = Vector2(0, 7)
	_level_pill.size = Vector2(112, 22)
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
	_worth.fit_width = 358.0
	_worth.add_theme_font_size_override("font_size", 44)
	_worth.add_theme_font_override("font", UI.DISPLAY)
	_worth.add_theme_color_override("font_color", UI.TEXT)
	_worth.set_value(Game.cash, true)
	add_child(_worth)
	_rate = UI.label("", 15, UI.SUB)
	add_child(_rate)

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
	_spend = IconButton.new("coins", 48.0)
	_spend.name = "SpendSmart"
	_spend.fill = UI.RAISED
	_spend.tooltip_text = "Spend smart"
	_spend.pressed.connect(_on_spend)
	add_child(_spend)

	# 1.3: "While you were away": a card at the top of Earn, never a pop-up.
	_away = UI.panel(UI.PANEL, 16)
	_away.name = "AwayCard"
	_away.visible = false
	add_child(_away)
	# A slim banner (the tower keeps its height): what happened on the left,
	# one pill on the right that claims everything waiting.
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 0)
	_away.add_child(av)
	_away_box = av
	_away_title = UI.label("", 15, UI.TEXT, true)
	_away_title.clip_text = true
	_away_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	av.add_child(_away_title)
	_away_body = UI.label("", 13, UI.SUB)
	_away_body.clip_text = true
	_away_body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	av.add_child(_away_body)
	_away_btn = UI.pill("", UI.TEXT, UI.INK, 15, 16)
	_away_btn.custom_minimum_size = Vector2(0, 44)
	_away_btn.pressed.connect(_on_away)
	Kit.press_fx(_away_btn)
	_away.add_child(_away_btn)

	# The action strip: a solid panel under the art, three equal tiles.
	_strip = UI.panel(UI.PANEL, 16)
	add_child(_strip)
	_level_btn = _action("level", "Level up", _on_level_up)
	_boost_btn = _action("bolt", "Boost", _on_boost)
	_auto_btn = _action("cpu", "Auto", _on_auto)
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


func _layout() -> void:
	if Kit.landscape:
		_layout_land()
		return
	var w := size.x
	var h := size.y
	_refit_cash(358.0)
	_tasks.position = Vector2(16, 4)
	_tasks.size = Vector2(48, 48)
	_pill.size = Vector2(112, 48)
	_pill.position = Vector2(w - 16 - 112, 4)
	_lv_track.position = Vector2(16, 34)
	_worth.position = Vector2(20, 58)
	_rate.position = Vector2(22, 112)
	_spend.position = Vector2(72, 4)
	_spend.size = Vector2(48, 48)
	_place_service(Vector2(128, 4), _pill.position.x - 8.0 - 128.0)
	var top := 148.0
	if _away.visible:
		_away.position = Vector2(16, top)
		_place_away(w - 32)
		top += _away.size.y + 10.0
	var strip_y := maxf(top + 260.0 + 12.0, h - NAV_SPACE - STRIP_H)
	_strip.position = Vector2(16, strip_y)
	_strip.size = Vector2(w - 32, STRIP_H)
	_card.position = Vector2(16, top)
	_card.size = Vector2(w - 32, strip_y - 12.0 - top)
	var tw := (_strip.size.x - 16.0) / 3.0
	for i in 3:
		var b: IconButton = [_level_btn, _boost_btn, _auto_btn][i]
		b.position = Vector2(8.0 + tw * i, 8.0)
		b.size = Vector2(tw, STRIP_H - 16.0)
	_refresh()


func _layout_land() -> void:
	## 844 x 390 minus the rail: the column on the left, the tower on the right.
	var w := size.x
	var h := size.y
	var col := minf(LAND_COL, w * 0.45)
	_refit_cash(col - 8.0)
	_tasks.position = Vector2(4, 8)
	_tasks.size = Vector2(48, 48)
	_pill.size = Vector2(112, 48)
	_pill.position = Vector2(col - 112.0, 8)
	_lv_track.position = Vector2(16, 34)
	_worth.position = Vector2(8, 62)
	_rate.position = Vector2(10, 116)
	_spend.position = Vector2(60, 8)
	_spend.size = Vector2(48, 48)
	_place_service(Vector2(116, 8), _pill.position.x - 8.0 - 116.0)
	# The three actions stacked as rows at the foot of the column.
	var strip_h := LAND_ROW_H * 3.0 + 16.0
	var ytop := 148.0
	if _away.visible:
		# The banner fills the gap under the cash, so the tower keeps its height.
		_away.position = Vector2(0, 144)
		_place_away(col)
		ytop = _away.position.y + _away.size.y + 8.0
	# With the banner up the rows get a little shorter, so all three still fit.
	var row_h := clampf((h - 16.0 - ytop - 16.0) / 3.0, 44.0, LAND_ROW_H)
	strip_h = row_h * 3.0 + 16.0
	_strip.position = Vector2(0, maxf(ytop, h - 16.0 - strip_h))
	_strip.size = Vector2(col, strip_h)
	for i in 3:
		var b: IconButton = [_level_btn, _boost_btn, _auto_btn][i]
		b.position = Vector2(8.0, 8.0 + row_h * i)
		b.size = Vector2(col - 16.0, row_h)
	var cx := col + 16.0
	var ctop := 8.0
	_card.position = Vector2(cx, ctop)
	_card.size = Vector2(maxf(160.0, w - cx - 16.0), h - ctop - 16.0)
	_refresh()


func _refresh() -> void:
	if _worth == null or not is_visible_in_tree():
		return   # nothing to update while another tab is showing
	_dirty = false
	_worth.set_value(Game.cash)
	var parts: Array = []
	if Game.income_per_hour > 0.0:
		parts.append("+%s /h" % Game.money_short(Game.income_per_hour))
	parts.append("%s worth" % Game.money_short(Game.net_worth()))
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
	_tasks.set_state(UI.TEXT, -1.0, Game.unclaimed("goal") + Game.unclaimed("streak") > 0)   # a dot only when a reward waits
	var worn: Array = Game.needs_service()
	_service.visible = not worn.is_empty()
	if _service.visible:
		var full := "Service · %s" % Game.money_short(Game.service_all_cost())
		var fw := _service.get_theme_font("font").get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, _service.get_theme_font_size("font_size")).x
		_service.text = full if fw + 30.0 <= _service.size.x else "Service"
	_spend.visible = not Game.biz.is_empty()
	_refresh_away()
	_tick()


func _place_away(width: float) -> void:
	## The slim banner: 64 high, text on the left, the claim pill on the right.
	var h := 64.0
	_away.size = Vector2(width, h)
	var f: Font = _away_btn.get_theme_font("font")
	var fs := _away_btn.get_theme_font_size("font_size")
	var bw := clampf(f.get_string_size(_away_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 36.0, 96.0, width * 0.55)
	_away_btn.size = Vector2(bw, 44)
	_away_btn.position = Vector2(width - 10.0 - bw, (h - 44.0) * 0.5)
	_away_box.position = Vector2(16, 11)
	_away_box.size = Vector2(maxf(40.0, width - 16.0 - bw - 22.0), h - 22.0)


func _refresh_away() -> void:
	var show := Game.away_unseen and Game.away_earned >= 1.0
	if show:
		var a: Dictionary = Game.away_summary()
		_away_title.text = "Away %s" % Game.clock(float(a["seconds"]))
		var line := "Earned %s" % Game.money_short(float(a["earned"]))
		if int(a["jobs"]) > 0:
			line += " · %d job%s done" % [int(a["jobs"]), "" if int(a["jobs"]) == 1 else "s"]
		_away_body.text = line
		var reward := float(a["rewards"])
		if int(a["count"]) > 0:
			_away_btn.text = ("Claim %s" % Game.money_short(reward)) if reward > 0.0 else "Claim all"
		else:
			_away_btn.text = "Got it"
		# The daily gift is in Claim all, so its own card doesn't pop up too.
		Game.streak_unseen = []
	if show != _away_was:
		_away_was = show
		_away.visible = show
		_layout()


func _on_away() -> void:
	Kit.tick()
	var from := _away_btn.get_global_rect().get_center()
	Game.away_unseen = false
	var got := Game.claim_all()
	if got > 0.0:
		Kit.haptic("success")
		Kit.fly_money(from, got)
	Game.flush_changes()
	_refresh()


func _on_spend() -> void:
	Kit.tick()
	if Game.cash < 1.0:
		Kit.toast("No cash to spend yet")
		return
	var acts: Array = []
	for f in [[0.25, "Spend a quarter"], [0.5, "Spend half"], [1.0, "Spend it all"]]:
		var frac: float = f[0]
		acts.append({"text": "%s · %s" % [String(f[1]), Game.money_short(Game.cash * frac)], "style": "secondary", "call": func(): _do_spend(frac)})
	acts.append({"text": "Close", "style": "plain"})
	Kit.sheet("Spend smart", "Buys the company upgrades that pay back fastest. The rest of your cash stays.", acts)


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
	## The Service pill sits on the top row, between Goals and the level pill.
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


func _tick() -> void:
	if _boost_btn == null or not is_visible_in_tree():
		return
	var tired := Game.tap_tired()
	_per_tap.text = Game.money_short(Game.tap_value() * _tap_mult() * (Data.TAP_TIRED_MULT if tired else 1.0)) + " /tap"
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
	if Kit.landscape and not maxed and not can:
		var wait := Game.eta(Game.level_cost())
		if wait != "":
			lv_val += " · " + wait   # the wide landscape rows have room for when
	_level_btn.set_state(UI.TEXT if can or maxed else UI.SUB, 1.0 if maxed else Game.level_progress(), false,
		lv_val, UI.RED if best == "level" else UI.TEXT)
	if Game.boost_active():
		_boost_btn.set_state(UI.TEXT, Game.boost_left() / Game.BOOST_LEN_S, false, Game.clock(Game.boost_left()))
	elif Game.boost_ready():
		_boost_btn.set_state(UI.TEXT, 1.0, false, "×3 taps" if not Kit.landscape else "×3 taps · %d s" % int(Game.BOOST_LEN_S), UI.RED if best == "boost" else UI.TEXT)
	else:
		_boost_btn.set_state(UI.SUB, 1.0 - Game.boost_cooldown_left() / Game.BOOST_COOLDOWN_S, false, Game.clock(Game.boost_cooldown_left()))
	# Auto clicker: the ring fills towards the next auto tap.
	if Game.auto_level == 0:
		_auto_btn.set_state(UI.TEXT if Game.cash >= Game.auto_cost() else UI.SUB, 1.0 if best == "auto" else -1.0, false,
			Game.money_short(Game.auto_cost()), UI.RED)
	elif Game.auto_running():
		_auto_btn.set_state(UI.TEXT, clampf(Game._auto_acc / Game.auto_interval(), 0.0, 1.0), false, "%s s" % str(Game.auto_interval()))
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
		Kit.toast("Lv %d · %s /tap" % [Game.level, Game.money_short(Game.tap_value())], true)
		Game.flush_changes()
	elif Game.level < Data.MAX_LEVEL:
		Motion.shake(_level_btn)
		var wait := Game.eta(Game.level_cost())
		Kit.toast("Lv up needs %s more%s" % [Game.money_short(Game.level_cost() - Game.cash), (" · " + wait) if wait != "" else ""])


func _on_auto() -> void:
	Kit.tick()
	var lv := Game.auto_level
	var maxed := Game.auto_cost() <= 0.0
	var body := "Taps for you while you play (half a tap each). Pauses after 2 min without a touch."
	if lv > 0:
		body += "\nNow: level %d, a tap every %s s." % [lv, str(Game.auto_interval())]
	var actions: Array = []
	if not maxed:
		var nxt: Array = Data.AUTO_LEVELS[lv]
		body += "\nNext: a tap every %s s." % str(nxt[1])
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
