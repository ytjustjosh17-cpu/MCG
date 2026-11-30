class_name ProfilePage
extends Page
## Profile: who you are (net worth, level), progress, the money breakdown and
## the app links. Red stays for the Update button only.

var _fortune: CountLabel
var _stats: Label
var _chart: NetChart
var _pct: Label
var _bar: ProgressBar
var _money: Array = []   # [part key, row, name label, value label, pct label]
var _money_box: VBoxContainer
var _mbar: MoneyBar
const PARTS := [["biz", "Businesses"], ["props", "Property"], ["shares", "Shares"], ["coins", "Crypto"], ["items", "Items"], ["cash", "Cash"]]
var _reb_row: Row
var _bank_row: Row
var _ach_row: Row
var _rival_row: Row
var _rec_row: Row
var _days_row: Row
var _rank_l: Label
var _rank_next: Label
var _rank_bar: ProgressBar
var _show_box: Container   # four showcase slots: a row on phones, a grid on a computer
var _show_sig := "-"
var _upd_card: PanelContainer
var _upd_title: Label
var _upd_btn: Button
var _upd_bar: ProgressBar
var _upd_dot: Panel
var _upd_row: HBoxContainer
var _new_dot: Panel
var _upd_ms := -100000   # one tap starts the update; a double tap mustn't open the link twice
var _cols: TwoCol   # wide: who you are on the left, the links and money on the right


func _init() -> void:
	super("Profile")
	wide = true   # wide screens: two columns need more than the one 600 column


func build() -> void:
	if Kit.desktop:
		_build_desk()
		return
	# Identity first: net worth, then one quiet line under it.
	var id := VBoxContainer.new()
	id.add_theme_constant_override("separation", 0)
	body.add_child(id)
	id.add_child(UI.label("Net worth", 13, UI.sub()))
	_fortune = CountLabel.new(Game.money_short)
	_fortune.add_theme_font_size_override("font_size", 40)
	_fortune.add_theme_font_override("font", UI.DISPLAY)
	_fortune.add_theme_color_override("font_color", UI.TEXT)
	id.add_child(_fortune)
	_stats = UI.label("", 13, UI.sub())
	id.add_child(_stats)
	# Rank title for your net worth, with a thin bar to the next one.
	var rk := VBoxContainer.new()
	rk.add_theme_constant_override("separation", 4)
	body.add_child(rk)
	_rank_l = UI.label("", 15, UI.TEXT, true)
	rk.add_child(_rank_l)
	_rank_bar = ProgressBar.new()
	_rank_bar.show_percentage = false
	_rank_bar.custom_minimum_size = Vector2(0, 4)
	_rank_bar.max_value = 1000
	_rank_bar.add_theme_stylebox_override("background", UI.box(UI.track(), 2))
	_rank_bar.add_theme_stylebox_override("fill", UI.box(UI.TEXT, 2))
	rk.add_child(_rank_bar)
	_rank_next = UI.label("", 13, UI.sub())
	_rank_next.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_rank_next.clip_text = true
	rk.add_child(_rank_next)
	# Past week, only once there is a week to show (2+ saved points).
	_chart = NetChart.new()
	_chart.custom_minimum_size = Vector2(0, 56)   # a glance; the full charts live in Stats
	body.add_child(_chart)
	Game.changed.connect(_chart.refresh)

	# Update: one line when a new version is out. A small red dot says it
	# waits; the word on the right is the action, and the whole line taps.
	_upd_card = PanelContainer.new()
	_upd_card.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 16))
	body.add_child(_upd_card)
	var uv := VBoxContainer.new()
	uv.add_theme_constant_override("separation", 0)
	_upd_card.add_child(uv)
	_upd_btn = Button.new()
	_upd_btn.text = "Update"
	_upd_btn.focus_mode = Control.FOCUS_NONE
	_upd_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_upd_btn.custom_minimum_size = Vector2(0, UI.ROW_H)
	_upd_btn.add_theme_font_override("font", UI.SEMI)
	_upd_btn.add_theme_font_size_override("font_size", 17)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		_upd_btn.add_theme_color_override(k, UI.TEXT)
	var idle := UI.box(Color(0, 0, 0, 0), 16, 16)
	var down := UI.box(Color(UI.RAISED, 0.6), 16, 16)
	for st in ["normal", "hover", "focus", "disabled"]:
		_upd_btn.add_theme_stylebox_override(st, idle)
	_upd_btn.add_theme_stylebox_override("pressed", down)
	_upd_btn.pressed.connect(_on_update_pressed)
	uv.add_child(_upd_btn)
	var uh := HBoxContainer.new()
	uh.add_theme_constant_override("separation", 10)
	uh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	uh.offset_left = 16.0
	uh.offset_right = -170.0   # leaves the action word ("Downloading 42%") its room
	_upd_btn.add_child(uh)
	_upd_row = uh
	_upd_dot = Panel.new()
	_upd_dot.add_theme_stylebox_override("panel", UI.box(UI.RED, 4))
	_upd_dot.custom_minimum_size = Vector2(8, 8)
	_upd_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upd_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uh.add_child(_upd_dot)
	_upd_title = UI.label("", 17, UI.TEXT)
	_upd_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upd_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upd_title.clip_text = true
	_upd_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	uh.add_child(_upd_title)
	var bm := MarginContainer.new()
	for side in ["left", "right"]:
		bm.add_theme_constant_override("margin_" + side, 16)
	bm.add_theme_constant_override("margin_bottom", 12)
	uv.add_child(bm)
	_upd_bar = ProgressBar.new()
	_upd_bar.show_percentage = false
	_upd_bar.custom_minimum_size = Vector2(0, 4)
	_upd_bar.max_value = 1.0
	_upd_bar.add_theme_stylebox_override("background", UI.box(UI.track(), 2))
	_upd_bar.add_theme_stylebox_override("fill", UI.box(UI.TEXT, 2))
	bm.add_child(_upd_bar)
	Updater.state_changed.connect(_refresh_update)
	_refresh_update()

	var cc := card()
	var cp := padded(cc, 16, 10)
	var ch := HBoxContainer.new()
	cp.add_child(ch)
	var cl := UI.label("Game done", 17, UI.TEXT, true)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch.add_child(cl)
	_pct = UI.label("", 17, UI.TEXT, true)
	ch.add_child(_pct)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 6)
	_bar.max_value = 1000
	_bar.add_theme_stylebox_override("background", UI.box(UI.track(), 3))
	_bar.add_theme_stylebox_override("fill", UI.box(UI.TEXT, 3))
	cp.add_child(_bar)

	# Showcase: four favourite items, picked from what you own.
	var shh := HBoxContainer.new()
	body.add_child(shh)
	var stl := UI.label("Showcase", 17, UI.TEXT, true)
	stl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shh.add_child(stl)
	var edit := UI.text_btn("Edit")
	# The word lines up with the cards' right edge, like Sort on Invest; the
	# tap target stays 64 x 48.
	edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	edit.custom_minimum_size.x = 64
	for st in ["normal", "hover", "pressed", "disabled"]:
		(edit.get_theme_stylebox(st) as StyleBoxFlat).content_margin_right = 0
	edit.pressed.connect(_pick_showcase)
	Kit.press_fx(edit)
	shh.add_child(edit)
	var shc := card()
	var shp := padded(shc, 12, 0)
	_show_box = HBoxContainer.new()
	_show_box.add_theme_constant_override("separation", 8)
	shp.add_child(_show_box)

	var ac := card()
	_reb_row = _link(ac, "sparkle", func(): return RebirthPage.new())
	separator(ac, 50)
	_bank_row = _link(ac, "home", func(): return BankPage.new())
	separator(ac, 50)
	_ach_row = _link(ac, "trophy", func(): return AchievementsPage.new())
	separator(ac, 50)
	_rival_row = _link(ac, "goal", func(): return RivalsPage.new())
	separator(ac, 50)
	_rec_row = _link(ac, "star", func(): return RecordsPage.new())
	separator(ac, 50)
	_days_row = Row.new("clock", "", false)
	_days_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ac.add_child(_days_row)

	# Money: one stacked bar, then a list biggest first with each share.
	section("Money")
	var bc := card()
	var mp := padded(bc, 16, 12)
	_mbar = MoneyBar.new()
	mp.add_child(_mbar)
	_money_box = VBoxContainer.new()
	_money_box.add_theme_constant_override("separation", 8)
	mp.add_child(_money_box)
	for i in range(PARTS.size()):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", UI.box(MoneyBar.COLS[i], 5))
		line.add_child(dot)
		var nl := UI.label(PARTS[i][1], 15, UI.TEXT)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(nl)
		var vl := UI.label("", 15, UI.TEXT, true)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.custom_minimum_size = Vector2(84, 0)   # amounts line up in one column
		line.add_child(vl)
		var pl := UI.label("", 13, UI.sub())
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pl.custom_minimum_size = Vector2(44, 0)
		line.add_child(pl)
		_money_box.add_child(line)
		_money.append([PARTS[i][0], line, vl, pl])

	section("App")
	var lc := card()
	var stats_row := _link(lc, "stats", func(): return StatsPage.new())
	stats_row.set_texts("Stats")
	separator(lc, 50)
	var new_row := Row.new("info")
	new_row.set_texts("What's new", "", "v" + Updater.current_version())
	# A quiet red dot until this version's notes have been read (no toast).
	_new_dot = Panel.new()
	_new_dot.add_theme_stylebox_override("panel", UI.box(UI.RED, 4))
	_new_dot.custom_minimum_size = Vector2(8, 8)
	_new_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_new_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	new_row.title_l.get_parent().add_child(_new_dot)
	# The dot sits just after the words: the title keeps its own width.
	new_row.title_l.size_flags_horizontal = Control.SIZE_FILL
	new_row.title_l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	new_row.pressed.connect(func():
		_show_whats_new()
		_new_dot.visible = false)
	lc.add_child(new_row)
	separator(lc, 50)
	var set_row := _link(lc, "gear", func(): return SettingsPage.new())
	set_row.set_texts("Settings")
	_split(shc.get_parent())


func _split(last_left: Control) -> void:
	## Wide screens: who you are (net worth, rank, update, game done,
	## showcase) on the left, the links, money and app rows on the right.
	## Stacked on a phone that is the same order as before, so nothing moves.
	var first := _fortune.get_parent().get_index()   # everything from net worth down
	var nodes: Array = body.get_children().slice(first)
	_cols = TwoCol.new(1.0, 1.0, 12)
	body.add_child(_cols)
	body.move_child(_cols, first)
	var right := false
	for n in nodes:
		body.remove_child(n)
		(_cols.right if right else _cols.left).add_child(n)
		if n == last_left:
			right = true


func entered() -> void:
	## Content arrives in order, column by column.
	if Kit.desktop:
		return   # a computer: the dashboard is simply there
	var items: Array = []
	for ch in body.get_children():
		if ch == _cols:
			items.append_array(_cols.left.get_children())
			items.append_array(_cols.right.get_children())
		else:
			items.append(ch)
	Motion.enter_stagger(items)


func _link(parent: Control, icon: String, make: Callable) -> Row:
	var r := Row.new(icon)
	r.pressed.connect(func():
		Kit.tick()
		push_page.emit(make.call()))
	parent.add_child(r)
	return r


func refresh() -> void:
	if Kit.desktop:
		_refresh_desk()
		return
	if _fortune == null:
		return
	_fortune.set_value(Game.net_worth())
	var ff := caps_font(Game.money_short(Game.net_worth()))
	if _fortune.get_theme_font("font") != ff:
		_fortune.add_theme_font_override("font", ff)
	_new_dot.visible = whats_new_unseen()
	_stats.text = "Lv %d  ·  %s taps" % [Game.level, Game.group(Game.taps)]
	var rk: Dictionary = Game.rank_title()
	_rank_l.text = String(rk["title"])
	_rank_bar.value = float(rk["progress"]) * 1000.0
	_rank_bar.visible = String(rk["next_title"]) != ""
	_rank_next.text = ("Next: %s at %s" % [rk["next_title"], Game.money_short(float(rk["next_at"]))]) if String(rk["next_title"]) != "" else "The top rank"
	var nd := Game.next_days_milestone()
	_days_row.set_texts("Days played", ("Next reward on day %d" % nd) if nd > 0 else "Every milestone reached", Game.group(Game.days_played()))
	_fill_showcase()
	_chart.visible = NetChart.week_points() >= 2
	var c := clampf(Game.completion(), 0.0, 1.0)
	_pct.text = "%d%%" % int(c * 100.0)
	_bar.value = c * 1000.0
	var vals := {
		"biz": Game.business_value(), "props": Game.props_value(), "shares": Game.book_value(Game.shares),
		"coins": Game.book_value(Game.coins), "items": Game.items_value() + Game.home_value(), "cash": Game.cash,
	}
	var parts: Array = []
	var total := 0.0
	for p in PARTS:
		var v := maxf(0.0, float(vals[p[0]]))   # a loan can push cash below zero
		parts.append(v)
		total += v
	_mbar.set_parts(parts)
	# Biggest first; colours stay with their kind of money, not their place.
	var order: Array = _money.duplicate()
	order.sort_custom(func(x, y): return maxf(0.0, float(vals[x[0]])) > maxf(0.0, float(vals[y[0]])))
	for i in range(order.size()):
		var m: Array = order[i]
		var v := float(vals[m[0]])
		(m[2] as Label).text = Game.money_short(v)
		(m[3] as Label).text = ("%d%%" % roundi(maxf(0.0, v) / total * 100.0)) if total > 0.0 else "0%"
		if (m[1] as Control).get_index() != i:
			_money_box.move_child(m[1], i)
	var na := Game.next_achievement()
	var na_txt := next_medal_text(na)
	var waiting := Game.unclaimed("ach")
	var done_txt := "%d of %d done" % [Game.achieved.size(), Game.achievements().size()]
	if waiting > 0:
		# The thing to act on is the bright value on the right.
		# A very narrow row (a fold's cover): the number alone, so the title fits.
		_ach_row.set_texts("Achievements", done_txt, str(waiting) if Kit.narrow() else "%d to claim" % waiting)
	else:
		var sub := na_txt if na_txt != "" else "All done"
		if Kit.narrow():
			sub = sub.trim_prefix("Next: ")   # a very narrow row (a fold's cover)
		_ach_row.set_texts("Achievements", sub, "%d/%d" % [Game.achieved.size(), Game.achievements().size()])
	var pend := Game.rebirth_pending()
	var free := Game.rbp_free()
	var sub := "Tree complete" if Game.tree_complete() else ("Ready: +%s points" % Game.group(pend)) if pend > 0 else ("Unlocks at %s net worth" % Game.money_short(Data.REBIRTH_MIN) if Game.rebirths() == 0 else "Next at %s net worth" % Game.money_short(Data.REBIRTH_MIN))
	var bank_sub := "Save and borrow"
	if not Game.loan().is_empty():
		bank_sub = "Loan: %s left" % Game.money_short(Game.loan_owed())
	elif Game.savings() > 0.0:
		bank_sub = "+%s an hour" % Game.money_short(Game.savings_per_hour())
	_bank_row.set_texts("Bank", bank_sub, Game.money_short(Game.savings()) if Game.savings() > 0.0 else "")
	_reb_row.set_texts("Rebirth", sub, ("%s to spend" % Game.group(free)) if free > 0 else "")
	var rt := rivals_text(Game.net_worth(), Game.rivals_beaten())
	_rival_row.set_texts("Rivals", rt[0], rt[1])
	_rec_row.set_texts("Records", "This run and all-time bests")


func _refresh_update() -> void:
	if Kit.desktop:
		_refresh_update_desk()
		return
	if _upd_card == null:
		return
	var show := Updater.has_update()
	_upd_card.visible = show
	if not show:
		return
	_upd_bar.get_parent().visible = Updater.state == Updater.State.DOWNLOADING
	_upd_bar.value = Updater.progress
	# The dot only while something waits for a tap (not mid-download).
	_upd_dot.visible = Updater.state != Updater.State.DOWNLOADING and Updater.state != Updater.State.INSTALLING
	# Short words: the button is compact, the title says what is happening.
	# The words come from the updater (the PC saves a file instead of installing).
	var tx := Updater.texts()
	_upd_title.text = tx[0]
	_upd_btn.text = tx[1]
	# The title gets all the room the action word doesn't need (170 kept
	# on phones; less on a fold's cover, so "Update ready" fits).
	var aw := UI.SEMI.get_string_size(_upd_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 28.0
	_upd_row.offset_right = -(170.0 if not Kit.narrow() else aw)


func _on_update_pressed() -> void:
	if Time.get_ticks_msec() - _upd_ms < 1000:
		return
	_upd_ms = Time.get_ticks_msec()
	Kit.haptic("medium")
	if Updater.state == Updater.State.FAILED:
		Updater.state = Updater.State.AVAILABLE
	Updater.start_update()
	_refresh_update()


static func whats_new_unseen() -> bool:
	## True until this version's What's new has been opened (the same
	## "seen_new" mark the old launch toast used).
	return String(Game.ui.get("seen_new", "")) != Data.RELEASE


static func caps_font(text: String) -> Font:
	## The display face is all capitals, so £3Qi would read "£3QI". Numbers
	## with a small letter (Qa, Qi, Sx, 1.2e18) use the body face instead.
	return UI.SEMI if text != text.to_upper() else UI.DISPLAY


static func rivals_text(nw: float, best: int) -> Array:
	## [sub, value] for the Rivals line. Passed and place both come from this
	## run's net worth, so "#31 of 31" never sits beside "30 passed".
	var live := 0
	for rv in Data.RIVALS:
		if nw >= float(rv[2]):
			live += 1
	var place := Data.RIVALS.size() - live + 1
	var sub := "%d passed" % live
	if best > live:
		sub = "%d passed · best ever %d" % [live, best]
	return [sub, "#%d of %d" % [place, Data.RIVALS.size() + 1]]


static func next_medal_text(na: Dictionary) -> String:
	## "Next: £1M crypto profit · 40%", or how to get it when the bar can't
	## say (0%), and the daily cap for golden suns ("Catch golden suns, up
	## to 4 a day").
	if na.is_empty():
		return ""
	var metric := ""
	for a in Game.achievements():
		if String(a["title"]) == String(na["title"]):
			metric = String(a["m"])
			break
	var pct := int(float(na["progress"]) * 100.0)
	var h := AchievementsPage.how(metric)
	if h != "" and (pct < 1 or metric == "suns"):
		return h   # an instruction reads on its own ("Next: " cut it to "...")
	return "Next: %s · %d%%" % [na["title"], pct]


static func _show_whats_new() -> void:
	Kit.tick()
	Game.ui["seen_new"] = Data.RELEASE
	# One short line each, no bullets (easier to read). On a short landscape
	# screen the text scrolls and the button stays pinned in view (Kit).
	Kit.sheet("What's new in %s" % Data.RELEASE, Data.whats_new_text(Kit.desktop), [{"text": "Done", "style": "primary"}])   # one-button sheets say Done (Backup, Report)



class MoneyBar extends Control:
	## One bar split by where your money is.
	const COLS := [UI.TEXT, UI.SUB, UI.GOLD, UI.FLASH, UI.DIM, UI.TRACK]   # six that stand apart on a card (shares were near-invisible teal)
	var parts: Array = []
	var cols: Array = []   # desktop: a colour per part (ProfilePage.ramp_cols), drawn biggest first

	func _init() -> void:
		custom_minimum_size = Vector2(0, 12)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_parts(p: Array, c: Array = []) -> void:
		parts = p
		cols = c
		queue_redraw()

	func _draw() -> void:
		var total := 0.0
		for v in parts:
			total += float(v)
		draw_rect(Rect2(Vector2.ZERO, size), UI.WINDOW)
		if total <= 0.0:
			return
		var order: Array = range(parts.size())
		if not cols.is_empty():
			order.sort_custom(func(a, b): return float(parts[a]) > float(parts[b]))
		var x := 0.0
		for i in order:
			var w := size.x * float(parts[i]) / total
			if w > 0.5:
				var c: Color = cols[i] if i < cols.size() else COLS[i % COLS.size()]
				draw_rect(Rect2(x, 0, maxf(1.0, w - (2.0 if not cols.is_empty() else 1.0)), size.y), c)
			x += w


const DESK_RAMP := [1.0, 0.76, 0.6, 0.48, 0.38, 0.3]


static func ramp_cols(vals: Array) -> Array:
	## Desktop data colours: one ramp of the text colour, brightest for the
	## biggest share and dimmer down the list, so a money or income mix never
	## brings in hues from outside the palette (the red stays the sun's).
	var order: Array = range(vals.size())
	order.sort_custom(func(a, b): return float(vals[a]) > float(vals[b]))
	var out: Array = []
	out.resize(vals.size())
	for k in range(order.size()):
		out[order[k]] = Color(UI.TEXT, DESK_RAMP[mini(k, DESK_RAMP.size() - 1)])
	return out


# ---- showcase ----------------------------------------------------------------

static func item_name(key: String) -> String:
	var parts := key.split(":")
	if parts.size() != 2:
		return key
	for c in Game.collections():
		if String(c["id"]) == parts[0]:
			var list: Array = c["items"]
			var i := int(parts[1])
			return String(list[i][0]) if i >= 0 and i < list.size() else key
	return key


func _fill_showcase() -> void:
	var keys: Array = Game.showcase()
	var sig := ",".join(keys)
	if sig == _show_sig:
		return
	_show_sig = sig
	for ch in _show_box.get_children():
		ch.queue_free()
	for i in range(Data.SHOWCASE_MAX):
		var slot := Button.new()
		slot.focus_mode = Control.FOCUS_NONE
		slot.custom_minimum_size = Vector2(0, 76)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			slot.add_theme_stylebox_override(st, UI.box(UI.RAISED, 12))
		slot.pressed.connect(_pick_showcase)
		Kit.press_fx(slot)
		_show_box.add_child(slot)
		if Kit.desktop:
			slot.custom_minimum_size = Vector2(72, 72)
			slot.tooltip_text = item_name(String(keys[i])) if i < keys.size() else "Add an item you own"
		if i < keys.size():
			var p := String(keys[i]).split(":")
			var art := ItemArt.new(p[0], int(p[1]), 52.0)
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			art.offset_left = 8
			art.offset_right = -8
			art.offset_top = 8
			art.offset_bottom = -8
			slot.add_child(art)
		else:
			# An empty slot is an outline, lighter than a filled one.
			var empty := UI.box(UI.PANEL, 12)
			empty.border_color = UI.track()
			empty.set_border_width_all(2)
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				slot.add_theme_stylebox_override(st, empty)
			var plus := Icon.new("plus", UI.sub(), 20.0)
			plus.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			plus.offset_left = -10
			plus.offset_top = -10
			plus.offset_right = 10
			plus.offset_bottom = 10
			slot.add_child(plus)


func _pick_showcase() -> void:
	## A sheet of everything you own; tap up to four, then Done.
	Kit.tick()
	var owned: Array = []
	for c in Game.collections():
		for i in range((c["items"] as Array).size()):
			var key := "%s:%d" % [c["id"], i]
			if Game.items.has(key):
				owned.append(key)
	if owned.is_empty():
		Kit.toast("Buy an item first (Items tab)")
		return
	var sel: Array = Game.showcase().duplicate()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var tiles := {}
	var paint := func():
		for k in tiles.keys():
			var on: bool = sel.has(k)
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				(tiles[k] as Button).add_theme_stylebox_override(st, _ring_box() if on else UI.box(UI.RAISED, 12))
	for key in owned:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = item_name(key)
		var p := String(key).split(":")
		var art := ItemArt.new(p[0], int(p[1]), 48.0)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_left = 10
		art.offset_right = -10
		art.offset_top = 10
		art.offset_bottom = -10
		b.add_child(art)
		b.pressed.connect(func():
			Kit.tick()
			if sel.has(key):
				sel.erase(key)
			elif sel.size() >= Data.SHOWCASE_MAX:
				Kit.toast("Four at most: tap one to take it off")
				return
			else:
				sel.append(key)
			paint.call())
		grid.add_child(b)
		tiles[key] = b
	paint.call()
	Kit.sheet("Showcase", "Pick up to four items to show on your profile.", [
		{"text": "Done", "style": "primary", "call": func():
			Game.set_showcase(sel)
			_show_sig = "-"
			refresh()},
		{"text": "Close", "style": "plain"},
	], true, grid)


static func _ring_box() -> StyleBoxFlat:
	var sb := UI.box(UI.RAISED, 12)
	sb.border_color = UI.TEXT
	sb.set_border_width_all(2)
	return sb


# ---- desktop (Kit.desktop) ----------------------------------------------------
# Profile on a computer: a list of views down the left (Overview, Achievements,
# Rivals, Records, Stats, Rebirth, then Bank, What's new and Settings) and the
# chosen view beside it. Overview is a dashboard of panels; the other views
# are the pages themselves, hosted here instead of the inspector, with their
# actions in Profile's header. The same pages still open in the inspector
# when something else pushes them (the status bar's next step).

const VIEWS := [
	["overview", "Overview", "profile"],
	["achievements", "Achievements", "trophy"],
	["rivals", "Rivals", "goal"],
	["records", "Records", "star"],
	["stats", "Stats", "stats"],
	["rebirth", "Rebirth", "sparkle"],
]
const SIDE_W := 232.0
static var desk_view := "overview"   # the view on show (kept while the game runs, not saved)
static var desk_range := 1           # the net worth chart's range: 0 1D, 1 1W, 2 All

var _side_rows := {}        # view or link -> SideRow
var _host: Control          # right of the list: the dashboard or a hosted page
var _hosted: Page
var _hosted_actions: Control   # the hosted page's header_right, shown in this header
var _dash: ScrollContainer
var _dcols: BoxContainer
var _dcol_a: VBoxContainer
var _dcol_b: VBoxContainer
var _d_worth: Label
var _d_change: Label
var _d_sub: Label
var _d_chart: StatsPage.HistoryChart
var _d_from: Label
var _d_tabs: DeskTabs
var _d_rank: Label
var _d_rank_bar: Meter
var _d_rank_next: Label
var _d_done: DeskPanel.Stat
var _d_done_bar: Meter
var _d_days: DeskPanel.Stat
var _d_level: DeskPanel.Stat
var _d_money: DeskTable
var _d_upd: PanelContainer
var _d_upd_title: Label
var _d_upd_sub: Label
var _d_upd_btn: Button
var _d_upd_bar: Meter
var _d_bests: Array = []   # [name label, value label] for three records
var _d_inc: DeskTable      # income by source
var _inc_dots := {}


func _build_desk() -> void:
	scroll.visible = false   # the list and the view lay themselves out
	var root := HBoxContainer.new()
	root.name = "DeskProfile"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_top = HEADER_H
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	# The list of views.
	var sm := MarginContainer.new()
	sm.custom_minimum_size.x = SIDE_W
	sm.add_theme_constant_override("margin_left", 0)
	sm.add_theme_constant_override("margin_right", 12)
	sm.add_theme_constant_override("margin_top", 4)
	sm.add_theme_constant_override("margin_bottom", 16)
	root.add_child(sm)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 2)
	sm.add_child(side)
	_side_m = sm
	for v in VIEWS:
		var r := SideRow.new(String(v[2]), String(v[1]))
		var key := String(v[0])
		r.pressed.connect(func():
			Kit.tick()
			_show_view(key))
		side.add_child(r)
		_side_rows[key] = r
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	side.add_child(gap)
	side.add_child(DeskUI.hairline())
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 8
	side.add_child(gap2)
	var bank := SideRow.new("home", "Bank")
	bank.set_tip("Savings and loans (opens beside this page)")
	bank.pressed.connect(func():
		Kit.tick()
		push_page.emit(BankPage.new()))
	side.add_child(bank)
	_side_rows["bank"] = bank
	var news := SideRow.new("info", "What's new")
	news.pressed.connect(func():
		_show_whats_new()
		refresh())
	side.add_child(news)
	_side_rows["new"] = news
	# (No Settings row: the sidebar keeps it, one click away on every page.)
	root.add_child(DeskUI.hairline(true))
	_host = Control.new()
	_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.clip_contents = true
	root.add_child(_host)
	_build_dash()
	Updater.state_changed.connect(_refresh_update)
	resized.connect(_fit_side)
	_fit_side()
	_show_view(desk_view)


var _side_m: MarginContainer


const SIDE_TIGHT_W := 176.0


func _fit_side() -> void:
	## The list of views keeps its names. With the inspector open beside
	## Profile (or a small window) it narrows and its values move into the
	## tooltips; only when even that leaves no room for the view does it fold
	## to icons, the names then in tooltips.
	if _side_m == null:
		return
	# The shared content rule: the gutter on the left, at most
	# Kit.DESK_CONTENT_MAX wide, like every other section.
	var root := _side_m.get_parent() as Control
	if root != null and size.x > 0.0:
		var sides := Kit.desk_sides(size.x, in_inspector())
		root.offset_left = sides.x
		root.offset_right = -sides.y
	var mode := 0
	if size.x > 0.0 and size.x < 560.0:
		mode = 2
	elif size.x > 0.0 and size.x < 900.0:
		mode = 1
	# The view beside the list keeps its own width: when it needs more room
	# than the list leaves (a table of records with the inspector open), the
	# list narrows a step further instead of the view being cut at the edge.
	if root != null and root.size.x > 0.0:
		var need := _view_min_w()
		while mode < 2 and root.size.x - [SIDE_W, SIDE_TIGHT_W, 64.0][mode] - 1.0 < need:
			mode += 1
	_side_m.custom_minimum_size.x = [SIDE_W, SIDE_TIGHT_W, 64.0][mode]
	for r in _side_m.get_child(0).get_children():
		if r is SideRow:
			(r as SideRow).set_mode(mode)


func _view_min_w() -> float:
	## The narrowest the view beside the list can be without cutting it:
	## a hosted page's own minimum, or the overview's widest panel in one
	## column (its two columns fold to one by themselves, see _fit_dash).
	if _hosted != null and is_instance_valid(_hosted):
		var sc: Control = _hosted.scroll if _hosted.scroll != null and _hosted.scroll.visible else _hosted
		return sc.get_combined_minimum_size().x
	if _dcols == null:
		return 0.0
	var w := _d_upd.get_combined_minimum_size().x if _d_upd.visible else 0.0
	for col in [_dcol_a, _dcol_b]:
		for k in (col as Control).get_children():
			if (k as Control).visible:
				w = maxf(w, (k as Control).get_combined_minimum_size().x)
	return w + 48.0   # the dashboard's side margins


func _fit_column() -> void:
	super()
	if Kit.desktop and header != null:
		# The title starts in line with the list of views, not a centred column.
		var sides := Kit.desk_sides(size.x, in_inspector())
		header.offset_left = sides.x
		header.offset_right = -sides.y


static func desk_fit(p: Page) -> void:
	## Desktop pages fill their area instead of a centred reading column:
	## 24 at the sides, 16 in the inspector.
	if p._margin == null:
		return
	var side := 16 if p.size.x > 0.0 and p.size.x < 640.0 else 24
	p._margin.add_theme_constant_override("margin_left", side)
	p._margin.add_theme_constant_override("margin_right", side)
	if p.header != null:
		p.header.offset_left = side
		p.header.offset_right = -side


func set_crumb(from: String, back := "none") -> void:
	## A hosted view keeps "Profile /" before its title.
	if Kit.desktop and back == "none" and from == "" and desk_view != "overview":
		from = "Profile"
	super(from, back)


func _show_view(v: String) -> void:
	## Shows one view beside the list: the dashboard, or a page hosted here.
	var known := false
	for it in VIEWS:
		if String(it[0]) == v:
			known = true
	if not known:
		v = "overview"
	desk_view = v
	if _hosted != null:
		_hosted.queue_free()
		_hosted = null
	if _hosted_actions != null:
		_hosted_actions.queue_free()
		_hosted_actions = null
	for k in _side_rows.keys():
		(_side_rows[k] as SideRow).set_on(k == v)
	_dash.visible = v == "overview"
	if v == "overview":
		set_title("Profile")
		set_crumb("", "none")
		refresh()
		_fit_side.call_deferred()
		return
	var p: Page
	match v:
		"achievements":
			p = AchievementsPage.new()
		"rivals":
			p = RivalsPage.new()
		"records":
			p = RecordsPage.new()
		"stats":
			p = StatsPage.new()
		_:
			p = RebirthPage.new()
	p.set_meta("hosted", true)
	_host.add_child(p)   # builds it
	_hosted = p
	p.push_page.connect(func(q: Control): push_page.emit(q))
	p.pop_page.connect(func(): _show_view("overview"))
	# Its header goes: Profile's header shows the title and its actions.
	if p.header != null:
		p.header.visible = false
		_hosted_actions = p.header_right
		p.header.remove_child(_hosted_actions)
		header_right.add_child(_hosted_actions)
	if p.has_method("desk_hosted"):
		p.call("desk_hosted")
	elif p.scroll != null:
		p.scroll.offset_top = 0.0
	set_title(String(p.title))
	set_crumb("Profile", "none")
	refresh()
	_fit_side.call_deferred()   # its width is known once it is built


func open_view(v: String) -> void:
	## Opens one of Profile's views (for the status bar's next step).
	_show_view(v)


func _build_dash() -> void:
	_dash = ScrollContainer.new()
	_dash.scroll_deadzone = 10   # (rule R2; a mouse never drags)
	_dash.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_dash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host.add_child(_dash)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 24)
	_dash.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	m.add_child(col)
	# A new version: one strip on top (the red dot is the page's one red).
	_d_upd = PanelContainer.new()
	var ub := UI.box(UI.PANEL, Kit.radius())
	ub.set_border_width_all(1)
	ub.border_color = UI.DESK_EDGE
	ub.content_margin_left = 16
	ub.content_margin_right = 12
	ub.content_margin_top = 10
	ub.content_margin_bottom = 10
	_d_upd.add_theme_stylebox_override("panel", ub)
	col.add_child(_d_upd)
	var uh := HBoxContainer.new()
	uh.add_theme_constant_override("separation", 12)
	_d_upd.add_child(uh)
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", UI.box(UI.RED, 4))
	dot.custom_minimum_size = Vector2(8, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	uh.add_child(dot)
	var uv := VBoxContainer.new()
	uv.add_theme_constant_override("separation", 0)
	uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uh.add_child(uv)
	_d_upd_title = UI.label("", Kit.fs_body(), UI.TEXT, true)
	_d_upd_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # never sets the page's width
	uv.add_child(_d_upd_title)
	_d_upd_sub = UI.label("", Kit.fs_caption(), UI.sub())
	_d_upd_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a narrow view (the inspector open) wraps it
	uv.add_child(_d_upd_sub)
	_d_upd_bar = Meter.new()
	_d_upd_bar.custom_minimum_size = Vector2(160, 20)
	_d_upd_bar.size_flags_horizontal = Control.SIZE_FILL
	_d_upd_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	uh.add_child(_d_upd_bar)
	_d_upd_btn = DeskUI.button("", "primary")
	_d_upd_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_d_upd_btn.pressed.connect(_on_update_pressed)
	uh.add_child(_d_upd_btn)
	# Two columns (one when narrow): worth and money on the left, rank and
	# showcase on the right.
	_dcols = BoxContainer.new()
	_dcols.add_theme_constant_override("separation", 16)
	col.add_child(_dcols)
	_dcol_a = VBoxContainer.new()
	_dcol_a.add_theme_constant_override("separation", 16)
	_dcol_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dcol_a.size_flags_stretch_ratio = 1.8
	_dcols.add_child(_dcol_a)
	_dcol_b = VBoxContainer.new()
	_dcol_b.add_theme_constant_override("separation", 16)
	_dcol_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dcols.add_child(_dcol_b)
	_host.resized.connect(_fit_dash)

	# Net worth, with its history.
	var wp := DeskPanel.new("Net worth")
	_dcol_a.add_child(wp)
	_d_tabs = DeskTabs.new(["1D", "1W", "All"], desk_range, ["The past 24 hours", "The past 7 days", "Since this run began"])
	_d_tabs.changed.connect(func(i: int):
		desk_range = i
		refresh())
	wp.header_right.add_child(_d_tabs)
	var wh := HBoxContainer.new()
	wh.add_theme_constant_override("separation", 16)
	wp.body.add_child(wh)
	_d_worth = UI.display("", 44)
	DeskUI.tip(_d_worth, "Everything you own at today's prices: companies, property, shares, coins, items, your home and cash, less any loan")
	wh.add_child(_d_worth)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 0)
	wv.size_flags_vertical = Control.SIZE_SHRINK_END
	wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # the room left of the figure (its lines wrap in it)
	wh.add_child(wv)
	_d_change = UI.label("", Kit.fs_body(), UI.TEXT, true)
	wv.add_child(_d_change)
	_d_sub = UI.label("", Kit.fs_caption(), UI.sub())
	_d_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a narrow view wraps it under the figure
	wv.add_child(_d_sub)
	_d_chart = StatsPage.HistoryChart.new(1)
	_d_chart.custom_minimum_size = Vector2(0, 200)
	wp.body.add_child(_d_chart)
	var ax := HBoxContainer.new()
	wp.body.add_child(ax)
	_d_from = UI.label("", Kit.fs_caption(), UI.sub())
	_d_from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ax.add_child(_d_from)
	ax.add_child(UI.label("Now", Kit.fs_caption(), UI.sub()))

	# Where the money is: one stacked bar, then a small table.
	var mp := DeskPanel.new("Where your money is", true)
	_dcol_a.add_child(mp)
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 16)
	bm.add_theme_constant_override("margin_right", 16)
	bm.add_theme_constant_override("margin_bottom", 4)
	mp.body.add_child(bm)
	_mbar = MoneyBar.new()
	bm.add_child(_mbar)
	_d_money = DeskTable.new([
		{"key": "kind", "title": "Kind"},
		{"key": "value", "title": "Value", "width": 120, "align": "right", "semibold": true, "tip": "What it would fetch today"},
		{"key": "share", "title": "Share", "width": 72, "align": "right"},
	], "value", false)
	_d_money.selectable = false
	_d_money.row_height = 36
	mp.body.add_child(_d_money)

	# Rank and how far through the game you are.
	var rp := DeskPanel.new("Rank")
	_dcol_b.add_child(rp)
	_d_rank = UI.label("", Kit.fs_figure() - 4, UI.TEXT, true)
	rp.body.add_child(_d_rank)
	_d_rank_bar = Meter.new()
	rp.body.add_child(_d_rank_bar)
	_d_rank_next = UI.label("", Kit.fs_caption(), UI.sub())
	_d_rank_next.clip_text = true
	_d_rank_next.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rp.body.add_child(_d_rank_next)
	rp.body.add_child(DeskUI.hairline())
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 16)
	rp.body.add_child(sr)
	_d_done = DeskPanel.Stat.new("Game done", "Medals, companies, property, items, the tree and more, all counted together")
	_d_done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sr.add_child(_d_done)
	_d_level = DeskPanel.Stat.new("Level")
	_d_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sr.add_child(_d_level)
	_d_days = DeskPanel.Stat.new("Days played", "Every day you open the game counts")
	_d_days.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sr.add_child(_d_days)
	_d_done_bar = Meter.new()
	rp.body.add_child(_d_done_bar)

	# Showcase: four items you own, picked by you.
	var sp := DeskPanel.new("Showcase")
	_dcol_b.add_child(sp)
	var edit := DeskUI.button("Edit", "plain", "Pick up to four items to show here")
	edit.pressed.connect(_pick_showcase)
	sp.header_right.add_child(edit)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	sp.body.add_child(g)
	_show_box = g

	# Bests: three records, the rest one click away.
	var bp := DeskPanel.new("Bests")
	_dcol_b.add_child(bp)
	var all := DeskUI.button("All records", "plain", "Every record, with the day it was set")
	all.pressed.connect(func():
		Kit.tick()
		_show_view("records"))
	bp.header_right.add_child(all)
	var bg := GridContainer.new()
	bg.columns = 2
	bg.add_theme_constant_override("h_separation", 16)
	bg.add_theme_constant_override("v_separation", 8)
	bp.body.add_child(bg)
	for i in range(3):
		var nl := UI.label("", Kit.fs_body(), UI.sub())
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bg.add_child(nl)
		var vl := UI.label("", Kit.fs_body(), UI.TEXT, true)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bg.add_child(vl)
		_d_bests.append([nl, vl])

	# Where income comes from: the top bar's Income split by source.
	var ip := DeskPanel.new("Income", true)
	_dcol_b.add_child(ip)
	var st := DeskUI.button("Stats", "plain", "Charts and every total")
	st.pressed.connect(func():
		Kit.tick()
		_show_view("stats"))
	ip.header_right.add_child(st)
	_d_inc = DeskTable.new([
		{"key": "src", "title": "Source", "min": 90},
		{"key": "rate", "title": "Income/h", "width": 96, "align": "right", "semibold": true},
		{"key": "share", "title": "Share", "width": 56, "align": "right"},
	], "rate", false)
	_d_inc.selectable = false
	_d_inc.row_height = 36
	ip.body.add_child(_d_inc)
	DeskUI.tip(ip, "Companies, rent and dividends add up to the Income in the top bar; mining pays in coins on top")
	_fit_dash()


func _fit_dash() -> void:
	## Two columns when the view has the room, else one.
	if _dcols == null or _host == null:
		return
	var one := _host.size.x > 0.0 and _host.size.x < 820.0
	if _dcols.vertical != one:
		_dcols.vertical = one
	# A tall window: the chart takes some of the height, not an empty bottom.
	if _d_chart != null and _host.size.y > 0.0:
		_d_chart.custom_minimum_size.y = roundf(clampf(_host.size.y * 0.3, 200.0, 420.0))


func _refresh_desk() -> void:
	if _host == null:
		return
	_refresh_side()
	if desk_view != "overview":
		return
	var nw := Game.net_worth()
	_d_worth.text = Game.money_short(nw)
	_d_worth.add_theme_font_override("font", caps_font(_d_worth.text))
	_d_chart.span = StatsPage.RANGES[desk_range]
	_d_chart.queue_redraw()
	_d_from.text = _d_chart.start_text()
	var first := _d_chart.first_value()
	var d := nw - first
	if _d_chart.has_span() and absf(d) >= 0.005 * maxf(first, 1.0):
		var pct := (" (%s%s%%)" % ["+" if d >= 0.0 else "-", Game.group(int(round(absf(d) / first * 100.0)))]) if first > 0.0 else ""
		_d_change.text = ("+" if d >= 0.0 else "-") + Game.money_short(absf(d)) + pct
		_d_change.add_theme_color_override("font_color", UI.UP if d >= 0.0 else UI.DOWN)
	else:
		_d_change.text = "No change yet"
		_d_change.add_theme_color_override("font_color", UI.sub())
	_d_sub.text = ["Over the past day", "Over the past week", "Since this run began"][desk_range] + "  ·  %s taps" % Game.group(Game.taps)
	var rk: Dictionary = Game.rank_title()
	_d_rank.text = String(rk["title"])
	var top := String(rk["next_title"]) == ""
	_d_rank_bar.visible = not top
	_d_rank_bar.set_value(float(rk["progress"]))
	_d_rank_next.text = ("Next: %s at %s net worth" % [rk["next_title"], Game.money_short(float(rk["next_at"]))]) if not top else "The top rank"
	DeskUI.tip(_d_rank_bar, "" if top else "%d%% of the way to %s (counted in powers of ten)" % [int(float(rk["progress"]) * 100.0), rk["next_title"]])
	var c := clampf(Game.completion(), 0.0, 1.0)
	_d_done.set_value("%d%%" % int(c * 100.0))
	_d_done_bar.set_value(c)
	_d_level.set_value(str(Game.level))
	var nd := Game.next_days_milestone()
	_d_days.set_value(Game.group(Game.days_played()))
	_d_days.tooltip_text = ("Every day you open the game counts. Next reward on day %d" % nd) if nd > 0 else "Every day you open the game counts. Every milestone reached"
	# Money: the same parts and colours as the phone's list.
	var vals := {
		"biz": Game.business_value(), "props": Game.props_value(), "shares": Game.book_value(Game.shares),
		"coins": Game.book_value(Game.coins), "items": Game.items_value() + Game.home_value(), "cash": Game.cash,
	}
	var tips := {"biz": "What your companies would sell for", "props": "Your buildings at today's prices",
		"shares": "Your shares at today's prices", "coins": "Your coins at today's prices, locked ones too",
		"items": "Collections and your home", "cash": "Money in hand (a loan can take it below zero)"}
	var parts: Array = []
	var total := 0.0
	for p in PARTS:
		var v := maxf(0.0, float(vals[p[0]]))
		parts.append(v)
		total += v
	var dcols := ramp_cols(parts)
	_mbar.set_parts(parts, dcols)
	var rows: Array = []
	for i in range(PARTS.size()):
		var key := String(PARTS[i][0])
		var v := float(vals[key])
		var share := maxf(0.0, v) / total if total > 0.0 else 0.0
		rows.append({"id": key, "lead": _money_dot(i, dcols[i]),
			"cells": {"kind": String(PARTS[i][1]), "value": Game.money_short(v), "share": "%d%%" % roundi(share * 100.0)},
			"sort": {"kind": i, "value": v, "share": share}, "tip": String(tips[key])})
	_d_money.set_rows(rows)
	var recs: Array = Game.records()
	for i in range(_d_bests.size()):
		var rec: Array = recs[i]
		var v := float(rec[1])
		(_d_bests[i][0] as Label).text = String(rec[0])
		(_d_bests[i][1] as Label).text = RecordsPage.value_text(v, String(rec[3])) if v > 0.0 else "Not yet"
	_refresh_income()
	_fill_showcase()
	_refresh_update()


func _refresh_income() -> void:
	var parts: Array = StatsPage.IncomeMix.parts()
	var vals: Array = []
	var total := 0.0
	for pt in parts:
		vals.append(maxf(0.0, float(pt[1])))
		total += maxf(0.0, float(pt[1]))
	var dcols := ramp_cols(vals)
	var rows: Array = []
	for i in range(parts.size()):
		var v: float = vals[i]
		if not _inc_dots.has(i):
			var holder := CenterContainer.new()
			holder.custom_minimum_size = Vector2(10, 0)
			var dot := Panel.new()
			dot.custom_minimum_size = Vector2(10, 10)
			holder.add_child(dot)
			_inc_dots[i] = holder
		var d := (_inc_dots[i] as Control).get_child(0) as Panel
		if d.get_meta("c", Color.TRANSPARENT) != dcols[i]:
			d.set_meta("c", dcols[i])
			d.add_theme_stylebox_override("panel", UI.box(dcols[i], 5))
		rows.append({"id": "i%d" % i, "lead": _inc_dots[i], "dim": v <= 0.0,
			"cells": {"src": String(parts[i][0]), "rate": StatsPage.per_h(v), "share": "%d%%" % roundi(v / total * 100.0) if total > 0.0 else "0%"},
			"sort": {"src": i, "rate": v, "share": v}})
	_d_inc.set_rows(rows)


var _dots := {}


func _money_dot(i: int, c: Color) -> Control:
	## The colour key before each kind (made once, reused by the table; its
	## shade follows the part's place in the ramp).
	if not _dots.has(i):
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(10, 0)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(10, 10)
		holder.add_child(dot)
		_dots[i] = holder
	var d := (_dots[i] as Control).get_child(0) as Panel
	if d.get_meta("c", Color.TRANSPARENT) != c:
		d.set_meta("c", c)
		d.add_theme_stylebox_override("panel", UI.box(c, 5))
	return _dots[i]


func _refresh_side() -> void:
	var waiting := Game.unclaimed("ach")
	(_side_rows["achievements"] as SideRow).set_value("%d to claim" % waiting if waiting > 0 else "%d/%d" % [Game.achieved.size(), Game.achievements().size()], waiting > 0)
	var rt := rivals_text(Game.net_worth(), Game.rivals_beaten())
	(_side_rows["rivals"] as SideRow).set_value(String(rt[1]).get_slice(" ", 0))
	var pend := Game.rebirth_pending()
	var free := Game.rbp_free()
	var rv := ""
	if RebirthPage.tree_complete():
		rv = "Done"
	elif pend > 0:
		rv = "+%s ready" % Game.group(pend)
	elif free > 0:
		rv = "%s RBP" % Game.group(free)
	(_side_rows["rebirth"] as SideRow).set_value(rv, pend > 0)
	(_side_rows["bank"] as SideRow).set_value(Game.money_short(Game.savings()) if Game.savings() > 0.0 else "")
	var nr := _side_rows["new"] as SideRow
	nr.set_value("v" + Updater.current_version())
	nr.set_dot(whats_new_unseen())
	var na := next_medal_text(Game.next_achievement())
	(_side_rows["achievements"] as SideRow).set_tip(na if na != "" else "Every medal done")
	(_side_rows["rivals"] as SideRow).set_tip(String(rt[0]))
	var sub := "Tree complete" if RebirthPage.tree_complete() else ("Ready: +%s points" % Game.group(pend)) if pend > 0 else ("Unlocks at %s net worth" % Game.money_short(Data.REBIRTH_MIN) if Game.rebirths() == 0 else "Next at %s net worth" % Game.money_short(Data.REBIRTH_MIN))
	(_side_rows["rebirth"] as SideRow).set_tip(sub)


func _refresh_update_desk() -> void:
	if _d_upd == null:
		return
	var show := Updater.has_update()
	_d_upd.visible = show
	if not show:
		return
	var tx := Updater.texts()
	_d_upd_title.text = tx[0]
	_d_upd_btn.text = tx[1]
	var dl := Updater.state == Updater.State.DOWNLOADING
	_d_upd_bar.visible = dl
	_d_upd_bar.set_value(Updater.progress)
	_d_upd_sub.text = "Version %s is out (you have %s). Your save carries over." % [Updater.latest_version, Updater.current_version()]


class SideRow extends Button:
	## One line in Profile's list of views: icon, name, a quiet value on the
	## right (bright when it asks for a click), a red dot when something is new.
	var _ic: Icon
	var _name: Label
	var _val: Label
	var _dot: Panel
	var _on := false
	var _tip := ""
	var _compact := false
	var _mode := 0
	var _bright := false
	var _new := false

	func _init(icon: String, text_: String) -> void:
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0, 36)
		set_meta("own_hover", true)
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 12
		h.offset_right = -10
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		_ic = Icon.new(icon, UI.sub(), 18.0)
		_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(_ic)
		_name = UI.label(text_, Kit.fs_body(), UI.sub())
		_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(_name)
		_dot = Panel.new()
		_dot.add_theme_stylebox_override("panel", UI.box(UI.RED, 3))
		_dot.custom_minimum_size = Vector2(6, 6)
		_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dot.visible = false
		h.add_child(_dot)
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(sp)
		_val = UI.label("", Kit.fs_caption(), UI.sub())
		_val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_val.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(_val)
		mouse_entered.connect(func(): _paint(true))
		mouse_exited.connect(func(): _paint(false))
		set_on(false)

	func set_on(on: bool) -> void:
		_on = on
		var base := UI.box(UI.SELECTED if on else Color(0, 0, 0, 0), 6)
		for st in ["normal", "focus", "disabled"]:
			add_theme_stylebox_override(st, base)
		add_theme_stylebox_override("hover", UI.box(Color(UI.TEXT, 0.14) if on else UI.HOVER, 6))   # the chosen one lifts too
		add_theme_stylebox_override("pressed", UI.box(UI.SELECTED, 6))
		_paint(false)

	func _paint(hover: bool) -> void:
		var c: Color = UI.TEXT if _on or hover else UI.sub()
		_name.add_theme_color_override("font_color", c)
		_name.add_theme_font_override("font", UI.SEMI if _on else UI.REG)
		_ic.set_style(c, _on)

	func set_value(t: String, bright := false) -> void:
		_val.text = t
		_bright = bright
		_paint_tip()
		_val.add_theme_color_override("font_color", UI.TEXT if bright else UI.sub())
		_paint_dot()

	func set_dot(on: bool) -> void:
		_new = on
		_paint_dot()

	func _paint_dot() -> void:
		## The red "ready" dot: something new, or (value hidden) something to
		## claim or spend.
		_dot.visible = _new or (_bright and _mode > 0)

	func set_tip(t: String) -> void:
		_tip = t
		_paint_tip()

	func set_compact(on: bool) -> void:
		## Icons only (the name and value move into the tooltip).
		set_mode(2 if on else 0)

	func set_mode(m: int) -> void:
		## 0 name and value, 1 the name (the value in the tooltip), 2 the icon
		## alone (name and value in the tooltip).
		_mode = m
		_compact = m == 2
		_name.visible = m < 2
		_val.visible = m == 0
		_paint_tip()
		_paint_dot()

	func _paint_tip() -> void:
		var v := _val.text
		if _mode == 2:
			tooltip_text = _name.text + ((" · " + v) if v != "" else "") + (("\n" + _tip) if _tip != "" else "")
		elif _mode == 1 and v != "":
			tooltip_text = v + (("\n" + _tip) if _tip != "" else "")
		else:
			tooltip_text = _tip


class DeskTabs extends PanelContainer:
	## A small set of choices for a desktop header or panel (1D 1W All; All,
	## Shares, Crypto): the chosen one filled, the rest quiet.
	signal changed(index: int)
	var index := 0
	var _btns: Array = []

	func _init(labels: Array, start := 0, tips: Array = []) -> void:
		index = start
		var sb := UI.box(Color(0, 0, 0, 0), 8, 2, 2)
		sb.set_border_width_all(1)
		sb.border_color = UI.DESK_LINE
		add_theme_stylebox_override("panel", sb)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 2)
		add_child(h)
		for i in range(labels.size()):
			var b := Button.new()
			b.text = String(labels[i])
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(36, Kit.ctrl_h() - 4)
			b.add_theme_font_override("font", UI.SEMI)
			b.add_theme_font_size_override("font_size", Kit.fs_secondary())
			b.set_meta("own_hover", true)
			if i < tips.size():
				b.tooltip_text = String(tips[i])
			var k := i
			b.pressed.connect(func():
				if k != index:
					Kit.tick()
					select(k)
					changed.emit(k))
			h.add_child(b)
			_btns.append(b)
		_paint()

	func select(i: int) -> void:
		index = clampi(i, 0, _btns.size() - 1)
		_paint()

	func _paint() -> void:
		for i in range(_btns.size()):
			var b: Button = _btns[i]
			var on := i == index
			var base := UI.box(UI.SELECTED if on else Color(0, 0, 0, 0), 6, 10, 0)
			for st in ["normal", "focus", "disabled"]:
				b.add_theme_stylebox_override(st, base)
			b.add_theme_stylebox_override("hover", UI.box(Color(UI.TEXT, 0.14) if on else UI.HOVER, 6, 10, 0))
			b.add_theme_stylebox_override("pressed", UI.box(UI.SELECTED, 6, 10, 0))
			for k in ["font_color", "font_focus_color", "font_disabled_color"]:
				b.add_theme_color_override(k, UI.TEXT if on else UI.sub())
			for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
				b.add_theme_color_override(k, UI.TEXT)


class Meter extends Control:
	## A thin progress bar for desktop panels and table cells, with an
	## optional caption at its right end ("12,480 / 50,000").
	var value := 0.0
	var text := ""
	var fill: Color = UI.TEXT
	var thick := 4.0   # the bar's height (Achievements uses 6)

	func _init() -> void:
		custom_minimum_size = Vector2(0, 8)
		mouse_filter = Control.MOUSE_FILTER_PASS   # tooltips show
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		resized.connect(queue_redraw)

	func set_value(v: float, t := "", c: Color = UI.TEXT) -> void:
		v = clampf(v, 0.0, 1.0)
		if is_equal_approx(v, value) and t == text and c == fill:
			return
		value = v
		text = t
		fill = c
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var fs := Kit.fs_caption()
		if text != "":
			var tw := UI.REG.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(UI.REG, Vector2(w - tw, size.y * 0.5 + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.sub())
			w = maxf(0.0, w - tw - 12.0)
		var y := floorf(size.y * 0.5 - thick * 0.5)
		draw_rect(Rect2(0, y, w, thick), UI.track())
		if value > 0.0:
			draw_rect(Rect2(0, y, maxf(2.0, w * value), thick), fill)
