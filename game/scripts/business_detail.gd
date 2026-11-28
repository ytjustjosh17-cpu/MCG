class_name BusinessDetail
extends Page
## One company: units, expansion with a real-time timer, and its income.

var id := ""
var _scene: Art.Scene
var _stage_l: Label
var _stage_bar: ProgressBar
var _income: CountLabel
var _units_title: Label
var _units_value: Label
var _slots: GridContainer
var _buy: Button
var _mult_seg: Segmented
const MULTS := [1, 10, 100, 0]   # 0 = Max
var _mult := 1
var _unit_note: Label
var _exp_title: Label
var _exp_body: Label
var _exp_bar: ProgressBar
var _exp_btn: Button
var _exp_eta: Label
var _boost_note: Label
var _hold: Timer
var _held := 0
var _buy_row: HBoxContainer
var _mgr: Row
var _syn_rows := {}
var _up_card: Control
var _up_title: Label
var _up_dots: UpDots
var _up_line: Label
var _up_name: Label
var _up_change: Label
var _up_btn: Button
var _up_note: Label


func _init(biz_id := "") -> void:
	id = biz_id
	super(Game.biz[id]["name"] if Game.biz.has(id) else "Company", true)


func build() -> void:
	var b := Data.business(id)
	_scene = Art.Scene.new(b["kind"], 16.0)
	_scene.seed_id = id
	_scene.custom_minimum_size = Vector2(0, 180)
	body.add_child(_scene)
	# One stats row: income on the left, the stage and its bar on the right.
	var row := HBoxContainer.new()
	body.add_child(row)
	row.add_theme_constant_override("separation", 6)
	_income = CountLabel.new(Game.money_short)
	_income.add_theme_font_size_override("font_size", 28)
	_income.add_theme_font_override("font", UI.DISPLAY)
	_income.add_theme_color_override("font_color", UI.TEXT)
	row.add_child(_income)
	var ph := UI.label("/h", 15, UI.SUB)
	ph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ph)
	_badge = CompanyBadge.new(24.0)
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_badge)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sv.custom_minimum_size = Vector2(112, 0)
	row.add_child(sv)
	_stage_l = UI.label("", 13, UI.SUB)
	_stage_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sv.add_child(_stage_l)
	_stage_bar = ProgressBar.new()
	_stage_bar.show_percentage = false
	_stage_bar.max_value = Data.MAX_STAGE
	_stage_bar.custom_minimum_size = Vector2(0, 6)
	_stage_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_bar.add_theme_stylebox_override("background", UI.box(UI.TRACK, 3))
	_stage_bar.add_theme_stylebox_override("fill", UI.box(UI.TEXT, 3))
	sv.add_child(_stage_bar)
	_boost_note = UI.label("", 13, UI.SUB)
	body.add_child(_boost_note)

	# Units.
	var uc := card()
	var up := padded(uc, 16, 10)
	var uh := HBoxContainer.new()
	up.add_child(uh)
	_units_title = UI.label(String(b["units"]).capitalize(), 17, UI.TEXT, true)
	_units_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uh.add_child(_units_title)
	_units_value = UI.label("", 17)
	uh.add_child(_units_value)
	_slots = GridContainer.new()
	_slots.columns = 10
	_slots.add_theme_constant_override("h_separation", 4)
	_slots.add_theme_constant_override("v_separation", 4)
	up.add_child(_slots)
	for i in range(Data.MAX_STAGE * Data.UNITS_PER_STAGE):
		var sq := ColorRect.new()
		sq.custom_minimum_size = Vector2(22, 8)
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_slots.add_child(sq)
	_unit_note = UI.label("", 13, UI.SUB)
	up.add_child(_unit_note)
	# How many to buy at once: 1, 10, 100 or as many as you can afford.
	_mult_seg = Segmented.new(["×1", "×10", "×100", "Max"])
	# Starts on ×1 every time, so a big Max from another company can't carry over.
	_mult_seg.select(0)
	_mult_seg.changed.connect(func(i: int):
		_mult = MULTS[i]
		refresh())
	up.add_child(_mult_seg)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 8)
	up.add_child(bh)
	_buy_row = bh
	_buy = button("+1", true, _on_buy)
	_buy.custom_minimum_size.y = UI.BTN_PRIMARY_H
	# Hold to keep buying, getting quicker the longer you hold.
	_hold = Timer.new()
	_hold.one_shot = true
	_hold.timeout.connect(_on_hold)
	add_child(_hold)
	_buy.button_down.connect(func():
		_held = 0
		# Holding keeps buying, but only on ×1, and only after a clear hold.
		if _mult == 1:
			_hold.start(0.7))
	_buy.button_up.connect(func(): _hold.stop())
	bh.add_child(_buy)
	_build_v13(up)

	# Expansion.
	var ec := card()
	var ep := padded(ec, 16, 10)
	_exp_title = UI.label("", 17, UI.TEXT, true)
	ep.add_child(_exp_title)
	_exp_body = UI.label("", 15, UI.SUB)
	_exp_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ep.add_child(_exp_body)
	_exp_bar = ProgressBar.new()
	_exp_bar.show_percentage = false
	_exp_bar.custom_minimum_size = Vector2(0, 6)
	_exp_bar.add_theme_stylebox_override("background", UI.box(UI.TRACK, 3))
	_exp_bar.add_theme_stylebox_override("fill", UI.box(UI.TEXT, 3))
	ep.add_child(_exp_bar)
	_exp_btn = button("Expand", false, _on_expand)
	ep.add_child(_exp_btn)
	_exp_eta = UI.label("", 13, UI.SUB)
	_exp_eta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ep.add_child(_exp_eta)

	# Upgrade path: one "next upgrade" card (five named steps per company).
	_up_card = card()
	var upp := padded(_up_card, 16, 8)
	var uth := HBoxContainer.new()
	uth.add_theme_constant_override("separation", 8)
	upp.add_child(uth)
	_up_title = UI.label("", 17, UI.TEXT, true)
	_up_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_up_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	uth.add_child(_up_title)
	_up_dots = UpDots.new()
	_up_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	uth.add_child(_up_dots)
	_up_name = UI.label("", 15, UI.TEXT, true)
	_up_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	upp.add_child(_up_name)
	_up_line = UI.label("", 13, UI.SUB)
	_up_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	upp.add_child(_up_line)
	_up_change = UI.label("", 15, UI.SUB)
	upp.add_child(_up_change)
	_up_btn = button("Upgrade", false, _on_upgrade)
	upp.add_child(_up_btn)
	_up_note = UI.label("", 13, UI.SUB)
	_up_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	upp.add_child(_up_note)

	# Manager: expands for you when full, for a cut of the income.
	var mc := card()
	_mgr = Row.new("profile")
	_mgr.pressed.connect(_on_hire)
	mc.add_child(_mgr)

	# Synergies: another company you own can boost this one.
	var syns := Game.synergies_for(id)
	if not syns.is_empty():
		section("Partners")
		var hint := UI.label("Pay once. Another company you own lifts this one.", 13, UI.SUB)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(hint)
		var sc := card()
		for i in range(syns.size()):
			if i > 0:
				separator(sc, 50)
			var sy: Array = syns[i]
			var r := Row.new("", String(Data.business(sy[2])["kind"]), false)   # the partner company's picture
			(r.lead as Art.Scene).muted = true
			(r.lead as Art.Scene).seed_id = String(sy[2])
			var sid: String = sy[0]
			r.pressed.connect(func(): _on_synergy(sid, r))
			sc.add_child(r)
			_syn_rows[sid] = r
	# Sell the whole company: a quiet text button at the very bottom (still
	# easy to find; it asks first).
	var sell := UI.text_btn("Sell company")
	sell.pressed.connect(_on_sell)
	Kit.press_fx(sell)
	body.add_child(sell)
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	t.timeout.connect(func():
		if is_visible_in_tree():
			refresh())
	add_child(t)


func refresh() -> void:
	if _stage_l == null or not Game.biz.has(id):
		return
	_refresh_v13()
	var b := Data.business(id)
	var s: Dictionary = Game.biz[id]
	var stage := int(s["stage"])
	var units := int(s["units"])
	var cap := Game.capacity(id)
	_stage_l.text = "Stage %d of %d" % [stage, Data.MAX_STAGE]
	_badge.set_stage(stage)
	if _badge.visible:
		_stage_l.text = "%s · stage %d of %d" % [CompanyBadge.NAMES[_badge.tier], stage, Data.MAX_STAGE]
	_stage_bar.value = stage
	_scene.lit = 1 + stage / 4
	_income.set_value(Game.biz_income(id))
	var notes: Array = []
	if Game.merger_mult(id) > 1.0:
		notes.append("Merger ×%.1f" % Game.merger_mult(id))
	if Game.ibost_active():
		notes.append("×2 on")
	_boost_note.text = " · ".join(notes)
	_boost_note.visible = not notes.is_empty()
	for i in range(_slots.get_child_count()):
		var sq: ColorRect = _slots.get_child(i)
		sq.visible = i < cap
		sq.color = UI.TEXT if i < units else UI.TRACK   # red stays for the sun
	var per_unit := Game.biz_income(id) / float(maxi(1, units))
	var nm := Game.next_milestone(id)
	var mile_txt := "" if nm.is_empty() else "×%s at %d" % [str(nm[1]), int(nm[0])]
	_refresh_synergies()
	var cut := int(round(Game.manager_cut() * 100.0))
	# A fully expanded company has nothing left for a manager to do.
	_mgr.get_parent().get_parent().visible = stage < Data.MAX_STAGE
	if Game.has_manager(id):
		_mgr.set_texts("Manager", ("Auto-expands · takes %d%%" % cut) if Game.manager_on(id) else "Switched off", "On" if Game.manager_on(id) else "Off")
		if not _mgr.has_meta("hired"):
			_mgr.set_meta("hired", true)
			_mgr.set_lead(Icon.new("check", UI.TEXT, 22.0))
	else:
		var mc := Game.manager_cost(id)
		# What the cut costs here, until fully expanded (then it's free).
		var inc_now := Game.biz_income(id)
		var sub := "Auto-expands · takes %d%%" % cut
		if cut > 0 and inc_now > 0.0:
			# Just the change: the title says what it is, the sheet says what it does.
			sub = BusinessPage.change_text(inc_now, inc_now * (1.0 - float(cut) / 100.0), " /h", false) + " · auto-expands"
			if sub.length() > 30:
				sub = BusinessPage.change_text(inc_now, inc_now * (1.0 - float(cut) / 100.0), " /h", false)
		_mgr.set_texts("Hire a manager", sub, Game.money_short(mc))
		_mgr.value_l.add_theme_color_override("font_color", UI.TEXT)
	if units >= cap:
		_units_value.text = "%d / %d · Full" % [units, cap]
		_buy_row.visible = false
		_mult_seg.visible = false
		_unit_note.visible = mile_txt != ""
		_unit_note.text = "Next: income " + mile_txt
	else:
		var p := Game.unit_price(id)
		_units_value.text = "%d / %d" % [units, cap]
		_buy_row.visible = true
		_mult_seg.visible = true
		_unit_note.visible = true
		var n := _buy_n()
		var shown := maxi(n, 1)
		# What this buy does to the company's income (milestones included).
		var inc_before := Game.biz_income(id)
		if inc_before > 0.0:
			_unit_note.text = BusinessPage.change_text(inc_before, BusinessPage.unit_gain(id, shown)) + ("" if mile_txt == "" else " · " + mile_txt)
		else:
			_unit_note.text = "+%s /h each" % Game.money_short(per_unit) + ("" if mile_txt == "" else " · " + mile_txt)
		var cost := Game.bulk_cost(id, shown)
		_buy.text = "+%d · %s" % [shown, Game.money_short(cost)]
		Page.set_enabled(_buy, n > 0 and Game.cash >= cost)
	_refresh_upgrade()
	if stage >= Data.MAX_STAGE:
		_exp_title.text = "Fully expanded"
		_exp_body.visible = false
		_exp_bar.visible = false
		_exp_btn.visible = false
		_exp_eta.visible = false
	elif Game.expanding(id):
		var total := Game.expansion_seconds(id)
		var left := Game.expansion_left(id)
		_exp_title.text = "Expanding to Stage %d" % (stage + 1)
		_exp_body.visible = true
		_exp_body.text = Game.clock(left)
		_exp_bar.visible = true
		_exp_bar.max_value = total
		_exp_bar.value = total - left
		_exp_btn.visible = false
		_exp_eta.visible = false
	else:
		_exp_title.text = "Expand to Stage %d" % (stage + 1)
		_exp_body.visible = true
		# What it is worth: the stage lift on today's income, and with the new
		# units filled too, so the price can be judged against the gain.
		var inc := Game.biz_income(id)
		var mult := float(b["stage_mult"])
		var now_gain := inc * (mult - 1.0)
		var full_gain := (inc / float(maxi(units, 1)) * float(cap + Data.UNITS_PER_STAGE) * mult - inc) if units > 0 else 0.0
		_exp_body.text = "+%s /h now · +%s /h when full" % [Game.money_short(now_gain), Game.money_short(full_gain)]
		_exp_bar.visible = false
		_exp_btn.visible = true
		var cost := Game.expansion_cost(id)
		_exp_btn.text = "Expand · " + Game.money_short(cost)
		var eta := "Builds in " + _span(Game.expansion_seconds(id))
		var wait := Game.eta(cost)
		if wait != "" and not Game.can_expand(id) and Game.cash < cost:
			eta += " · afford in " + wait
		_exp_eta.text = eta
		_exp_eta.visible = true
		# The main action while units are full; a second action while +1 shows.
		var main_btn := units >= cap
		_exp_btn.custom_minimum_size.y = UI.BTN_PRIMARY_H if main_btn else UI.BTN_H
		Page.set_enabled(_exp_btn, Game.can_expand(id), main_btn)


func _refresh_upgrade() -> void:
	## The next named step: what it does to income, its price, or when it opens.
	var steps := Data.biz_ups(id).size()
	var lvl := Game.biz_up_level(id)
	_up_dots.set_level(lvl, steps)
	var nx: Dictionary = Game.biz_up_next(id)
	if nx.is_empty():
		_up_title.text = "All %d upgrades" % steps
		_up_name.visible = false
		_up_line.visible = false
		_up_change.visible = false
		_up_btn.visible = false
		_up_note.visible = false
		return
	_up_title.text = "Upgrade %d of %d" % [int(nx["index"]) + 1, steps]
	_up_name.visible = true
	_up_name.text = String(nx["name"])
	_up_line.visible = String(nx["line"]) != ""
	_up_line.text = String(nx["line"])
	var inc := Game.biz_income(id)
	_up_change.visible = inc > 0.0
	_up_change.text = BusinessPage.change_text(inc, Game.biz_income_after_up(id))
	var cost := float(nx["cost"])
	_up_btn.visible = true
	_up_btn.text = "Upgrade · " + Game.money_short(cost)
	var ready := bool(nx["ready"])
	_up_note.visible = true
	if not ready:
		_up_note.text = "Opens at stage %d" % int(nx["need_stage"])
	else:
		var wait := Game.eta(cost)
		_up_note.text = ("Afford in " + wait) if Game.cash < cost and wait != "" else "Lasts for good"
	Page.set_enabled(_up_btn, ready and Game.cash >= cost, false)


func _on_upgrade() -> void:
	var nx: Dictionary = Game.biz_up_next(id)
	if nx.is_empty():
		return
	if not bool(nx["ready"]):
		Kit.toast("Opens at stage %d" % int(nx["need_stage"]))
		return
	if Game.buy_biz_up(id):
		Kit.haptic("success")
		Motion.pop(_up_title, 1.06)
		Kit.toast("%s · upgrade %d of %d" % [String(nx["name"]), Game.biz_up_level(id), Data.biz_ups(id).size()], true)
		Game.flush_changes()
	else:
		Kit.haptic("error")
		Motion.shake(_up_btn)
		Kit.toast("Need %s more" % Game.money_short(float(nx["cost"]) - Game.cash))


static func _span(sec: float) -> String:
	## Short length of time: "4 h", "45 min", "2 h 30 min".
	var m := int(round(sec / 60.0))
	if m < 60:
		return "%d min" % m
	if m % 60 == 0:
		return "%d h" % (m / 60)
	return "%d h %d min" % [m / 60, m % 60]


func _manager_text() -> String:
	var cut := int(round(Game.manager_cut() * 100.0))
	var t := "Starts expansions for you, even while away. You still buy units."
	t += ("\nTakes %d%% of this company's income until fully expanded." % cut) if cut > 0 else "\nWorks for free (Loyal staff)."
	return t


func _on_sell() -> void:
	Kit.tick()
	if Game.expanding(id):
		Kit.toast("Wait for the expansion to finish")
		return
	var p := Game.sell_price(id)
	Kit.sheet("Sell %s?" % String(Game.biz[id]["name"]), "You get %s (half its value). Units, stage and manager go." % Game.money_short(p), [
		{"text": "Not now", "style": "plain"},
		{"text": "Sell · " + Game.money_short(p), "style": "secondary", "call": func():
			var got := Game.sell_business(id)
			if got > 0.0:
				Kit.haptic("success")
				Kit.toast("Sold · +" + Game.money_short(got), true)
				Game.flush_changes()
				pop_page.emit()},
	])


func _on_hire() -> void:
	Kit.tick()
	if Game.has_manager(id):
		var on := Game.manager_on(id)
		Kit.sheet("Manager", _manager_text() + ("" if on else "\nNow switched off."), [
			{"text": "Switch off" if on else "Switch on", "style": "primary", "call": func():
				Game.set_manager_on(id, not on)
				Kit.toast("Manager " + ("off" if on else "on"))
				Game.flush_changes()
				refresh()},
			{"text": "Close", "style": "plain"},
		])
		return
	var mc := Game.manager_cost(id)
	Kit.sheet("Hire a manager?", _manager_text(), [
		{"text": "Hire · " + Game.money_short(mc), "style": "primary", "call": _hire_now},
		{"text": "Not now", "style": "plain"},
	])


func _hire_now() -> void:
	if Game.hire_manager(id):
		Kit.haptic("success")
		Kit.toast("Manager hired", true)
		Game.flush_changes()
	else:
		Kit.toast("Need %s more" % Game.money_short(Game.manager_cost(id) - Game.cash))
		Motion.shake(_mgr)


func _refresh_synergies() -> void:
	for sid in _syn_rows.keys():
		var sy := Data.synergy(sid)
		var r: Row = _syn_rows[sid]
		var src_name: String = Game.biz[sy[2]]["name"] if Game.owns(sy[2]) else String(Data.business(sy[2])["name"])
		var pct := "+%d%% income" % int(round((float(sy[5]) - 1.0) * 100.0))
		var price := Game.money_short(float(sy[6]))
		if Game.synergies.has(sid):
			r.set_texts(sy[1], pct)
			BusinessPage.plain_value(r, "Owned")
		elif not Game.synergy_ready(sid):
			r.set_texts(sy[1], "Needs %s at stage %d" % [src_name, int(sy[3])])
			BusinessPage.plain_value(r, price)
		else:
			r.set_texts(sy[1], pct)
			BusinessPage.price_pill(r, price, Game.cash >= float(sy[6]))


func _on_synergy(sid: String, r: Row) -> void:
	## Tapping opens a short confirm, so a scroll that lands on a row can't spend.
	Kit.tick()
	if Game.synergies.has(sid):
		return
	var sy := Data.synergy(sid)
	var src_name: String = Game.biz[sy[2]]["name"] if Game.owns(sy[2]) else String(Data.business(sy[2])["name"])
	var pct := int(round((float(sy[5]) - 1.0) * 100.0))
	if not Game.synergy_ready(sid):
		Kit.sheet(sy[1], "Get %s to stage %d first. Then this lifts %s by %d%%." % [src_name, int(sy[3]), Game.biz[id]["name"], pct], [{"text": "OK", "style": "plain"}])
		return
	var cost := float(sy[6])
	var can := Game.cash >= cost
	Kit.sheet(sy[1], "%s income +%d%%, for good." % [Game.biz[id]["name"], pct], [
		{"text": ("Buy · " + Game.money_short(cost)) if can else "Need %s more" % Game.money_short(cost - Game.cash), "style": "primary", "disabled": not can, "call": func():
			if Game.buy_synergy(sid):
				Kit.haptic("success")
				Motion.pop(r, 1.04)
				Kit.toast("%s income +%d%%" % [Game.biz[id]["name"], pct], true)
				Game.flush_changes()},
		{"text": "Close", "style": "plain"},
	])


func _milestone_check(before: float) -> void:
	## A milestone just reached: a burst, a sound and a short note.
	if Game.milestone_mult(id) <= before + 0.0001:
		return
	var b := Data.business(id)
	Kit.sound("fanfare")
	Kit.haptic("success")
	Kit.toast("%d %s! Income ×%s" % [int(Game.biz[id]["units"]), b.get("units", "units"), str(snappedf(Game.milestone_mult(id) / before, 0.01))], true)
	if not Motion.reduced():
		add_child(Confetti.new(_units_value.global_position - global_position + Vector2(20, 0), 50))


func _buy_n() -> int:
	## Units the buy button gets right now, for the chosen ×1/×10/×100/Max.
	return Game.bulk_count(id, _mult)


func _on_hold() -> void:
	if not _buy.is_pressed() or Kit.dragged:
		return
	var hm0 := Game.milestone_mult(id)
	if Game.buy_units(id, _buy_n()) > 0:
		_milestone_check(hm0)
		_held += 1
		Kit.haptic("selection")
		Motion.pop(_units_value, 1.08)
		Game.flush_changes()
		_hold.start(maxf(0.06, 0.18 - 0.012 * _held))


func _on_buy() -> void:
	if _held > 0:
		_held = 0  # the hold already bought; releasing shouldn't buy one more
		return
	var want := _buy_n()
	var m0 := Game.milestone_mult(id)
	var got := Game.buy_units(id, want)
	if got > 0:
		_milestone_check(m0)
		Kit.haptic("light" if got == 1 else "success")
		Motion.pop(_units_value, 1.15)
		if got > 1:
			Kit.toast("Bought %d" % got, true)
		Game.flush_changes()
	else:
		Kit.haptic("error")
		Motion.shake(_buy)


func _on_expand() -> void:
	if Game.start_expansion(id):
		Kit.haptic("success")
		Motion.pop(_exp_title, 1.06)
		Game.flush_changes()


# ==== 1.3: model picker, condition card, twist card ========================

var _model_seg: Segmented
var _model_note: Label
var _cond_val: Label
var _cond_bar: ProgressBar
var _cond_note: Label
var _service_btn: Button
var _tw_seg: Segmented
var _tw_note: Label
var _tw_btn: Button
var _night: Switch
var _job_box: VBoxContainer
var _badge: CompanyBadge
var _model_lbl: Label
var _qty_lbl: Label
var _job_sig := ""


func _build_v13(units_box: VBoxContainer) -> void:
	# Which model new units are bought as (Standard unless you pick).
	_model_lbl = UI.label("Model", 13, UI.SUB)
	units_box.add_child(_model_lbl)
	units_box.move_child(_model_lbl, _mult_seg.get_index())
	_model_seg = Segmented.new(Data.MODEL_KEYS)
	_model_seg.select(Game.model_of(id))
	_model_seg.changed.connect(func(i: int):
		Kit.tick()
		Game.set_model(id, i)
		refresh())
	units_box.add_child(_model_seg)
	units_box.move_child(_model_seg, _mult_seg.get_index())
	_model_note = UI.label("", 13, UI.SUB)
	_model_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	units_box.add_child(_model_note)
	units_box.move_child(_model_note, _mult_seg.get_index())
	# A label of its own, so the model note can't be read as part of the
	# how-many row below it.
	_qty_lbl = UI.label("How many", 13, UI.SUB)
	units_box.add_child(_qty_lbl)
	units_box.move_child(_qty_lbl, _mult_seg.get_index())
	# Condition: a well-kept bonus that slowly fades; one tap to service.
	var cc := card()
	var cp := padded(cc, 16, 8)
	var ch := HBoxContainer.new()
	cp.add_child(ch)
	var ct := UI.label("Condition", 17, UI.TEXT, true)
	ct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch.add_child(ct)
	_cond_val = UI.label("", 17)
	ch.add_child(_cond_val)
	_cond_bar = ProgressBar.new()
	_cond_bar.show_percentage = false
	_cond_bar.max_value = 1.0
	_cond_bar.step = 0.001
	_cond_bar.custom_minimum_size = Vector2(0, 6)
	_cond_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cond_bar.add_theme_stylebox_override("background", UI.box(UI.TRACK, 3))
	_cond_bar.add_theme_stylebox_override("fill", UI.box(UI.TEXT, 3))
	cp.add_child(_cond_bar)
	_cond_note = UI.label("", 13, UI.SUB)
	_cond_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cp.add_child(_cond_note)
	_service_btn = button("Service", false, func():
		var before := Game.condition(id)
		if Game.service(id):
			Kit.haptic("success")
			Kit.toast("Serviced: back to 100%% (was %d%%)" % int(before * 100.0))
			Game.flush_changes()
			refresh())
	cp.add_child(_service_btn)
	# The business's own twist (the first six only). Auto = normal pay.
	if Data.TWISTS.has(id) or id == "taxi" or Data.JOBS.has(id):
		var tc := card()
		var tp := padded(tc, 16, 8)
		var title: String = {"shop": "Product focus", "food": "Where to trade", "factory": "Product", "taxi": "Night shift",
			"shipping": "Contracts", "construction": "Projects"}.get(id, "")
		if id == "taxi":
			var th := HBoxContainer.new()
			tp.add_child(th)
			var tl := UI.label(title, 17, UI.TEXT, true)
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			th.add_child(tl)
			_night = Switch.new(Game.night_on(id))
			_night.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_night.toggled_on.connect(func(on: bool):
				Kit.tick()
				if not Game.set_night(id, on):
					_night.set_on(Game.night_on(id))
					Kit.toast("You can change shifts again in %s" % Game.clock(Game.twist_lock_left(id)))
				refresh())
			th.add_child(_night)
		else:
			tp.add_child(UI.label(title, 17, UI.TEXT, true))
		if Data.TWISTS.has(id):
			var labels: Array = []
			for t in Data.TWISTS[id]:
				labels.append(String(t[1]))
			_tw_seg = Segmented.new(labels)
			_tw_seg.changed.connect(func(i: int):
				Kit.tick()
				var key := String(Data.TWISTS[id][i][0])
				if not Game.set_twist(id, key) and key != Game.twist_mode(id):
					Kit.toast("You can change this again in %s" % Game.clock(Game.twist_lock_left(id)))
				refresh())
			tp.add_child(_tw_seg)
		_tw_note = UI.label("", 13, UI.SUB)
		_tw_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tp.add_child(_tw_note)
		if id == "shop":
			_tw_btn = button("Restock", false, func():
				if not Game.restock(id):
					Kit.toast("Not enough cash to restock")
				Kit.haptic("success")
				refresh())
			tp.add_child(_tw_btn)
		if Data.JOBS.has(id):
			_job_box = VBoxContainer.new()
			_job_box.add_theme_constant_override("separation", 0)
			tc.add_child(_job_box)   # in the card, not its padding: rows line up with its text


func _refresh_v13() -> void:
	if _model_seg == null:
		return
	var m := Game.model_of(id)
	if _model_seg.index != m:
		_model_seg.select(m)
	var mm: Array = Data.MODELS[m]
	var wear_word: String = ["cheap, wears fast", "wears steadily", "earns most, wears slowly"][m]
	_model_note.text = "%s · %s" % [Game.model_name(id, m), wear_word]
	# Nothing to pick while the company is full: the picker hides with the buy row.
	var room := int(Game.biz[id]["units"]) < Game.capacity(id)
	for n in [_model_lbl, _model_seg, _model_note, _qty_lbl]:
		n.visible = room
	var c := Game.condition(id)
	_cond_val.text = "%d%%" % int(round(c * 100.0))
	_cond_bar.value = c
	var counts: Array = Game.model_counts(id)
	var mix := []
	for k in 3:
		if int(counts[k]) > 0:
			mix.append("%s ×%d" % [Game.model_name(id, k), int(counts[k])])   # "Saloon ×15": no odd plurals
	var bonus := int(round(Data.WELL_KEPT * Game.well_kept(id) * 100.0))
	var keep := ("Well kept: +%d%% pay." % bonus if bonus > 0 else "Service it for up to +%d%% pay." % int(round(Data.WELL_KEPT * 100.0))) + " Loses about %d%% a day." % int(round(Game.wear_per_day(id) * 100.0))
	_cond_note.text = ", ".join(mix) + "\n" + keep
	var cost := Game.service_cost(id)
	_service_btn.visible = c < 0.995
	_service_btn.text = "Service · " + Game.money_short(cost)
	Page.set_enabled(_service_btn, Game.cash >= cost, false)   # a secondary pill, not a second Expand
	if _tw_seg != null:
		var keys: Array = []
		for t in Data.TWISTS[id]:
			keys.append(String(t[0]))
		var ti := keys.find(Game.twist_mode(id))
		if ti >= 0 and _tw_seg.index != ti:
			_tw_seg.select(ti)
		if ti >= 0:
			_tw_note.text = String(Data.TWISTS[id][ti][2]) + _lock_text()
	if _night != null:
		if _night.on != Game.night_on(id):
			_night.set_on(Game.night_on(id))
		var np := int(round((Data.NIGHT_MULT - 1.0) * Data.TWIST_BOOST * 100.0))
		_tw_note.text = ("On: +%d%% pay from 8pm to 6am. Wears ×%s faster." % [np, str(Data.NIGHT_WEAR)] if Game.night_on(id) else "Off. Turn on for +%d%% pay from 8pm to 6am." % np) + _lock_text()
	if _tw_btn != null:
		_tw_btn.visible = Game.twist_mode(id) == "gadgets"
		var left := Game.restock_left(id)
		_tw_btn.text = ("Restock · bonus for %s" % Game.clock(left)) if left > 0.0 else ("Restock · " + Game.money_short(Game.restock_cost(id)))
	if _job_box != null:
		_refresh_jobs()


func _lock_text() -> String:
	var l := Game.twist_lock_left(id)
	return ("\nCan change again in %s." % Game.clock(l)) if l > 0.0 else ""


static func _num(v: float) -> String:
	return str(snappedf(v, 0.01)).trim_suffix(".0")


func _refresh_jobs() -> void:
	var j := Game.job(id)
	var offers: Array = Game.job_offers(id)
	if _tw_note != null:
		_tw_note.text = ("Pick one. When it's done, the pay waits in To claim. Skipping costs nothing." if j.is_empty() else "Running. When it's done, the pay waits in To claim.")
	var sig := str(j.get("n", -1)) + ":" + JSON.stringify(offers)
	if not j.is_empty():
		sig = "job:" + str(j.get("n", 0)) + ":" + str(int(Game.job_left(id) / 30.0))
	if sig == _job_sig:
		return
	_job_sig = sig
	for ch in _job_box.get_children():
		ch.queue_free()
	if not j.is_empty():
		var r := Row.new("clock", "", false)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_texts(String(j["name"]), "%s left" % Game.clock(Game.job_left(id)), "+" + Game.money_short(float(j["pay"])))
		_job_box.add_child(r)
		return
	for i in range(offers.size()):
		var o: Dictionary = offers[i]
		var r2 := Row.new("", "", true)
		r2.set_texts(String(o["name"]), "%d h" % int(o["h"]), "+" + Game.money_short(Game.job_pay(id, o)))
		var idx := i
		r2.pressed.connect(func():
			Kit.tick()
			if Game.start_job(id, idx):
				Kit.haptic("success")
				_job_sig = ""
				refresh())
		_job_box.add_child(r2)


class UpDots extends Control:
	## Five small dots: bought steps filled, the rest outlined.
	var level := 0
	var total := 5

	func _init() -> void:
		custom_minimum_size = Vector2(5 * 12, 12)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_level(l: int, t: int) -> void:
		if l == level and t == total:
			return
		level = l
		total = t
		custom_minimum_size.x = float(t) * 12.0
		queue_redraw()

	func _draw() -> void:
		for i in total:
			var c := Vector2(6.0 + 12.0 * i, size.y * 0.5)
			if i < level:
				draw_circle(c, 4.0, UI.TEXT)
			else:
				draw_arc(c, 3.5, 0.0, TAU, 16, UI.TRACK, 1.5, true)
