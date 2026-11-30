class_name DeskTopBar
extends Control
## The desktop status bar (Kit.desktop): always in view above the page.
## Cash (big), income per hour, net worth and level on the left; the next
## step on the right, which opens where you can do it. Every figure has a
## tooltip with the detail. Redraws at most 4 times a second.

signal next_pressed(target: String)

var cash: DeskPanel.Stat
var income: DeskPanel.Stat
var worth: DeskPanel.Stat
var level: DeskPanel.Stat
var _lv_bar: ColorRect
var _lv_fill: ColorRect
var _next: Button
var _next_l: Label
var _next_target := ""
var _last_ms := -100000
var _queued := false
var _next_key := ""
var _chev: Icon


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var edge := ColorRect.new()
	edge.color = UI.DESK_LINE
	edge.anchor_top = 1.0
	edge.anchor_right = 1.0
	edge.anchor_bottom = 1.0
	edge.offset_top = -1.0
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(edge)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 24
	row.offset_right = -16
	row.offset_bottom = -1
	row.add_theme_constant_override("separation", 32)
	add_child(row)
	cash = DeskPanel.Stat.new("Cash", "What you can spend now", true, 22)
	cash.name = "Cash"
	row.add_child(cash)
	income = DeskPanel.Stat.new("Income", "")
	row.add_child(income)
	worth = DeskPanel.Stat.new("Net worth", "Cash, chips, savings, companies, shares, coins, property, items and home, less loans")
	row.add_child(worth)
	level = DeskPanel.Stat.new("Level", "")
	row.add_child(level)
	_lv_bar = ColorRect.new()
	_lv_bar.color = UI.TRACK
	_lv_bar.custom_minimum_size = Vector2(56, 3)
	_lv_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level.add_child(_lv_bar)
	_lv_fill = ColorRect.new()
	_lv_fill.color = UI.TEXT
	_lv_fill.size = Vector2(0, 3)
	_lv_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lv_bar.add_child(_lv_fill)
	var spring := Control.new()
	spring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spring)
	# The next step: quiet words and a chevron; a click goes there.
	_next = Button.new()
	_next.name = "NextStep"
	_next.focus_mode = Control.FOCUS_NONE
	_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next.custom_minimum_size = Vector2(0, 32)
	_next.set_meta("own_hover", true)
	_next.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_next.add_theme_stylebox_override("hover", UI.box(UI.HOVER, 8))
	_next.add_theme_stylebox_override("pressed", UI.box(UI.SELECTED, 8))
	_next.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	_next.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_next.pressed.connect(func():
		if _next_target != "":
			Kit.tick()
			next_pressed.emit(_next_target))
	row.add_child(_next)
	var nh := HBoxContainer.new()
	nh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nh.offset_left = 10
	nh.offset_right = -6
	nh.add_theme_constant_override("separation", 6)
	nh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next.add_child(nh)
	var cap := UI.label("Next", 12, UI.SUB)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.size_flags_vertical = Control.SIZE_FILL
	nh.add_child(cap)
	_next_l = UI.label("", 13, UI.TEXT, true)
	_next_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next_l.size_flags_vertical = Control.SIZE_FILL
	_next_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_l.clip_text = true
	_next_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nh.add_child(_next_l)
	_chev = Icon.new("chevron", UI.SUB, 14.0)
	_chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nh.add_child(_chev)
	Game.changed.connect(_on_changed)
	resized.connect(func():
		_next_key = ""
		refresh())
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(refresh)
	add_child(t)
	refresh()


func _on_changed() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_ms >= 250:
		_last_ms = now
		refresh()
	elif not _queued:
		_queued = true
		get_tree().create_timer(0.26).timeout.connect(func():
			_queued = false
			refresh())


func cash_center() -> Vector2:
	## Where flying money lands (Kit.cash_target).
	return cash.val.get_global_rect().get_center()


func refresh() -> void:
	cash.set_value(Game.cash_text(Game.cash))
	income.set_value(Game.money_short(Game.income_per_hour) + "/h")
	income.tooltip_text = "Income per hour now: %s" % Game.money_short(Game.income_per_hour)
	worth.set_value(Game.money_short(Game.net_worth()))
	level.set_value(str(Game.level))
	var p := Game.level_progress()
	_lv_fill.size = Vector2(_lv_bar.size.x * p, 3)
	if Game.level >= Data.MAX_LEVEL:
		level.tooltip_text = "Top level"
	else:
		level.tooltip_text = "Level %d. Level up for %s on Earn" % [Game.level + 1, Game.money_short(Game.level_cost())]
	var st: Dictionary = Game.next_step()
	var kind := String(st.get("kind", ""))
	var txt := String(st.get("text", ""))
	var tg := String(st.get("target", ""))
	if kind == "wait" and is_inf(float(st.get("wait_s", 0.0))):
		tg = ""
	var key := "%s|%s|%s|%s" % [txt, tg, kind, cash.val.text.length()]
	if key == _next_key:
		return   # nothing to measure again (this runs 4 times a second)
	_next_key = key
	_next_target = tg
	_next.visible = txt != ""
	_next_l.text = txt
	_next.tooltip_text = txt + ("" if tg == "" else "\nClick to go there")
	_next.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if tg != "" else Control.CURSOR_ARROW
	_next_l.add_theme_color_override("font_color", UI.TEXT if kind != "hint" and kind != "" else UI.SUB)
	_chev.visible = tg != ""
	_fit()


func _fit() -> void:
	## The next step is as wide as its words, at most what the figures leave
	## (and 460); it sits at the right end of the bar.
	if _next == null:
		return
	var used := 24.0 + 16.0
	for c in [cash, income, worth, level]:
		used += (c as Control).get_combined_minimum_size().x + 32.0
	var room := minf(size.x - used - 32.0, 460.0)
	var words := UI.SEMI.get_string_size(_next_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var want := 10.0 + UI.REG.get_string_size("Next", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 6.0 + words + 6.0 + 14.0 + 10.0
	_next.custom_minimum_size.x = clampf(want, 0.0, maxf(room, 0.0))
	_next.visible = _next.visible and room >= 160.0
