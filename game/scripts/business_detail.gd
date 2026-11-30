class_name BusinessDetail
extends Page
## One company. Under the picture, straight on the page: the income in big
## type, the stage, and condition as one bar with Service. Then two cards:
## units with the expansion, and a list of the upgrade, the company's extra
## and the manager. Partners and Sell come last.
## Wide screens: two columns (picture, status, partners and sell on the left;
## units and the list on the right). The same nodes move between the layouts,
## nothing is rebuilt.

var id := ""
var _scene: Art.Scene
# Summary strip.
var _income: CountLabel
var _stage_l: Label
var _stage_bar: ProgressBar
var _stage_cap: Label
var _badge: CompanyBadge
var _boost_note: Label
# Units.
var _units_title: Label
var _units_card: VBoxContainer
var _units_value: Label
var _slots: GridContainer
var _unit_note: Label
var _model_row: HBoxContainer
var _model_pill: Button
var _buy_row: HBoxContainer
var _buy: Button
var _qty: Button
const MULTS := [1, 10, 100, 0]   # 0 = Max
const MULT_TEXT := ["×1", "×10", "×100", "Max"]
var _mult_i := 0
var _mult := 1
var _hold: Timer
var _held := 0
# Expansion.
var _exp_title: Label
var _exp_body: Label
var _exp_bar: ProgressBar
var _exp_btn: Button
var _exp_eta: Label
# Condition.
var _cond_val: Label
var _cond_cap: Label
var _cond_bar: ProgressBar
var _cond_note: Label
var _service_btn: Button
var _list: VBoxContainer   # the card with the upgrade, the extra and the manager
# Upgrade.
var _up_title: Label
var _up_name: Label
var _up_line: Label
var _up_change: Label
var _up_btn: Button
var _up_note: Label
# Extras (the first six companies).
var _tw_pill: Button
var _tw_note: Label
var _tw_btn: Button
var _night: Switch
var _job_box: VBoxContainer
var _job_sig := ""
var _job_bar: ProgressBar
# The rest.
var _mgr: Row
var _mgr_sep: Control
var _syn_rows := {}
# Layout: every block in portrait order, and which column it takes sideways.
var _blocks: Array = []        # [node, "left" | "right"]
var _split: HBoxContainer
var _left: VBoxContainer
var _right: VBoxContainer


func _init(biz_id := "") -> void:
	id = biz_id
	wide = true   # wide screens: two columns across the full width
	super(Game.biz[id]["name"] if Game.biz.has(id) else "Company", true)


func _ready() -> void:
	super()
	Kit.layout_changed.connect(func(_l: bool): _arrange())
	resized.connect(_fit_art)   # the pane or window changed width
	_arrange()


func build() -> void:
	if Kit.desktop:
		_d_build()
		return
	var b := Data.business(id)
	if _title_label != null:
		_blocks.append([_title_label, "left"])
	_scene = Art.Scene.new(b["kind"], 16.0)
	_scene.seed_id = id
	_scene.custom_minimum_size = Vector2(0, 180)
	_add(_scene, "left")
	_build_summary()
	_gap(4, "left")   # 28 px between the status and the cards (sideways it ends the left column)
	_build_units(b)
	_list = _card("right")
	_build_upgrade()
	_build_extras()
	_build_manager()
	_build_rest()
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	t.timeout.connect(func():
		if is_visible_in_tree():
			refresh())
	add_child(t)


func _add(n: Control, side: String) -> void:
	body.add_child(n)
	_blocks.append([n, side])


func _card(side: String) -> VBoxContainer:
	var v := card()
	var pc: Control = v.get_parent()
	_blocks.append([pc, side])
	return v


func _arrange() -> void:
	## One column in order, or (wide) left and right columns.
	if _blocks.is_empty():
		return
	var land := Kit.wide
	# A short window (a phone held sideways) gets a lower picture, and the
	# picture never grows wider than Kit.art_max() (centred in spare room).
	var short := Kit.short
	_fit_art()
	if land:
		if _split == null:
			_split = HBoxContainer.new()
			_split.add_theme_constant_override("separation", 16)
			_left = VBoxContainer.new()
			_left.add_theme_constant_override("separation", 12)
			_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_left.size_flags_stretch_ratio = 0.85
			_right = VBoxContainer.new()
			_right.add_theme_constant_override("separation", 12)
			_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_split.add_child(_left)
			_split.add_child(_right)
		if _split.get_parent() == null:
			body.add_child(_split)
		for bl in _blocks:
			var n: Control = bl[0]
			var col: VBoxContainer = _left if bl[1] == "left" else _right
			if n.get_parent() != col:
				if n.get_parent() != null:
					n.get_parent().remove_child(n)
				col.add_child(n)
		_scene.custom_minimum_size.y = 150 if short else 180
	else:
		for bl in _blocks:
			var n: Control = bl[0]
			if n.get_parent() != body:
				if n.get_parent() != null:
					n.get_parent().remove_child(n)
				body.add_child(n)
			body.move_child(n, -1)
		if _split != null and _split.get_parent() != null:
			body.remove_child(_split)
		_scene.custom_minimum_size.y = 150 if short else 180


func _fit_art() -> void:
	## One column on a wide upright screen: the picture stops at
	## Kit.art_max() and sits in the middle. Two columns: it fills its column.
	if _desk:
		return   # desktop: a banner across the inspector
	var cap := not Kit.wide and Kit.column_width() > Kit.art_max() + 1.0
	_scene.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if cap else Control.SIZE_FILL
	_scene.custom_minimum_size.x = Kit.art_max() if cap else 0.0


# ---- status: income, stage and condition, on the page itself -------------

func _thin_bar(maxv: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxv
	bar.step = 0.001
	bar.custom_minimum_size = Vector2(0, 4)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UI.box(UI.TRACK, 2))
	bar.add_theme_stylebox_override("fill", UI.box(UI.TEXT, 2))
	return bar


func _gap(h: int, side: String) -> void:
	## A wider gap between groups (the page puts 12 px between everything).
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(g, side)


func _build_summary() -> void:
	## No card: the income in big type with the stage beside it, then
	## condition as one bar with Service at its end.
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 8)
	_add(g, "left")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	g.add_child(h)
	var ir := HBoxContainer.new()
	ir.add_theme_constant_override("separation", 6)
	ir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ir)
	_income = CountLabel.new(Game.money_short)
	_income.add_theme_font_size_override("font_size", 36)
	_income.add_theme_font_override("font", UI.DISPLAY)
	_income.add_theme_color_override("font_color", UI.TEXT)
	ir.add_child(_income)
	var ph := UI.label("/h", 17, UI.sub())
	ph.size_flags_vertical = Control.SIZE_SHRINK_END
	ir.add_child(ph)
	# Stage, quieter, at the right: "Stage 3 of 10", its bar, the next medal.
	var st := VBoxContainer.new()
	st.add_theme_constant_override("separation", 4)
	st.custom_minimum_size = Vector2(128, 0)
	st.size_flags_vertical = Control.SIZE_SHRINK_END
	h.add_child(st)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 6)
	st.add_child(sr)
	_stage_l = UI.label("", 15, UI.TEXT, true)
	sr.add_child(_stage_l)
	_badge = CompanyBadge.new(18.0)
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sr.add_child(_badge)
	_stage_bar = _thin_bar(Data.MAX_STAGE)
	st.add_child(_stage_bar)
	_stage_cap = UI.label("", 13, UI.sub())
	st.add_child(_stage_cap)
	_boost_note = UI.label("", 13, UI.sub())
	g.add_child(_boost_note)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	g.add_child(gap)
	# Condition: one bar, a short line under it, Service at the end.
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 16)
	g.add_child(cr)
	var cl := VBoxContainer.new()
	cl.add_theme_constant_override("separation", 6)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cr.add_child(cl)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 6)
	cl.add_child(ch)
	_cond_val = UI.label("", 15, UI.TEXT, true)
	ch.add_child(_cond_val)
	_cond_cap = UI.label("", 15, UI.sub())
	ch.add_child(_cond_cap)
	_cond_bar = _thin_bar(1.0)
	cl.add_child(_cond_bar)
	_cond_note = UI.label("", 13, UI.sub())
	_cond_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cl.add_child(_cond_note)
	_service_btn = UI.pill("Service", UI.BG, UI.TEXT, 15, 24)
	_service_btn.custom_minimum_size = Vector2(0, 48)
	_service_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_service_btn.pressed.connect(func():
		if _service_btn.get_meta("blocked", false):
			Motion.shake(_service_btn)
			Kit.toast("Need %s more" % Game.money_short(Game.service_cost(id) - Game.cash))
			return
		var before := Game.condition(id)
		if Game.service(id):
			Kit.haptic("success")
			Kit.toast("Serviced: back to 100%% (was %d%%)" % int(before * 100.0))
			Game.flush_changes()
			refresh())
	Kit.press_fx(_service_btn)
	cr.add_child(_service_btn)


# ---- units ------------------------------------------------------------------

func _build_units(b: Dictionary) -> void:
	var uc := _card("right")
	var up := padded(uc, 16, 10)
	_units_card = uc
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
		sq.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # a full row spans the card, like the bars under it
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_slots.add_child(sq)
	_unit_note = UI.label("", 13, UI.sub())
	_unit_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	up.add_child(_unit_note)
	# Which model new units are: one drop-down, its sheet shows the numbers.
	_model_row = HBoxContainer.new()
	_model_row.add_theme_constant_override("separation", 8)
	up.add_child(_model_row)
	var ml := UI.label("New units", 15, UI.sub())
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ml.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_model_row.add_child(ml)
	_model_pill = Kit.drop_pill("Standard")
	UI.paint(_model_pill, UI.RAISED, UI.TEXT, 24)   # on a card: raised, so it reads as a control
	_model_pill.pressed.connect(_on_model)
	Kit.press_fx(_model_pill)
	_model_row.add_child(_model_pill)
	# Buy, with how many beside it (one tap steps ×1 → ×10 → ×100 → Max).
	_buy_row = HBoxContainer.new()
	_buy_row.add_theme_constant_override("separation", 8)
	up.add_child(_buy_row)
	_buy = button("+1", true, _on_buy)
	_buy.custom_minimum_size.y = UI.BTN_PRIMARY_H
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
	_buy_row.add_child(_buy)
	_qty = UI.pill(MULT_TEXT[0], UI.RAISED, UI.TEXT, 17, 24)
	_qty.custom_minimum_size = Vector2(84, UI.BTN_PRIMARY_H)
	_qty.tooltip_text = "How many to buy"
	_qty.pressed.connect(func():
		Kit.tick()
		_mult_i = (_mult_i + 1) % MULTS.size()
		_mult = MULTS[_mult_i]
		_qty.text = MULT_TEXT[_mult_i]
		refresh())
	Kit.press_fx(_qty)
	_buy_row.add_child(_qty)
	_build_expand()


func _on_model() -> void:
	Kit.tick()
	var cur := Game.model_of(id)
	var std_price := Game.unit_price(id) / float(Data.MODELS[cur][0])
	var opts: Array = []
	var lines: Array = []
	var wear_word := ["wears fast", "wears steadily", "wears slowly"]
	for m in 3:
		var mm: Array = Data.MODELS[m]
		opts.append([m, "%s · %s" % [Game.model_name(id, m), Game.money_short(std_price * float(mm[0]))]])
		lines.append("%s: costs ×%s, earns ×%s, %s (%d%% a day)." % [Data.MODEL_KEYS[m], _num(float(mm[0])), _num(float(mm[1])), wear_word[m], int(round(float(mm[2]) * 100.0))])
	Kit.pick("New units", opts, cur, func(v):
		Game.set_model(id, int(v))
		Game.flush_changes()
		refresh(), "\n".join(lines))


# ---- expansion --------------------------------------------------------------

func _build_expand() -> void:
	## In the units card: filling the units and expanding are one job.
	separator(_units_card)
	var ep := padded(_units_card, 16, 10)
	_exp_title = UI.label("", 17, UI.TEXT, true)
	_exp_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ep.add_child(_exp_title)
	_exp_body = UI.label("", 15, UI.sub())
	_exp_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ep.add_child(_exp_body)
	_exp_bar = _thin_bar(1.0)
	_exp_bar.custom_minimum_size.y = 6
	ep.add_child(_exp_bar)
	_exp_btn = button("Expand", false, _on_expand)
	BusinessPage.outline(_exp_btn, UI.TEXT)
	ep.add_child(_exp_btn)
	_exp_eta = UI.label("", 13, UI.sub())
	_exp_eta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ep.add_child(_exp_eta)


# ---- upgrade ----------------------------------------------------------------

func _build_upgrade() -> void:
	## The next named step: name, what it does, and its price at the end.
	var upp := padded(_list, 16, 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	upp.add_child(h)
	var tx := VBoxContainer.new()
	tx.add_theme_constant_override("separation", 2)
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(tx)
	_up_name = UI.label("", 17, UI.TEXT, true)
	_up_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.add_child(_up_name)
	_up_title = UI.label("", 13, UI.sub())
	tx.add_child(_up_title)
	_up_line = UI.label("", 13, UI.sub())
	_up_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.add_child(_up_line)
	_up_change = UI.label("", 15, UI.TEXT)
	_up_change.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.add_child(_up_change)
	_up_note = UI.label("", 13, UI.sub())
	tx.add_child(_up_note)
	_up_btn = button("", false, _on_upgrade)
	_up_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_up_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_up_btn.custom_minimum_size = Vector2(104, 48)
	h.add_child(_up_btn)


# ---- extras: each early company's own twist ---------------------------------

const RESTOCK_FULL_S := 43200.0   # more than 12 h of bonus left: no restock yet
const EXTRA_TITLE := {"shop": "Product focus", "food": "Where to trade", "factory": "Product",
	"taxi": "Night cars", "shipping": "Contracts", "construction": "Projects"}


func _build_extras() -> void:
	if not EXTRA_TITLE.has(id):
		return
	var tc := _list
	separator(tc)
	var tp := padded(tc, 16, 6)
	# One shape for every extra: a title on the left, its control on the right,
	# one line under it, and an action or list when there is one.
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 8)
	tp.add_child(th)
	var tl := UI.label(String(EXTRA_TITLE[id]), 17, UI.TEXT, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(tl)
	if Data.TWISTS.has(id):
		_tw_pill = Kit.drop_pill("Normal")
		UI.paint(_tw_pill, UI.RAISED, UI.TEXT, 24)
		_tw_pill.pressed.connect(_on_twist)
		Kit.press_fx(_tw_pill)
		th.add_child(_tw_pill)
	elif id == "taxi":
		_night = Switch.new(Game.night_on(id))
		_night.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_night.toggled_on.connect(func(on: bool):
			Kit.tick()
			if not Game.set_night(id, on):
				_night.set_on(Game.night_on(id))
				Kit.toast("You can change this again in %s" % BusinessPage.clk(Game.twist_lock_left(id)))
			refresh())
		th.add_child(_night)
	_tw_note = UI.label("", 13, UI.sub())
	_tw_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tp.add_child(_tw_note)
	if id == "shop":
		_tw_btn = button("Restock", false, func():
			var left := Game.restock_left(id)
			if left > RESTOCK_FULL_S:
				Kit.toast("Still stocked for %s" % BusinessPage.clk(left))
				return
			if not Game.restock(id):
				Kit.haptic("error")
				Kit.toast("Need %s to restock" % Game.money_short(Game.restock_cost(id)) if Game.cash < Game.restock_cost(id) else "Can't restock yet")
				return
			Kit.haptic("success")
			Game.flush_changes()
			refresh())
		tp.add_child(_tw_btn)
	if Data.JOBS.has(id):
		_job_box = VBoxContainer.new()
		_job_box.add_theme_constant_override("separation", 0)
		tc.add_child(_job_box)   # in the card, not its padding: rows line up with its text


func _on_twist() -> void:
	Kit.tick()
	var opts: Array = []
	var lines: Array = []
	for t in Data.TWISTS[id]:
		opts.append([String(t[0]), String(t[1])])
		lines.append("%s: %s." % [String(t[1]), String(t[2])])
	var lock := Game.twist_lock_left(id)
	var head := (("You can change this once every %s.\n" % (UI.dur(Data.TWIST_LOCK_S) if Kit.desktop else "12 h")) if lock <= 0.0 else "Can change again in %s.\n" % BusinessPage.clk(lock))
	Kit.pick(String(EXTRA_TITLE[id]), opts, Game.twist_mode(id), func(v):
		var key := String(v)
		if key == Game.twist_mode(id):
			return
		if not Game.set_twist(id, key):
			Kit.toast("You can change this again in %s" % BusinessPage.clk(Game.twist_lock_left(id)))
		else:
			Kit.haptic("success")
			Game.flush_changes()
		refresh(), head + "\n".join(lines))


# ---- manager, partners, sell ------------------------------------------------

func _build_manager() -> void:
	## Manager: expands for you when full, for a cut of the income.
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 16)
	_list.add_child(m)
	var line := ColorRect.new()
	line.color = UI.RAISED
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(line)
	_mgr_sep = m
	_mgr = Row.new("profile")
	_mgr.pressed.connect(_on_hire)
	_list.add_child(_mgr)


func _build_rest() -> void:
	# Partners: another company you own can boost this one.
	var syns := Game.synergies_for(id)
	if not syns.is_empty():
		_gap(4, "right")   # portrait: 28 px before Partners; sideways it ends the right column
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		_add(box, "left")
		box.add_child(UI.label("Partners", 17, UI.TEXT, true))
		var hint := UI.label("Pay once: another company you own lifts this one until you rebirth.", 13, UI.sub())
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(hint)
		var sc := card(box)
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
	# Sell the whole company: a quiet text button at the very bottom (it asks first).
	var sell := UI.text_btn("Sell company")
	sell.pressed.connect(_on_sell)
	Kit.press_fx(sell)
	_add(sell, "left")


# ---- refresh ----------------------------------------------------------------

func refresh() -> void:
	if _stage_l == null or not Game.biz.has(id):
		return
	var b := Data.business(id)
	var s: Dictionary = Game.biz[id]
	var stage := int(s["stage"])
	var units := int(s["units"])
	var cap := Game.capacity(id)
	var full := units >= cap
	# Summary.
	_income.set_value(Game.biz_income(id))
	_stage_l.text = "Stage %d of %d" % [stage, Data.MAX_STAGE]
	_badge.set_stage(stage)
	_stage_bar.value = stage
	var nt := CompanyBadge.tier_for(stage) + 1
	if nt < CompanyBadge.STAGES.size():
		_stage_cap.text = "Badge at stage %d" % int(CompanyBadge.STAGES[nt])   # the next medal on the picture
	else:
		_stage_cap.text = "Gold badge"
	_scene.lit = 1 + stage / 4
	var notes: Array = []
	if Game.merger_mult(id) > 1.0:
		notes.append("Merger ×%.1f" % Game.merger_mult(id))
	if Game.ibost_active():
		notes.append("×2 income on")
	_boost_note.text = " · ".join(notes)
	_boost_note.visible = not notes.is_empty()
	_refresh_units(b, units, cap, full)
	_refresh_expand(b, stage, units, cap, full)
	_refresh_condition()
	if _desk:
		_d_refresh_upgrade()
	else:
		_refresh_upgrade()
	_refresh_extras()
	_refresh_manager(stage)
	_refresh_synergies()
	if _desk:
		_d_refresh_stats()


func _refresh_units(_b: Dictionary, units: int, cap: int, full: bool) -> void:
	_units_value.text = ("%d / %d · Full" % [units, cap]) if full else ("%d / %d" % [units, cap])
	for i in range(_slots.get_child_count()):
		var sq: ColorRect = _slots.get_child(i)
		# The first row always keeps its ten places, so a square is the same
		# width at every stage (the unused ones are just empty).
		sq.visible = i < maxi(cap, _slots.columns)
		sq.color = (UI.TEXT if i < units else UI.TRACK) if i < cap else Color(UI.TRACK, 0.0)   # red stays for the sun
	var nm := Game.next_milestone(id)
	var mile_txt := "" if nm.is_empty() else "×%s at %d" % [str(nm[1]), int(nm[0])]
	_model_pill.text = Game.model_name(id, Game.model_of(id)) + "  ▾"
	_model_row.visible = not full
	_buy_row.visible = not full
	if full:
		# Full is the wall early on: say the way past it.
		var can_grow := int(Game.biz[id]["stage"]) < Data.MAX_STAGE and not Game.expanding(id)
		_unit_note.visible = can_grow or mile_txt != ""
		_unit_note.text = (("Full. Expand to stage %d for more room" % (int(Game.biz[id]["stage"]) + 1)) if _desk else "Full: expand to add more") if can_grow else "Next: income " + mile_txt
		return
	_unit_note.visible = true
	var n := _buy_n()
	var shown := maxi(n, 1)
	# What this buy does to the company's income (milestones included).
	var inc_before := Game.biz_income(id)
	if inc_before > 0.0:
		_unit_note.text = BusinessPage.change_text(inc_before, BusinessPage.unit_gain(id, shown)) + ("" if mile_txt == "" else " · " + mile_txt)
	else:
		_unit_note.text = ("+%s/h each" if _desk else "+%s /h each") % Game.money_short(Game.biz_income(id) / float(maxi(1, units))) + ("" if mile_txt == "" else " · " + mile_txt)
	var cost := Game.bulk_cost(id, shown)
	_buy.text = "+%d · %s" % [shown, Game.money_short(cost)]
	Page.set_enabled(_buy, n > 0 and Game.cash >= cost)


func _refresh_expand(b: Dictionary, stage: int, units: int, cap: int, full: bool) -> void:
	if stage >= Data.MAX_STAGE:
		_exp_title.text = "Fully expanded"
		for n in [_exp_body, _exp_bar, _exp_btn, _exp_eta]:
			n.visible = false
		return
	if Game.expanding(id):
		var total := Game.expansion_seconds(id)
		var left := Game.expansion_left(id)
		_exp_title.text = "Expanding to stage %d" % (stage + 1)
		_exp_body.visible = true
		_exp_body.text = BusinessPage.clk(left) + " left"
		_exp_bar.visible = true
		_exp_bar.max_value = total
		_exp_bar.value = total - left
		_exp_btn.visible = false
		_exp_eta.visible = false
		return
	_exp_title.text = "Expand to stage %d · builds in %s" % [stage + 1, _span(Game.expansion_seconds(id))]
	_exp_body.visible = true
	# What it is worth: the stage lift now, and with the new units filled too.
	var inc := Game.biz_income(id)
	var mult := float(b["stage_mult"])
	var now_gain := inc * (mult - 1.0)
	var full_gain := (inc / float(maxi(units, 1)) * float(cap + Data.UNITS_PER_STAGE) * mult - inc) if units > 0 else 0.0
	_exp_gain = Vector2(now_gain, full_gain)
	_exp_body.text = ("+%s/h now · +%s/h when full" if _desk else "+%s /h now · +%s /h when full") % [Game.money_short(now_gain), Game.money_short(full_gain)]
	_exp_bar.visible = false
	_exp_btn.visible = true
	var cost := Game.expansion_cost(id)
	_exp_btn.text = "Expand · " + Game.money_short(cost)
	var wait := BusinessPage.eta(cost)
	_exp_eta.visible = Game.cash < cost and wait != ""
	_exp_eta.text = "Afford in " + wait
	# The main action only while units are full; otherwise +1 is the main one.
	_exp_btn.custom_minimum_size.y = UI.BTN_PRIMARY_H if full else UI.BTN_H
	if _desk:
		_exp_btn.custom_minimum_size.y = Kit.primary_h() if full else Kit.ctrl_h()
	if full:
		Page.set_enabled(_exp_btn, Game.can_expand(id), true)
	else:
		BusinessPage.set_outline(_exp_btn, Game.can_expand(id))


func _refresh_condition() -> void:
	var c := Game.condition(id)
	var bonus := int(round(Data.WELL_KEPT * Game.well_kept(id) * 100.0))
	_cond_val.text = "%d%%" % int(round(c * 100.0))
	if _desk:   # the same look as Business's Condition column: amber once no bonus is left
		_cond_val.add_theme_color_override("font_color", UI.WARN if BusinessPage.cond_worn(c) else UI.TEXT)
	_cond_bar.value = c
	# Bright while it earns a bonus, quiet when it doesn't (never red).
	_cond_bar.add_theme_stylebox_override("fill", UI.box(UI.TEXT if bonus > 0 else UI.sub(), 2))
	_cond_cap.text = ("condition · +%d%% pay" % bonus) if bonus > 0 else "condition"
	var line1 := "Wears about %d%% a day." % int(round(Game.wear_per_day(id) * 100.0))
	if bonus <= 0:
		line1 += " Service for up to +%d%% pay." % int(round(Data.WELL_KEPT * 100.0))
	_cond_note.text = line1
	var cost := Game.service_cost(id)
	_service_btn.visible = c < 0.995
	_service_btn.text = "Service · " + Game.money_short(cost)
	BusinessPage.set_outline(_service_btn, Game.cash >= cost)


func _refresh_upgrade() -> void:
	## The next named step: what it does to income, its price, or when it opens.
	var steps := Data.biz_ups(id).size()
	var nx: Dictionary = Game.biz_up_next(id)
	if nx.is_empty():
		_up_title.text = "Upgrades"
		_up_name.text = "All %d upgrades done" % steps
		for n in [_up_title, _up_line, _up_change, _up_btn, _up_note]:
			n.visible = false
		return
	_up_title.text = "Upgrade %d of %d" % [int(nx["index"]) + 1, steps]
	_up_name.text = String(nx["name"])
	_up_line.visible = String(nx["line"]) != ""
	_up_line.text = String(nx["line"])
	var inc := Game.biz_income(id)
	_up_change.visible = inc > 0.0
	_up_change.text = BusinessPage.change_text(inc, Game.biz_income_after_up(id))
	var cost := float(nx["cost"])
	_up_btn.visible = true
	_up_btn.text = Game.money_short(cost)
	var ready := bool(nx["ready"])
	# Only say something when it can't be bought yet (say less).
	if not ready:
		_up_note.text = "Opens at stage %d" % int(nx["need_stage"])
	else:
		var wait := BusinessPage.eta(cost)
		_up_note.text = ("Afford in " + wait) if Game.cash < cost and wait != "" else ""
	_up_note.visible = _up_note.text != ""
	BusinessPage.set_outline(_up_btn, ready and Game.cash >= cost)


func _refresh_extras() -> void:
	if _tw_note == null:
		return
	if _tw_pill != null:
		var mode := Game.twist_mode(id)
		for t in Data.TWISTS[id]:
			if String(t[0]) == mode:
				_tw_pill.text = String(t[1]) + "  ▾"
				_tw_note.text = String(t[2]) + "." + _lock_text()
	if _night != null:
		if _night.on != Game.night_on(id):
			_night.set_on(Game.night_on(id))
		var np := int(round((Data.NIGHT_MULT - 1.0) * Data.TWIST_BOOST * 100.0))
		_tw_note.text = ("On: +%d%% pay from 8pm to 6am. Wears faster." % np if Game.night_on(id) else "Turn on for +%d%% pay from 8pm to 6am." % np) + _lock_text()
	if _tw_btn != null:
		var gadgets := Game.twist_mode(id) == "gadgets"
		_tw_btn.visible = gadgets
		var left := Game.restock_left(id)
		var stocked := left > RESTOCK_FULL_S
		# Price on the button whenever a tap would buy; quiet while still stocked.
		_tw_btn.text = ("Stocked for %s" % BusinessPage.clk(left)) if stocked else ("Restock · " + Game.money_short(Game.restock_cost(id)))
		BusinessPage.set_outline(_tw_btn, not stocked and Game.cash >= Game.restock_cost(id), false)   # a tap explains why not
		if gadgets:
			_tw_note.text = ("Bonus lasts %s. Restock to start a fresh day." % BusinessPage.clk(left)) if left > 0.0 else "No bonus now: restock for +50% for a day."
			_tw_note.text += _lock_text()
	if _job_box != null:
		_refresh_jobs()


func _refresh_manager(stage: int) -> void:
	var cut := int(round(Game.manager_cut() * 100.0))
	# A fully expanded company has nothing left for a manager to do.
	_mgr.visible = stage < Data.MAX_STAGE
	_mgr_sep.visible = _mgr.visible
	if Game.has_manager(id):
		_mgr.set_texts("Manager", ("Expands for you · takes %d%%" % cut) if Game.manager_on(id) else "Switched off", "On" if Game.manager_on(id) else "Off")
		if not _mgr.has_meta("hired"):
			_mgr.set_meta("hired", true)
			_mgr.set_lead(Icon.new("check", UI.TEXT, 22.0))
	else:
		var inc_now := Game.biz_income(id)
		var sub := ("Expands for you · takes %d%%" % cut) if cut > 0 else "Expands for you, free"
		if cut > 0 and inc_now > 0.0:
			# Why income drops: the manager's cut, then the change it makes.
			sub = "Takes %d%%: " % cut + BusinessPage.change_text(inc_now, inc_now * (1.0 - Game.manager_cut()), "/h" if _desk else " /h", false)
			if sub.length() > 30:
				sub = "Manager takes %d%% of income" % cut
		_mgr.set_texts("Hire a manager", sub, Game.money_short(Game.manager_cost(id)))
		_mgr.value_l.add_theme_color_override("font_color", UI.TEXT)


func _lock_text() -> String:
	var l := Game.twist_lock_left(id)
	return (" Can change again in %s." % BusinessPage.clk(l)) if l > 0.0 else ""


static func _num(v: float) -> String:
	return str(snappedf(v, 0.01)).trim_suffix(".0")


func _refresh_jobs() -> void:
	var j := Game.job(id)
	var offers: Array = Game.job_offers(id)
	_tw_note.text = "Pick one. Pay waits in To claim." if j.is_empty() else "Running. Pay waits in To claim when done."
	if not j.is_empty() and _job_bar != null and is_instance_valid(_job_bar):
		var tot := maxf(1.0, float(j["ends"]) - float(j["start"]))
		_job_bar.value = clampf(1.0 - Game.job_left(id) / tot, 0.0, 1.0)
	var sig := str(j.get("n", -1)) + ":" + JSON.stringify(offers)
	if not j.is_empty():
		sig = "job:" + str(j.get("n", 0)) + ":" + str(int(Game.job_left(id) / 30.0))
	if sig == _job_sig:
		return
	_job_sig = sig
	for ch in _job_box.get_children():
		ch.queue_free()
	_job_bar = null
	if not j.is_empty():
		var r := Row.new("", "", false)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var parts := String(j["name"]).split(" · ")
		r.set_texts(parts[0], (parts[1] + " · " if parts.size() > 1 else "") + "%s left" % BusinessPage.clk(Game.job_left(id)), "+" + Game.money_short(float(j["pay"])))
		_job_box.add_child(r)
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 16)
		m.add_theme_constant_override("margin_right", 16)
		m.add_theme_constant_override("margin_bottom", 14)
		_job_box.add_child(m)
		_job_bar = _thin_bar(1.0)
		var tot2 := maxf(1.0, float(j["ends"]) - float(j["start"]))
		_job_bar.value = clampf(1.0 - Game.job_left(id) / tot2, 0.0, 1.0)
		m.add_child(_job_bar)
		return
	for i in range(offers.size()):
		var o: Dictionary = offers[i]
		var r2 := Row.new("", "", true)
		var nparts := String(o["name"]).split(" · ")
		var what := (nparts[1] + " · ") if nparts.size() > 1 else ""
		r2.set_texts(nparts[0], ("%s%s" % [what, UI.dur(float(o["h"]) * 3600.0)]) if Kit.desktop else ("%s%d h" % [what, int(o["h"])]), "+" + Game.money_short(Game.job_pay(id, o)))
		r2.value_l.add_theme_color_override("font_color", UI.TEXT)
		r2.value_l.add_theme_font_override("font", UI.SEMI)
		var idx := i
		r2.pressed.connect(func(): _on_job(idx))
		_job_box.add_child(r2)


func _on_job(idx: int) -> void:
	## The row's chevron opens a short confirm: a job holds the company for
	## hours, so a stray tap (or a double tap) can't start the wrong one.
	Kit.tick()
	var offers: Array = Game.job_offers(id)
	if not Game.job(id).is_empty() or idx >= offers.size():
		return
	var o: Dictionary = offers[idx]
	var nparts := String(o["name"]).split(" · ")
	var what := (nparts[1] + " · ") if nparts.size() > 1 else ""
	Kit.sheet("Start %s?" % nparts[0], "%s%s · pays +%s.\nThe pay waits in To claim." % [what, UI.dur(float(o["h"]) * 3600.0) if Kit.desktop else "%d h" % int(o["h"]), Game.money_short(Game.job_pay(id, o))], [
		{"text": "Start", "style": "primary", "call": func():
			var now_offers: Array = Game.job_offers(id)
			if idx >= now_offers.size() or String(now_offers[idx]["name"]) != String(o["name"]):
				return   # the offers changed while the card was open
			if Game.start_job(id, idx):
				Kit.haptic("success")
				_job_sig = ""
				Game.flush_changes()
				refresh()},
		{"text": "Not now", "style": "plain"},
	])


# ---- actions ----------------------------------------------------------------

func _on_upgrade() -> void:
	var nx: Dictionary = Game.biz_up_next(id)
	if nx.is_empty():
		return
	# A fast double tap buys this upgrade only, not the next one unseen.
	if not BusinessPage.once(_up_btn):
		return
	if not bool(nx["ready"]):
		Kit.toast("Opens at stage %d" % int(nx["need_stage"]))
		return
	if Game.buy_biz_up(id):
		Kit.haptic("success")
		Motion.pop(_up_name, 1.06)
		Kit.toast("%s · upgrade %d of %d" % [String(nx["name"]), Game.biz_up_level(id), Data.biz_ups(id).size()], true)
		Game.flush_changes()
		refresh()   # the next step and its price show at once
	else:
		Kit.haptic("error")
		Motion.shake(_up_btn)
		Kit.toast("Need %s more" % Game.money_short(float(nx["cost"]) - Game.cash))


static func _span(sec: float) -> String:
	## Short length of time: "4 h", "45 min", "2 h 30 min" (a computer: UI.dur).
	if Kit.desktop:
		return UI.dur(sec)
	var m := int(round(sec / 60.0))
	if m < 60:
		return "%d min" % m
	if m % 60 == 0:
		return "%d h" % (m / 60)
	return "%d h %d min" % [m / 60, m % 60]


func _manager_text() -> String:
	var cut := int(round(Game.manager_cut() * 100.0))
	var t := "Expands for you, even while away. You still buy units."
	t += ("\nTakes %d%% of income until fully expanded." % cut) if cut > 0 else "\nWorks for free (Loyal staff)."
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
	Kit.sheet(sy[1], "%s income +%d%% until you rebirth." % [Game.biz[id]["name"], pct], [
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
		refresh()   # the button goes at once, so a second tap finds nothing


# ---- desktop (Kit.desktop) ----------------------------------------------------
# The company in the inspector: a picture banner, a grid of figures with the
# condition bar and Service, a Units panel (buy, how many, the model, then the
# expansion), the upgrades as a table, the company's extra, the manager and
# partners. The same fields as the phone layout, so refresh() serves both;
# tooltips carry the maths.

var _desk := false
var _d_stats: Dictionary = {}     # key -> DeskPanel.Stat
var _d_qty: Array = []            # the ×1 / ×10 / ×100 / Max buttons
var _d_up_panel: DeskPanel
var _d_up_table: DeskTable
var _d_extra_panel: DeskPanel
var _d_mgr_panel: DeskPanel
var _d_exp_flow: HFlowContainer
var _exp_gain := Vector2.ZERO     # the expansion's gain now (x) and when full (y), per hour


func _d_build() -> void:
	_desk = true
	var b := Data.business(id)
	# Picture banner with the medal in its corner.
	var ban := Control.new()
	ban.custom_minimum_size.y = 128
	ban.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(ban)
	_scene = Art.Scene.new(b["kind"], float(Kit.radius()))
	_scene.seed_id = id
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ban.add_child(_scene)
	_badge = CompanyBadge.new(22.0)
	_badge.anchor_left = 1.0
	_badge.anchor_right = 1.0
	_badge.anchor_top = 1.0
	_badge.anchor_bottom = 1.0
	_badge.offset_left = -34
	_badge.offset_right = -12
	_badge.offset_top = -34
	_badge.offset_bottom = -12
	ban.add_child(_badge)
	# Figures: a 3 x 2 grid, then condition with Service.
	var sp := DeskPanel.new()
	body.add_child(sp)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	sp.body.add_child(grid)
	for k in [["inc", "Income"], ["stage", "Stage"], ["units", String(b["units"]).capitalize()],
			["each", "Each unit"], ["mult", "Bonuses"], ["mgr", "Manager"]]:
		var st := DeskPanel.Stat.new(String(k[1]), "", k[0] == "inc", Kit.fs_figure() if k[0] == "inc" else -1)
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(st)
		_d_stats[k[0]] = st
	# The phone's summary nodes, kept for refresh() (the stats show them).
	_income = CountLabel.new(Game.money_short)
	_stage_l = UI.label("", Kit.fs_body())
	_stage_bar = _thin_bar(Data.MAX_STAGE)
	_stage_cap = UI.label("", Kit.fs_caption())
	_boost_note = UI.label("", Kit.fs_caption())
	for n in [_income, _stage_l, _stage_bar, _stage_cap, _boost_note]:
		n.visible = false
		sp.body.add_child(n)
	sp.body.add_child(DeskUI.hairline())
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 16)
	sp.body.add_child(cr)
	var cl := VBoxContainer.new()
	cl.add_theme_constant_override("separation", 4)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cr.add_child(cl)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 6)
	cl.add_child(ch)
	_cond_val = UI.label("", Kit.fs_body(), UI.TEXT, true)
	ch.add_child(_cond_val)
	_cond_cap = UI.label("", Kit.fs_body(), BusinessPage.dsub())
	ch.add_child(_cond_cap)
	_cond_bar = _thin_bar(1.0)
	cl.add_child(_cond_bar)
	_cond_note = UI.label("", Kit.fs_caption(), BusinessPage.dsub())
	_cond_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cl.add_child(_cond_note)
	_service_btn = DeskUI.button("Service", "secondary")
	_service_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_service_btn.pressed.connect(_on_service)
	cr.add_child(_service_btn)
	_d_build_units(b)
	_d_build_upgrades()
	_d_build_extras()
	_d_mgr_panel = DeskPanel.new("Manager", true)
	body.add_child(_d_mgr_panel)
	_mgr_sep = Control.new()
	_d_mgr_panel.body.add_child(_mgr_sep)
	_mgr = Row.new("profile")
	_mgr.pressed.connect(_on_hire)
	_d_mgr_panel.body.add_child(_mgr)
	_d_build_partners()
	var sell := UI.text_btn("Sell company")
	sell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sell.tooltip_text = "Sell for half its value; it asks first"
	sell.pressed.connect(_on_sell)
	body.add_child(sell)
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	t.timeout.connect(func():
		if is_visible_in_tree():
			refresh())
	add_child(t)


func _on_service() -> void:
	if _service_btn.get_meta("blocked", false):
		Motion.shake(_service_btn)
		Kit.toast("Need %s more" % Game.money_short(Game.service_cost(id) - Game.cash))
		return
	var before := Game.condition(id)
	if Game.service(id):
		Kit.haptic("success")
		Kit.toast("Serviced: back to 100%% (was %d%%)" % int(before * 100.0))
		Game.flush_changes()
		refresh()


func _d_build_units(b: Dictionary) -> void:
	var up := DeskPanel.new(String(b["units"]).capitalize())
	body.add_child(up)
	_units_card = up.body
	_units_title = up.title_l
	_units_value = UI.label("", Kit.fs_body(), UI.TEXT, true)
	up.header_right.add_child(_units_value)
	_slots = GridContainer.new()
	_slots.columns = 10
	_slots.add_theme_constant_override("h_separation", 3)
	_slots.add_theme_constant_override("v_separation", 3)
	up.body.add_child(_slots)
	for i in range(Data.MAX_STAGE * Data.UNITS_PER_STAGE):
		var sq := ColorRect.new()
		sq.custom_minimum_size = Vector2(12, 6)
		sq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_slots.add_child(sq)
	_unit_note = UI.label("", Kit.fs_secondary(), BusinessPage.dsub())
	_unit_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	up.body.add_child(_unit_note)
	# Buy, how many, and which model new units are, in one row.
	_buy_row = HBoxContainer.new()
	_buy_row.add_theme_constant_override("separation", 8)
	up.body.add_child(_buy_row)
	_buy = button("+1", true, _on_buy)
	_buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy.tooltip_text = "Hold on ×1 to keep buying"
	_hold = Timer.new()
	_hold.one_shot = true
	_hold.timeout.connect(_on_hold)
	add_child(_hold)
	_buy.button_down.connect(func():
		_held = 0
		if _mult == 1:
			_hold.start(0.7))
	_buy.button_up.connect(func(): _hold.stop())
	_buy_row.add_child(_buy)
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 2)
	_buy_row.add_child(seg)
	for i in MULTS.size():
		var q := UI.pill(MULT_TEXT[i], Color(0, 0, 0, 0), BusinessPage.dsub(), Kit.fs_secondary(), 6)
		q.custom_minimum_size = Vector2(44, Kit.primary_h())
		q.tooltip_text = "Buy as many as cash covers" if MULTS[i] == 0 else "Buy %d at a time" % MULTS[i]
		var qi := i
		q.pressed.connect(func():
			Kit.tick()
			_mult_i = qi
			_mult = MULTS[qi]
			_d_paint_qty()
			refresh())
		seg.add_child(q)
		_d_qty.append(q)
	_d_paint_qty()
	_model_row = HBoxContainer.new()
	_model_row.add_theme_constant_override("separation", 8)
	up.body.add_child(_model_row)
	var ml := UI.label("New units", Kit.fs_secondary(), BusinessPage.dsub())
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ml.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_model_row.add_child(ml)
	_model_pill = Kit.drop_pill("Standard")
	UI.paint_outline(_model_pill, UI.TEXT, 8)
	_model_pill.tooltip_text = "Budget, Standard or Premium: price, pay and wear"
	_model_pill.pressed.connect(_on_model)
	_model_row.add_child(_model_pill)
	# The expansion, under a hairline: filling up and growing are one job.
	up.body.add_child(DeskUI.hairline())
	var eh := HBoxContainer.new()
	eh.add_theme_constant_override("separation", 12)
	up.body.add_child(eh)
	var et := VBoxContainer.new()
	et.add_theme_constant_override("separation", 2)
	et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	et.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eh.add_child(et)
	_exp_title = UI.label("", Kit.fs_body(), UI.TEXT, true)
	_exp_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	et.add_child(_exp_title)
	_exp_body = UI.label("", Kit.fs_secondary(), BusinessPage.dsub())
	_exp_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	et.add_child(_exp_body)
	# The build time and the two gains, each kept whole: a narrow inspector
	# moves a whole fact to the next line, never "+£7.93K/" then "h".
	_d_exp_flow = HFlowContainer.new()
	_d_exp_flow.add_theme_constant_override("h_separation", 4)
	_d_exp_flow.add_theme_constant_override("v_separation", 0)
	et.add_child(_d_exp_flow)
	for i in 3:
		_d_exp_flow.add_child(UI.label("", Kit.fs_secondary(), BusinessPage.dsub()))
	_exp_eta = UI.label("", Kit.fs_caption(), BusinessPage.dsub())
	et.add_child(_exp_eta)
	_exp_btn = button("Expand", false, _on_expand)
	_exp_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_exp_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eh.add_child(_exp_btn)
	_exp_bar = _thin_bar(1.0)
	_exp_bar.custom_minimum_size.y = 4
	up.body.add_child(_exp_bar)


func _d_paint_qty() -> void:
	for i in _d_qty.size():
		var q: Button = _d_qty[i]
		if i == _mult_i:
			UI.paint(q, UI.RAISED, UI.TEXT, 6)
		else:
			UI.paint_outline(q, BusinessPage.dsub(), 6)


func _d_build_upgrades() -> void:
	## The five named steps as a table: done, the next with its price (a
	## click buys it), and the ones still to come.
	_d_up_panel = DeskPanel.new("Upgrades", true)
	body.add_child(_d_up_panel)
	_up_btn = DeskUI.button("", "secondary")
	_up_btn.pressed.connect(_on_upgrade)
	_d_up_panel.header_right.add_child(_up_btn)
	var nm := MarginContainer.new()
	nm.add_theme_constant_override("margin_left", DeskPanel.PAD)
	nm.add_theme_constant_override("margin_right", DeskPanel.PAD)
	nm.add_theme_constant_override("margin_bottom", 4)
	_d_up_panel.body.add_child(nm)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 2)
	nm.add_child(nv)
	_up_change = UI.label("", Kit.fs_secondary(), UI.TEXT)
	_up_change.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(_up_change)
	_up_note = UI.label("", Kit.fs_caption(), BusinessPage.dsub())
	nv.add_child(_up_note)
	# The phone's labels (refresh() fills them); the table shows the steps.
	_up_title = UI.label("", Kit.fs_caption(), BusinessPage.dsub())
	_up_name = UI.label("", Kit.fs_body(), UI.TEXT, true)
	_up_line = UI.label("", Kit.fs_caption(), BusinessPage.dsub())
	for n in [_up_title, _up_name, _up_line]:
		n.visible = false
		nv.add_child(n)
	# Columns fit their words: the step names as wide as the longest, the
	# cost as wide as a price or "Stage 5"; what it does takes the rest and
	# wraps to a second line rather than being cut.
	var name_w := 0.0
	for st in Data.biz_ups(id):
		name_w = maxf(name_w, UI.SEMI.get_string_size(String(st[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fs_body()).x)
	var cost_w := 0.0
	for t in ["Stage %d" % Data.MAX_STAGE, "Done", "£999.9K"]:
		cost_w = maxf(cost_w, UI.SEMI.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fs_body()).x)
	_d_up_table = DeskTable.new([
		{"key": "n", "title": "", "width": 28, "sortable": false},   # (its header is still a 28-unit target)
		{"key": "name", "title": "Step", "semibold": true, "width": ceilf(name_w) + 2.0, "sortable": false},
		{"key": "line", "title": "What it does", "min": 60, "sortable": false},
		{"key": "cost", "title": "Cost", "width": ceilf(cost_w) + 2.0, "align": "right", "sortable": false},
	])
	_d_up_table.row_height = 48   # room for what it does on two lines
	_d_up_table.row_clicked.connect(func(rid):
		if int(rid) == Game.biz_up_level(id):
			_on_upgrade())
	_d_up_table.selectable = false
	_d_up_panel.body.add_child(_d_up_table)


var _d_up_lines := {}   # step -> its wrapping "What it does" label (the table keeps the cell)


func _d_up_line(i: int, text: String) -> Label:
	## What a step does, as its own label so a long line wraps instead of
	## ending in "..." (always the quiet colour, as the table's line was).
	var l: Label = _d_up_lines.get(i)
	if l == null:
		l = UI.label("", Kit.fs_secondary(), BusinessPage.dsub())
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_d_up_lines[i] = l
	if l.text != text:
		l.text = text
	return l


func _d_refresh_upgrade() -> void:
	var steps := Data.biz_ups(id)
	var k := Game.biz_up_level(id)
	var nx: Dictionary = Game.biz_up_next(id)
	var inc := Game.biz_income(id)
	var rows: Array = []
	for i in steps.size():
		var cells := {"n": str(i + 1), "name": String(steps[i][0]), "line": _d_up_line(i, String(steps[i][1])), "cost": ""}
		var row := {"id": i, "cells": cells, "dim": i != k, "tip": String(steps[i][1])}
		if i < k:
			cells["cost"] = "Done"
		elif i == k and not nx.is_empty():
			var cost := float(nx["cost"])
			cells["cost"] = Game.money_short(cost) if bool(nx["ready"]) else "Stage %d" % int(nx["need_stage"])
			row["colors"] = {"cost": UI.TEXT if bool(nx["ready"]) and Game.cash >= cost else BusinessPage.dsub(), "line": BusinessPage.dsub()}
			row["tip"] = String(steps[i][1]) + "\n" + BusinessPage.change_text(inc, Game.biz_income_after_up(id)) + ("\nClick to buy" if bool(nx["ready"]) else "\nOpens at stage %d" % int(nx["need_stage"]))
		rows.append(row)
	_d_up_table.set_rows(rows)
	_d_up_panel.set_title("Upgrades  %d/%d" % [k, steps.size()])
	if nx.is_empty():
		_up_btn.visible = false
		_up_change.text = "All %d done" % steps.size()
		_up_change.visible = true
		_up_note.visible = false
		return
	var cost2 := float(nx["cost"])
	var ready := bool(nx["ready"])
	_up_btn.visible = true
	_up_btn.text = ("Buy %s · %s" % [String(nx["name"]), Game.money_short(cost2)]) if ready else "Opens at stage %d" % int(nx["need_stage"])
	BusinessPage.set_outline(_up_btn, ready and Game.cash >= cost2)
	_up_btn.tooltip_text = BusinessPage.change_text(inc, Game.biz_income_after_up(id))
	_up_change.visible = inc > 0.0
	_up_change.text = "Next: " + BusinessPage.change_text(inc, Game.biz_income_after_up(id))
	var wait := BusinessPage.eta(cost2)
	_up_note.text = ("Afford in " + wait) if ready and Game.cash < cost2 and wait != "" else ""
	_up_note.visible = _up_note.text != ""


func _d_build_extras() -> void:
	## The early companies' own twist, in a panel: its control in the header.
	if not EXTRA_TITLE.has(id):
		return
	_d_extra_panel = DeskPanel.new(String(EXTRA_TITLE[id]), true)
	body.add_child(_d_extra_panel)
	if Data.TWISTS.has(id):
		_tw_pill = Kit.drop_pill("Normal")
		UI.paint_outline(_tw_pill, UI.TEXT, 8)
		_tw_pill.pressed.connect(_on_twist)
		_d_extra_panel.header_right.add_child(_tw_pill)
	elif id == "taxi":
		_night = Switch.new(Game.night_on(id))
		_night.custom_minimum_size.y = 32
		_night.tooltip_text = "Night cars"
		_night.toggled_on.connect(func(on: bool):
			Kit.tick()
			if not Game.set_night(id, on):
				_night.set_on(Game.night_on(id))
				Kit.toast("You can change this again in %s" % BusinessPage.clk(Game.twist_lock_left(id)))
			refresh())
		_d_extra_panel.header_right.add_child(_night)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", DeskPanel.PAD)
	m.add_theme_constant_override("margin_right", DeskPanel.PAD)
	_d_extra_panel.body.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	_tw_note = UI.label("", Kit.fs_secondary(), BusinessPage.dsub())
	_tw_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_tw_note)
	if id == "shop":
		_tw_btn = DeskUI.button("Restock", "secondary")
		_tw_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_tw_btn.pressed.connect(func():
			var left := Game.restock_left(id)
			if left > RESTOCK_FULL_S:
				Kit.toast("Still stocked for %s" % BusinessPage.clk(left))
				return
			if not Game.restock(id):
				Kit.toast("Need %s to restock" % Game.money_short(Game.restock_cost(id)) if Game.cash < Game.restock_cost(id) else "Can't restock yet")
				return
			Game.flush_changes()
			refresh())
		v.add_child(_tw_btn)
	if Data.JOBS.has(id):
		var jm := MarginContainer.new()   # rows (12 px inside) line up with the panel's 16
		jm.add_theme_constant_override("margin_left", DeskPanel.PAD - 12)
		jm.add_theme_constant_override("margin_right", DeskPanel.PAD - 12)
		_d_extra_panel.body.add_child(jm)
		_job_box = VBoxContainer.new()
		_job_box.add_theme_constant_override("separation", 0)
		jm.add_child(_job_box)


func _d_build_partners() -> void:
	var syns := Game.synergies_for(id)
	if syns.is_empty():
		return
	var p := DeskPanel.new("Partners", true)
	body.add_child(p)
	p.header_right.add_child(UI.label("Pay once, until you rebirth", Kit.fs_caption(), BusinessPage.dsub()))
	for i in range(syns.size()):
		if i > 0:
			p.body.add_child(DeskUI.hairline())
		var sy: Array = syns[i]
		var r := Row.new("", String(Data.business(sy[2])["kind"]), false)
		(r.lead as Art.Scene).muted = true
		(r.lead as Art.Scene).seed_id = String(sy[2])
		var sid: String = sy[0]
		r.pressed.connect(func(): _on_synergy(sid, r))
		p.body.add_child(r)
		_syn_rows[sid] = r


func _d_refresh_stats() -> void:
	## The figure grid, each with its working in the tooltip.
	var s: Dictionary = Game.biz[id]
	var stage := int(s["stage"])
	var units := int(s["units"])
	var cap := Game.capacity(id)
	var inc := Game.biz_income(id)
	var plain := Game.biz_income(id, false)
	_d_stats["inc"].set_value(Game.money_short(inc) + "/h")
	_d_stats["inc"].tooltip_text = "%s a day\nBefore bonuses %s/h" % [Game.money_short(inc * 24.0), Game.money_short(plain)]
	_d_stats["stage"].set_value("%d of %d" % [stage, Data.MAX_STAGE])
	_d_stats["stage"].tooltip_text = _stage_cap.text + ("\n" + _exp_title.text if _exp_title != null else "")
	_d_stats["units"].set_value("%d / %d" % [units, cap])
	var nm := Game.next_milestone(id)
	_d_stats["units"].tooltip_text = "Room for %d at this stage" % cap + ("" if nm.is_empty() else "\nIncome ×%s at %d" % [str(nm[1]), int(nm[0])])
	_d_stats["each"].set_value(Game.money_short(inc / float(maxi(1, units))) + "/h")
	_d_stats["each"].tooltip_text = "Income an hour per unit, on average"
	var notes: Array = []
	if Game.merger_mult(id) > 1.0:
		notes.append("Merger ×%s" % str(snappedf(Game.merger_mult(id), 0.1)))
	if Game.ibost_active():
		notes.append("×2 on")
	var bonus := int(round(Data.WELL_KEPT * Game.well_kept(id) * 100.0))
	if bonus > 0:
		notes.append("Well kept +%d%%" % bonus)
	_d_stats["mult"].set_value(" · ".join(notes) if not notes.is_empty() else "None", UI.TEXT if not notes.is_empty() else BusinessPage.dsub())
	_d_stats["mult"].tooltip_text = "\n".join(notes) if not notes.is_empty() else "Mergers, the ×2 boost and good condition lift income"
	var m_t := "None"
	if Game.has_manager(id):
		m_t = "On" if Game.manager_on(id) else "Off"
	_d_stats["mgr"].set_value(m_t, UI.TEXT if m_t == "On" else BusinessPage.dsub())
	_d_stats["mgr"].tooltip_text = _manager_text()
	_scene.lit = 1 + stage / 4
	_badge.set_stage(stage)
	_boost_note.visible = false            # the Bonuses figure says it
	_d_mgr_panel.visible = _mgr.visible    # a fully expanded company has no manager's job
	_exp_bar.visible = Game.expanding(id)
	_d_up_panel.visible = true
	_d_exp_flow.visible = _exp_btn.visible
	if _exp_btn.visible:
		# Shorter lines for the narrow inspector: the build time moves under
		# the title, and each fact is one unbreakable piece.
		_exp_title.text = "Expand to stage %d" % (stage + 1)
		_exp_body.visible = false
		var facts := ["Builds in %s ·" % _span(Game.expansion_seconds(id)), "%s now ·" % UI.per_h(_exp_gain.x, true), "%s when full" % UI.per_h(_exp_gain.y, true)]
		for i in 3:
			(_d_exp_flow.get_child(i) as Label).text = facts[i]
		_exp_btn.tooltip_text = "What it adds now, and once the new room is filled"
