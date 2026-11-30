class_name Plain
extends RefCounted
## Quiet ways to show a price or a second action, so a screen keeps one
## filled shape (its main action) and everything else reads as text.


static func price(r: Row, text: String, color: Color = UI.TEXT) -> void:
	## A row's value as plain right-aligned text: semibold, no fill. The whole
	## row stays the tap target. TEXT when you can pay, SUB when you can't.
	var l := r.value_l
	l.text = text
	var key := "bold|%s" % color.to_html()
	if l.get_meta("look", "") != key:
		l.set_meta("look", key)
		l.remove_theme_stylebox_override("normal")
		l.add_theme_color_override("font_color", color)
		l.add_theme_font_override("font", UI.SEMI)
		l.add_theme_font_size_override("font_size", 15)


static func outline(b: Button, radius := 24) -> void:
	## A second action as a 1 px outline with no fill, beside a filled main one.
	UI.paint_outline(b, UI.TEXT, radius)


const TWO_COL_MIN := 660.0   # page content a two-column page needs (about 320 a column)


static func two_cols(min_content := TWO_COL_MIN) -> bool:
	## Two columns for a page whose cards need room: the page area is wide
	## (Kit.wide) and its content, less the side margins, fits both. A 600
	## unit area already counts as wide, but rows with long prices need more.
	return Kit.wide and Kit.page_width() - 2.0 * Kit.margin() >= min_content


# ---- desktop helpers (Kit.desktop) -------------------------------------------
# Small parts the Invest, Bank and Items pages share on a computer. Phones
# never build them.


static func desk_fit(p: Page, most := 1680.0) -> void:
	## Desktop section pages lay out from their own width (Kit.page_width()
	## gives the narrower side while the inspector is open): 24 at the sides,
	## centred past `most`, the header lined up with the content.
	if p._margin == null or p.scroll == null:
		return
	var side := maxf(24.0, (Kit.main_width() - most) * 0.5)
	p._margin.add_theme_constant_override("margin_left", int(side))
	p._margin.add_theme_constant_override("margin_right", int(side))
	p._margin.add_theme_constant_override("margin_bottom", 32)
	if p.header != null:
		p.header.offset_left = side
		p.header.offset_right = -side


static func desk_width(most := 1680.0) -> float:
	## The content width of a desktop section page (desk_fit's margins). Read
	## from the frame, not the page's own size: a ScrollContainer that can't
	## scroll sideways grows to its content, so its size can't decide columns.
	var w := Kit.main_width()
	return w - 2.0 * maxf(24.0, (w - most) * 0.5)


static func desk_row(sep := 16) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func desk_col(sep := 16) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


static func desk_line(cap: String, val := "", tip := "") -> Array:
	## A caption on the left and its value on the right (an order ticket or a
	## summary line). Returns [row, value label].
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.custom_minimum_size.y = 26
	var c := UI.label(cap, Kit.fs_secondary(), UI.SUB)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	var v := UI.label(val, Kit.fs_body(), UI.TEXT, true)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	if tip != "":
		DeskUI.tip(h, tip)
	return [h, v]


static func desk_stats(parent: Control, specs: Array, cols := 0) -> Array:
	## A row (or a grid of `cols`) of DeskPanel.Stat figures. specs: [[caption,
	## tip, big], ...]. Returns the Stats in order.
	var box: Container
	if cols > 0:
		var g := GridContainer.new()
		g.columns = cols
		g.add_theme_constant_override("h_separation", 16)
		g.add_theme_constant_override("v_separation", 14)
		box = g
	else:
		box = desk_row(24)
	parent.add_child(box)
	var out: Array = []
	for s in specs:
		var st := DeskPanel.Stat.new(String(s[0]), String(s[1]) if s.size() > 1 else "", bool(s[2]) if s.size() > 2 else false)
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(st)
		out.append(st)
	return out


static func desk_bar(h := 6.0) -> ProgressBar:
	## A thin progress bar (a set, a loan): TRACK under a TEXT fill.
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", UI.box(UI.TRACK, int(h * 0.5)))
	b.add_theme_stylebox_override("fill", UI.box(UI.TEXT, int(h * 0.5)))
	return b


static func context_menu(at: Vector2, items: Array) -> void:
	## Desktop right click: a small menu at the mouse. items: [[label, Callable],
	## ...]; an empty label is a divider. A click outside or Esc closes it.
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Kit.add_child(root)
	var closing := [false]
	var close := func():
		if closing[0]:
			return
		closing[0] = true
		for i in range(Kit._stack.size()):
			if Kit._stack[i]["root"] == root:
				Kit._stack.remove_at(i)
				break
		root.queue_free()
	root.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			close.call())
	var pc := PanelContainer.new()
	var sb := UI.box(UI.PANEL, 8, 4, 4)
	sb.set_border_width_all(1)
	sb.border_color = UI.DESK_LINE
	sb.shadow_color = UI.SHADOW
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	pc.add_theme_stylebox_override("panel", sb)
	root.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.custom_minimum_size.x = 180
	pc.add_child(v)
	for it in items:
		if String(it[0]) == "":
			var m := MarginContainer.new()
			m.add_theme_constant_override("margin_top", 4)
			m.add_theme_constant_override("margin_bottom", 4)
			m.add_child(DeskUI.hairline())
			v.add_child(m)
			continue
		var b := Button.new()
		b.text = String(it[0])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 30
		b.add_theme_font_override("font", UI.REG)
		b.add_theme_font_size_override("font_size", Kit.fs_secondary())
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, UI.TEXT)
		for st in ["normal", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, UI.box(Color(0, 0, 0, 0), 6, 12, 0))
		b.add_theme_stylebox_override("hover", UI.box(UI.HOVER, 6, 12, 0))
		b.add_theme_stylebox_override("pressed", UI.box(UI.SELECTED, 6, 12, 0))
		b.set_meta("own_hover", true)
		var cb: Callable = it[1]
		b.pressed.connect(func():
			close.call()
			Kit.tick()
			cb.call())
		v.add_child(b)
	Kit._stack.append({"root": root, "title": "", "close": close})
	# Kept on screen: it opens to the left or upwards near an edge.
	var scr := Kit.screen()
	var sz := pc.get_combined_minimum_size()
	pc.position = Vector2(minf(at.x, scr.x - sz.x - 8.0), minf(at.y, scr.y - sz.y - 8.0))


class DeskTabs extends PanelContainer:
	## Desktop: a compact switch (Shares / Property / Crypto, 1H / 1D / 1W),
	## the chosen one on a lighter fill. The same `index`, `select()` and
	## `changed` as Segmented, so page code reads one API.
	signal changed(index: int)
	var index := 0
	var _btns: Array = []

	func _init(labels: Array, small := false) -> void:
		var sb := UI.box(Color(0, 0, 0, 0), 8, 2, 2)
		sb.set_border_width_all(1)
		sb.border_color = UI.DESK_LINE
		add_theme_stylebox_override("panel", sb)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 2)
		add_child(h)
		for i in labels.size():
			var b := Button.new()
			b.text = String(labels[i])
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(40 if small else 0, 28)
			b.add_theme_font_size_override("font_size", Kit.fs_caption() if small else Kit.fs_secondary())
			b.set_meta("own_hover", true)
			var k: int = i
			b.pressed.connect(func():
				if k != index:
					select(k, true))
			h.add_child(b)
			_btns.append(b)
		select(0)

	func select(i: int, emit := false) -> void:
		index = clampi(i, 0, _btns.size() - 1)
		for k in _btns.size():
			var b: Button = _btns[k]
			var on := k == index
			var base := UI.box(UI.SELECTED if on else Color(0, 0, 0, 0), 6, 12, 0)
			for st in ["normal", "focus", "disabled"]:
				b.add_theme_stylebox_override(st, base)
			b.add_theme_stylebox_override("hover", base if on else UI.box(UI.HOVER, 6, 12, 0))
			b.add_theme_stylebox_override("pressed", UI.box(UI.SELECTED, 6, 12, 0))
			b.add_theme_font_override("font", UI.SEMI if on else UI.REG)
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(c, UI.TEXT if on or c == "font_hover_color" else UI.SUB)
		if emit:
			Kit.tick(5)
			changed.emit(index)

