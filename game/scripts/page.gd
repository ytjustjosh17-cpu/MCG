class_name Page
extends Control
## Scrolling page with a large title, optional back button and a column of content.
## Pages ask the root to push or pop detail pages.

signal push_page(page: Control)
signal pop_page

var title := ""
var scroll: ScrollContainer
var body: VBoxContainer
var _title_label: Label


func _init(t := "", _back := false) -> void:   # _back: pushed pages pass true (rule R10)
	title = t


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	scroll = ScrollContainer.new()
	scroll.scroll_deadzone = 10  # a finger wobbling on a tap is not a scroll
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(scroll)
	var bar := scroll.get_v_scroll_bar()
	bar.value_changed.connect(_on_scrolled)
	bar.changed.connect(_on_scroll_range)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_top", 4)
	scroll.add_child(margin)
	_margin = margin
	_fit_column()
	scroll.resized.connect(func():
		_window_changed()
		_fit_column())
	Kit.layout_changed.connect(func(_l: bool):
		_window_changed()
		_fit_column()
		if body != null and is_visible_in_tree():
			refresh())   # texts that depend on the room (Kit.narrow())
	Kit.layout_changed.connect(func(_l: bool):
		_apply_split())
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	margin.add_child(body)
	# Back lives in the bottom bar now (main.gd), so every page starts with the same gap.
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 48)   # room for the cash pill at the top right
	body.add_child(gap)
	if title != "":
		_title_label = UI.display(title, 40)
		_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(_title_label)
	build()
	_apply_split()
	_fit_column()   # the title exists now: give it its landscape size
	Game.changed.connect(_on_changed)
	visibility_changed.connect(func():
		if is_visible_in_tree():
			refresh())
	refresh()


const REFRESH_MS := 250   # pages redraw at most 4 times a second (battery)
var _last_refresh_ms := -100000
var _refresh_queued := false


func _on_changed() -> void:
	if not is_visible_in_tree():
		return
	var t := Time.get_ticks_msec()
	if t - _last_refresh_ms >= REFRESH_MS:
		_last_refresh_ms = t
		refresh()
	elif not _refresh_queued:
		# Catch the last change too, a moment later.
		_refresh_queued = true
		get_tree().create_timer(float(REFRESH_MS - (t - _last_refresh_ms)) / 1000.0).timeout.connect(func():
			_refresh_queued = false
			if is_instance_valid(self) and is_visible_in_tree():
				_last_refresh_ms = Time.get_ticks_msec()
				refresh())


func build() -> void:
	pass


var _margin: MarginContainer
var wide := false   # opt-in: use the page's full width instead of the reading column (e.g. the rebirth tree)
## Opt-in: a smaller 28 px title when the window is short (a phone held
## sideways), so the first card shows sooner.
var compact_title_land := false
## Opt-in two columns when the page area is wide (Kit.wide): nodes passed to
## pin_left() (and the title) stand in a fixed column on the left while the
## rest scrolls on the right. One column: they go back to their places.
const LAND_LEFT_W := 250.0    # the left column on a phone held sideways
const WIDE_LEFT_W := 320.0    # and on bigger screens
var _left_nodes: Array = []   # [Control, index in body]
var _left_box: VBoxContainer


static func left_width() -> float:
	return LAND_LEFT_W if Kit.short else WIDE_LEFT_W


func _fit_column() -> void:
	## Side margins from Kit.margin(); on a wide page area the column is
	## centred and at most Kit.column_max() wide. With the bottom bar the
	## content keeps room for it at the end; with the rail it needs little.
	if _margin == null:
		return
	var side := Kit.margin()
	if scroll != null and not _split_on():
		# A `wide` page still stops at the widest content for its columns
		# (1040 for two, 1400 for three), except on a phone held sideways.
		var most := Kit.column_max()
		if wide:
			most = INF if Kit.short else float(Kit.COLS_MAX[clampi(Kit.cols, 1, 3) - 1])
		side = maxf(side, (scroll.size.x - most) * 0.5)
	_margin.add_theme_constant_override("margin_left", int(side))
	_margin.add_theme_constant_override("margin_right", int(side))
	_margin.add_theme_constant_override("margin_bottom", 24 if Kit.rail else 104)
	if _title_label != null and compact_title_land:   # opt-in only: other pages size their own titles
		_title_label.add_theme_font_size_override("font_size", 28 if Kit.short else 40)
	if _left_box != null and _left_box.visible:
		_left_box.size = Vector2(left_width(), maxf(0.0, size.y - 16.0))


func _split_on() -> bool:
	return _left_box != null and _left_box.visible


func pin_left(n: Control) -> void:
	## Opt-in two columns when wide (call from build()). The title joins
	## the left column automatically.
	if _title_label != null and _left_nodes.is_empty():
		_left_nodes.append([_title_label, -1])
	_left_nodes.append([n, -1])


func _apply_split() -> void:
	if _left_nodes.is_empty() or body == null:
		return
	var split: bool = Kit.wide
	if split and _left_box == null:
		_left_box = VBoxContainer.new()
		_left_box.add_theme_constant_override("separation", 12)
		_left_box.clip_contents = true
		add_child(_left_box)
	if split:
		for it in _left_nodes:
			var n: Control = it[0]
			if n.get_parent() == body:
				it[1] = n.get_index()
				body.remove_child(n)
				_left_box.add_child(n)
		_left_box.visible = true
		_left_box.position = Vector2(Kit.margin(), 8)
		_left_box.size = Vector2(left_width(), size.y - 16.0)
		scroll.offset_left = left_width() + Kit.margin() + 8.0
	else:
		# Back into the one column, each at its old place (lowest first).
		var back: Array = _left_nodes.duplicate()
		back.sort_custom(func(a, b): return int(a[1]) < int(b[1]))
		for it in back:
			var n: Control = it[0]
			if _left_box != null and n.get_parent() == _left_box:
				_left_box.remove_child(n)
				body.add_child(n)
				if int(it[1]) >= 0:
					body.move_child(n, mini(int(it[1]), body.get_child_count() - 1))
		if _left_box != null:
			_left_box.visible = false
		scroll.offset_left = 0.0
	_fit_column()


func refresh() -> void:
	pass


# ---- keeping the scroll position across window changes ------------------------
# A window change (turn, fold, split screen, moving into the detail pane) can
# shrink the scroll range so far that the position is clamped, even to 0
# when the page fits. The page remembers where the player had it and goes
# back there when the range grows again.
var _scroll_wish := 0.0
var _resized_ms := -100000   # when the window (not the content) last changed
const KEEP_MS := 1500        # how long after a window change a clamp is not the player's doing


func _window_changed() -> void:
	_resized_ms = Time.get_ticks_msec()


func _just_resized() -> bool:
	return Time.get_ticks_msec() - _resized_ms < KEEP_MS


func _scroll_end() -> float:
	var bar := scroll.get_v_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)


func _on_scrolled(v: float) -> void:
	# Pushed to the end and below the wish: the range shrank, not the player.
	if _just_resized() and v < _scroll_wish and v >= _scroll_end() - 1.0:
		return
	_scroll_wish = v


func _on_scroll_range() -> void:
	if not _just_resized():
		return
	var v := scroll.get_v_scroll_bar().value
	if _scroll_wish > v + 0.5 and _scroll_end() > v + 0.5:
		scroll.scroll_vertical = int(minf(_scroll_wish, _scroll_end()))


func scroll_wish() -> int:
	## Where the player last scrolled to (main.gd restores it after a move).
	return int(_scroll_wish)


# ---- helpers for subclasses ------------------------------------------------

func card(parent: Control = null, radius := 16) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(UI.PANEL, radius))
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	(parent if parent else body).add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pc.add_child(v)
	return v


func padded(parent: Control, pad := 16, gap := 8) -> VBoxContainer:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, pad)
	parent.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	m.add_child(v)
	return v


func section(text: String, right := "") -> Label:
	var h := HBoxContainer.new()
	body.add_child(h)
	var l := UI.label(text, 17, UI.TEXT, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var r := UI.label(right, 13, UI.SUB)
	h.add_child(r)
	return r


func separator(parent: Control, indent := 16) -> void:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", indent)
	parent.add_child(m)
	var line := ColorRect.new()
	line.color = UI.RAISED
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(line)


func button(text: String, primary := true, call: Callable = Callable()) -> Button:
	var b := UI.pill(text, UI.TEXT if primary else Color(0, 0, 0, 0), UI.INK if primary else UI.TEXT, 17, 24)
	if not primary:
		UI.paint_outline(b, UI.TEXT, 24)
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if call.is_valid():
		b.pressed.connect(func():
			if b.get_meta("blocked", false):
				Motion.shake(b)
				return
			Kit.tick()
			call.call())
	Kit.press_fx(b)
	return b


static func set_enabled(b: Button, on: bool, primary := true) -> void:
	## Greyed out but still tappable, so a tap can say "not yet" with a shake.
	b.disabled = false
	b.set_meta("blocked", not on)
	if on and primary:
		UI.paint(b, UI.TEXT, UI.INK, 24)
	elif on:
		UI.paint_outline(b, UI.TEXT, 24)
	else:
		UI.paint_off(b, 24)


func entered() -> void:
	## Called when this page slides in; content arrives in order.
	Motion.enter_stagger(body.get_children())
