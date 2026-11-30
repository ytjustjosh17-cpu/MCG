class_name EarnDesk
extends RefCounted
## Parts of the desktop Earn dashboard (Kit.desktop only; earn_page.gd lays
## them out): an action row (Level up, Boost, Auto clicker), a thin bar, the
## daily gift panel and the recent events log. Phones never make these.


class Bar extends Control:
	## A 3 px progress line: TRACK under, the fill on top.
	var value := 0.0
	var color: Color = UI.TEXT

	func _init() -> void:
		custom_minimum_size = Vector2(0, 3)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_value(v: float, c: Color = UI.TEXT) -> void:
		v = clampf(v, 0.0, 1.0)
		if not is_equal_approx(v, value) or c != color:
			value = v
			color = c
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(0, 0, size.x, 3), UI.TRACK)
		if value > 0.0:
			draw_rect(Rect2(0, 0, roundf(size.x * value), 3), color)


class ActionRow extends VBoxContainer:
	## One action of the Tapping panel: a glyph, what it is and where it
	## stands, a button on the right, and a thin bar under. The tooltip (on
	## the row and its button) carries the working.
	var icon: Icon
	var title_l: Label
	var sub_l: Label
	var btn: Button
	var bar: Bar
	var _look := ""

	func _init(kind: String, title: String) -> void:
		add_theme_constant_override("separation", 8)
		mouse_filter = Control.MOUSE_FILTER_PASS
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		icon = Icon.new(kind, UI.TEXT, 20.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(icon)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(v)
		title_l = UI.label(title, Kit.fs_body(), UI.TEXT, true)
		title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(title_l)
		sub_l = UI.label("", Kit.fs_caption(), UI.SUB)
		sub_l.clip_text = true
		sub_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sub_l)
		btn = DeskUI.button("", "secondary")
		btn.focus_mode = Control.FOCUS_NONE   # Space taps the tower, never a button that kept focus
		btn.custom_minimum_size.x = 104
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(btn)
		bar = Bar.new()
		add_child(bar)

	func set_state(sub: String, prog: float, btn_text: String, look: String, tip: String, bar_col: Color = UI.TEXT) -> void:
		## look: "main" (the one action worth taking: red), "on" (a filled
		## button), "line" (outline) or "off" (not yet; still clickable, it says why).
		if sub_l.text != sub:
			sub_l.text = sub
		if btn.text != btn_text:
			btn.text = btn_text
		if look != _look:
			_look = look
			match look:
				"main":
					UI.paint(btn, UI.RED, UI.INK, 8)
				"on":
					UI.paint(btn, UI.TEXT, UI.INK, 8)
				"off":
					UI.paint_off(btn, 8)
				_:
					UI.paint_outline(btn, UI.TEXT, 8)
		bar.set_value(prog, bar_col)
		if tooltip_text != tip:
			tooltip_text = tip
			btn.tooltip_text = tip


class GiftPanel extends DeskPanel:
	## The rewards calendar in brief: seven boxes, today's amount and Claim.
	## The full calendar is on Goals.
	var _boxes: Array = []
	var _amts: Array = []
	var _note: Label
	var _claim: Button
	var _day: Label
	var _line: Label   # the amounts as one line when they don't fit under the boxes
	var _strip: HBoxContainer
	var _sig := ""

	func _init() -> void:
		super("Daily gift")
		_day = DeskUI.caption("")
		header_right.add_child(_day)
		var strip := HBoxContainer.new()
		strip.add_theme_constant_override("separation", 4)
		body.add_child(strip)
		_strip = strip
		strip.resized.connect(func(): _sig = "")
		for i in range(Data.CAL_REWARDS.size()):
			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col.add_theme_constant_override("separation", 4)
			col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			strip.add_child(col)
			var bx := GoalsPage.CalBox.new()
			bx.custom_minimum_size.y = 32
			col.add_child(bx)
			_boxes.append(bx)
			var a := UI.label("", Kit.fs_caption(), UI.SUB)
			a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			a.clip_text = true
			col.add_child(a)
			_amts.append(a)
		_line = UI.label("", Kit.fs_caption(), UI.SUB)
		_line.visible = false
		body.add_child(_line)
		var foot := HBoxContainer.new()
		foot.add_theme_constant_override("separation", 12)
		body.add_child(foot)
		_note = UI.label("", Kit.fs_secondary(), UI.SUB)
		_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_note.clip_text = true
		_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		foot.add_child(_note)
		_claim = DeskUI.button("Claim", "secondary")
		_claim.focus_mode = Control.FOCUS_NONE
		_claim.pressed.connect(_on_claim)
		foot.add_child(_claim)
		tooltip_text = "A box fills on each day you play. A missed day just waits: the next box is still there tomorrow. Day %d is %s." % [
			Data.CAL_REWARDS.size(), "a Rush (%s)" % GoalsPage.rush_text() if String(Data.CAL_REWARDS[Data.CAL_REWARDS.size() - 1][1]) == "rush" else "the biggest"]

	func refresh() -> void:
		var st := Game.calendar_state()
		var wt := _waiting()
		var sig := str(st) + str(wt)
		if sig == _sig:
			return
		_sig = sig
		var rw: Array = st["rewards"]
		var box := int(st["box"])
		for i in range(_boxes.size()):
			var r: Dictionary = rw[i]
			(_boxes[i] as GoalsPage.CalBox).set_look(i + 1, bool(r["done"]), i == box, String(r["kind"]) == "rush")
			var a: Label = _amts[i]
			a.text = String(r["label"])
			a.add_theme_color_override("font_color", UI.TEXT if i == box else UI.SUB)
		_day.text = "Day %d of %d" % [box + 1, rw.size()]
		# Very big amounts don't fit under a box: today's and the next go on one line.
		var col_w := (_strip.size.x - 4.0 * float(_amts.size() - 1)) / float(_amts.size())
		var widest := 0.0
		for a in _amts:
			var l := a as Label
			widest = maxf(widest, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
		var fits := _strip.size.x <= 0.0 or widest + 2.0 <= col_w
		for a in _amts:
			(a as Label).visible = fits
		_line.visible = not fits
		if not fits:
			var nb := (box + 1) % rw.size()
			_line.text = "Day %d: %s · Day %d: %s" % [box + 1, String(rw[box]["label"]), nb + 1, String(rw[nb]["label"])]
		var ready := bool(st["ready"])
		_claim.visible = ready
		if ready:
			var parts: Array = []
			if float(wt[0]) > 0.0:
				parts.append(Game.money_short(float(wt[0])))
			if bool(wt[1]):
				parts.append("Rush")
			_claim.text = "Claim " + " and ".join(parts) if not parts.is_empty() else "Claim"
			_note.text = "Today's box is full"
		else:
			_note.text = "Next box tomorrow" if bool(st["today"]) else "Next box when you play today"

	func _waiting() -> Array:
		var amt := 0.0
		var rush := false
		for r in Game.rewards:
			if String(r.get("key", "")).begins_with("cal:"):
				amt += float(r.get("amount", 0.0))
				if String(r.get("boost", "")) == "rush":
					rush = true
		return [amt, rush]

	func _on_claim() -> void:
		var wt := _waiting()
		var got := Game.claim_calendar()
		if got <= 0.0 and not bool(wt[1]):
			return
		Kit.sound("fanfare")
		if got > 0.0:
			Kit.toast("+" + Game.money_short(got), true)
			Kit.fly_money(_claim.get_global_rect().get_center(), got)
		if bool(wt[1]):
			Kit.toast("Rush on: " + GoalsPage.rush_text(), true)
		Game.flush_changes()


class EventLog extends DeskPanel:
	## "Recent": what just happened, newest first. Kept for this session only
	## (nothing is saved). Repeated events merge into one line (a run of
	## taps, a minute of auto taps), so the list reads at a glance.
	const KEEP := 60
	var _entries: Array = []   # {kind, fmt, n, amt, t, ms}
	var _rows: Array = []      # [HBox, time, text, amount]
	var _box: VBoxContainer
	var _scroll: ScrollContainer
	var _empty: Label
	var _dirty := false

	func _init() -> void:
		super("Recent", true)
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		(body.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll = ScrollContainer.new()
		_scroll.scroll_deadzone = 10
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(_scroll)
		_box = VBoxContainer.new()
		_box.add_theme_constant_override("separation", 0)
		_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_scroll.add_child(_box)
		_empty = UI.label("Taps, income and rewards show here as they happen.", Kit.fs_secondary(), UI.SUB)
		var em := MarginContainer.new()
		em.add_theme_constant_override("margin_left", 16)
		em.add_theme_constant_override("margin_top", 4)
		em.add_child(_empty)
		_box.add_child(em)

	func add(kind: String, fmt: String, amt := 0.0, merge_ms := 0, count := 1, many_fmt := "") -> void:
		## fmt may hold one %d (the count). With merge_ms, an entry of the same
		## kind that new adds to the top one instead of a new line (then
		## many_fmt, when given, replaces its words: "%d new rewards to claim").
		var ms := Time.get_ticks_msec()
		if merge_ms > 0 and not _entries.is_empty():
			var top: Dictionary = _entries[0]
			if String(top["kind"]) == kind and ms - int(top["ms"]) <= merge_ms:
				top["n"] = int(top["n"]) + count
				top["amt"] = float(top["amt"]) + amt
				top["ms"] = ms
				if many_fmt != "":
					top["fmt"] = many_fmt
				_dirty = true
				return
		var t := Time.get_time_dict_from_system()
		_entries.push_front({"kind": kind, "fmt": fmt, "n": count, "amt": amt, "ms": ms,
			"t": "%02d:%02d" % [int(t["hour"]), int(t["minute"])]})
		if _entries.size() > KEEP:
			_entries.resize(KEEP)
		_dirty = true

	func entry_count() -> int:
		return _entries.size()

	func top_text() -> String:
		## The newest line as shown (tests).
		return _text(_entries[0]) if not _entries.is_empty() else ""

	static func _text(e: Dictionary) -> String:
		var f := String(e["fmt"])
		return f % int(e["n"]) if f.contains("%d") else f

	func render() -> void:
		if not _dirty:
			return
		_dirty = false
		_empty.get_parent().visible = _entries.is_empty()
		while _rows.size() < _entries.size():
			_rows.append(_new_row())
		for i in range(_rows.size()):
			var r: Array = _rows[i]
			var row: Control = r[0]
			if i >= _entries.size():
				row.visible = false
				continue
			row.visible = true
			var e: Dictionary = _entries[i]
			(r[1] as Label).text = String(e["t"])
			(r[2] as Label).text = _text(e)
			var a := float(e["amt"])
			(r[3] as Label).text = ("+" + Game.money_short(a)) if a >= 0.01 else ""

	func _new_row() -> Array:
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 16)
		m.add_theme_constant_override("margin_right", 16)
		m.custom_minimum_size.y = 28
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(h)
		var tl := UI.label("", Kit.fs_caption(), UI.DIM)
		tl.custom_minimum_size.x = 40
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tl)
		var xl := UI.label("", Kit.fs_secondary(), UI.TEXT)
		xl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		xl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		xl.clip_text = true
		xl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_child(xl)
		var al := UI.label("", Kit.fs_secondary(), UI.TEXT, true)
		al.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(al)
		_box.add_child(m)
		return [m, tl, xl, al]
