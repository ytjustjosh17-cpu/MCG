class_name EarnDesk
extends RefCounted
## Parts of the desktop Earn dashboard (Kit.desktop only; earn_page.gd lays
## them out): an action row (Level up, Boost, Auto clicker), a thin bar, the
## daily gift panel, the figures strip under the tower (income, the next
## step's meter, this session), today's goals in brief and the recent events
## log. Phones never make these.


static func per_h(v: float) -> String:
	## One money-rate format on a computer: "£9K/h", no space (the status
	## bar's own form). Swap for UI.per_h once the shell has it.
	return UI.per_h(v)


static func sub() -> Color:
	## The secondary text colour on these panels. One place to swap for the
	## shell's lighter desktop token (4.5:1 on PANEL) once it lands.
	return UI.sub()


static func key_cap(key: String) -> PanelContainer:
	## A quiet key cap ("Space"): a 1 px DIM outline round the key's name.
	var cap := PanelContainer.new()
	var sb := UI.box(Color(0, 0, 0, 0), 4, 6, 2)
	sb.set_border_width_all(1)
	sb.border_color = UI.DIM
	cap.add_theme_stylebox_override("panel", sb)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := UI.label(key, Kit.fs_caption(), EarnDesk.sub(), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(l)
	return cap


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
		draw_rect(Rect2(0, 0, size.x, 3), UI.track())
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
		sub_l = UI.label("", Kit.fs_caption(), EarnDesk.sub())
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
		## look: "main" (the one action worth taking: the pale primary fill,
		## as every desktop primary; red stays the sun's), "on" (the same
		## fill), "line" (outline) or "off" (not yet; still clickable, it says why).
		if sub_l.text != sub:
			sub_l.text = sub
		if btn.text != btn_text:
			btn.text = btn_text
		if look != _look:
			_look = look
			match look:
				"main", "on":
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
			var a := UI.label("", Kit.fs_caption(), EarnDesk.sub())
			a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			a.clip_text = true
			col.add_child(a)
			_amts.append(a)
		_line = UI.label("", Kit.fs_caption(), EarnDesk.sub())
		_line.visible = false
		body.add_child(_line)
		var foot := HBoxContainer.new()
		foot.add_theme_constant_override("separation", 12)
		body.add_child(foot)
		_note = UI.label("", Kit.fs_secondary(), EarnDesk.sub())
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
			a.add_theme_color_override("font_color", UI.TEXT if i == box else EarnDesk.sub())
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
			_note.text = "Your gift is ready"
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
	## taps, a minute of auto taps), and the same line twice in a row counts
	## up ("Big tap · 3 times") instead of filling the list, so it reads at a
	## glance. Its height is set by earn_page.gd (the room the column leaves).
	const KEEP := 60
	const ROW_H := 28
	var _entries: Array = []   # {kind, fmt, n, amt, t, ms, rep}
	var _rows: Array = []      # [HBox, time, text, amount]
	var _box: VBoxContainer
	var _scroll: ScrollContainer
	var _empty: Label
	var _dirty := false

	func _init() -> void:
		super("Recent", true)
		_scroll = ScrollContainer.new()
		_scroll.scroll_deadzone = 10
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(_scroll)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_box = VBoxContainer.new()
		_box.add_theme_constant_override("separation", 0)
		_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_scroll.add_child(_box)
		_empty = UI.label("Taps, income and rewards show here as they happen.", Kit.fs_secondary(), EarnDesk.sub())
		_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var em := MarginContainer.new()
		em.add_theme_constant_override("margin_left", 16)
		em.add_theme_constant_override("margin_right", 16)
		em.add_theme_constant_override("margin_top", 4)
		var ev := VBoxContainer.new()
		ev.add_theme_constant_override("separation", 12)
		em.add_child(ev)
		ev.add_child(_empty)
		# Until something happens, the keys (as many as the room shows).
		_keys = VBoxContainer.new()
		_keys.add_theme_constant_override("separation", KEY_GAP)
		ev.add_child(_keys)
		for k in KEYS:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			var c := EarnDesk.key_cap(String(k[0]))
			c.custom_minimum_size.x = 64
			h.add_child(c)
			var l := UI.label(String(k[1]), Kit.fs_secondary(), EarnDesk.sub())
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(l)
			_keys.add_child(h)
		_box.add_child(em)
		_scroll.resized.connect(_fit_keys)
		_empty.resized.connect(_fit_keys)

	const KEYS := [["Space", "Tap the tower"], ["1 to 7", "Switch sections"], ["Esc", "Go back, or close a dialog"],
		["Ctrl+,", "Settings"], ["F11", "Full screen"]]
	const KEY_GAP := 8
	var _keys: VBoxContainer

	func _fit_keys() -> void:
		## Only the key lines that fit show, so the empty log never scrolls.
		var room := _scroll.size.y - _empty.size.y - 4.0 - 12.0   # the line as laid out (its minimum assumes no width yet)
		var each := 22.0 + float(KEY_GAP)
		var n := clampi(int(floorf((room + float(KEY_GAP)) / each)), 0, KEYS.size())
		for i in range(_keys.get_child_count()):
			(_keys.get_child(i) as Control).visible = i < n
		_keys.visible = n > 0

	func add(kind: String, fmt: String, amt := 0.0, merge_ms := 0, count := 1, many_fmt := "") -> void:
		## fmt may hold one %d (the count). With merge_ms, an entry of the same
		## kind that new adds to the top one instead of a new line (then
		## many_fmt, when given, replaces its words: "%d new rewards to claim");
		## merge_ms < 0 merges with a top line of the same kind however old.
		## Otherwise the same words as the top line count up (rep).
		var ms := Time.get_ticks_msec()
		var t := Time.get_time_dict_from_system()
		var hm := "%02d:%02d" % [int(t["hour"]), int(t["minute"])]
		if not _entries.is_empty():
			var top: Dictionary = _entries[0]
			if String(top["kind"]) == kind:
				if merge_ms < 0 or (merge_ms > 0 and ms - int(top["ms"]) <= merge_ms):
					top["n"] = int(top["n"]) + count
					top["amt"] = float(top["amt"]) + amt
					top["ms"] = ms
					top["t"] = hm
					if many_fmt != "":
						top["fmt"] = many_fmt
					_dirty = true
					return
				if merge_ms == 0 and _text({"fmt": fmt, "n": count}) == _text(top) and int(top["n"]) == count:
					top["rep"] = int(top.get("rep", 1)) + 1
					top["amt"] = float(top["amt"]) + amt
					top["ms"] = ms
					top["t"] = hm
					_dirty = true
					return
		_entries.push_front({"kind": kind, "fmt": fmt, "n": count, "amt": amt, "ms": ms, "t": hm, "rep": 1})
		if _entries.size() > KEEP:
			_entries.resize(KEEP)
		_dirty = true

	func running(kind: String, fmt: String, n: int, to_top := true) -> void:
		## One running line of this kind, wherever it is ("7 rewards to
		## claim"): with to_top it moves to the top with the time now (news),
		## else it only changes in place (a claim lowers the count). n <= 0
		## takes it away. Never two lines of the kind.
		var at := -1
		for i in range(_entries.size()):
			if String(_entries[i]["kind"]) == kind:
				at = i
				break
		if n <= 0:
			if at >= 0:
				_entries.remove_at(at)
				_dirty = true
			return
		if not to_top:
			if at >= 0 and (String(_entries[at]["fmt"]) != fmt or int(_entries[at]["n"]) != n):
				_entries[at]["fmt"] = fmt
				_entries[at]["n"] = n
				_dirty = true
			return
		if at >= 0:
			_entries.remove_at(at)
		var t := Time.get_time_dict_from_system()
		_entries.push_front({"kind": kind, "fmt": fmt, "n": n, "amt": 0.0, "ms": Time.get_ticks_msec(),
			"t": "%02d:%02d" % [int(t["hour"]), int(t["minute"])], "rep": 1})
		if _entries.size() > KEEP:
			_entries.resize(KEEP)
		_dirty = true

	func clear() -> void:
		## Settings > Reset: the old game's lines go with it.
		_entries.clear()
		_dirty = true
		render()

	func entry_count() -> int:
		return _entries.size()

	func top_text() -> String:
		## The newest line as shown (tests).
		return _shown(_entries[0]) if not _entries.is_empty() else ""

	static func _text(e: Dictionary) -> String:
		var f := String(e["fmt"])
		return f % int(e["n"]) if f.contains("%d") else f

	static func _shown(e: Dictionary) -> String:
		var rep := int(e.get("rep", 1))
		return _text(e) + (" · %d times" % rep if rep > 1 else "")

	var _chrome := 0.0

	func height_for(rows: int) -> float:
		## The height that shows this many rows (the empty line counts as one).
		if _chrome <= 0.0:
			var keep := custom_minimum_size.y
			custom_minimum_size.y = 0.0
			_chrome = get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
			custom_minimum_size.y = keep
		return _chrome + float(maxi(rows, 1) * ROW_H) + 4.0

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
			(r[2] as Label).text = _shown(e)
			var a := float(e["amt"])
			(r[3] as Label).text = ("+" + Game.money_short(a)) if a >= 0.01 else ""

	func _new_row() -> Array:
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 16)
		m.add_theme_constant_override("margin_right", 16)
		m.custom_minimum_size.y = ROW_H
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(h)
		var tl := UI.label("", Kit.fs_caption(), EarnDesk.sub())
		tl.custom_minimum_size.x = 40
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tl)
		var xl := UI.label("", Kit.fs_secondary(), UI.TEXT)
		xl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		xl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		xl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a long name takes a second line, never cut
		h.add_child(xl)
		var al := UI.label("", Kit.fs_secondary(), UI.TEXT, true)
		al.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(al)
		_box.add_child(m)
		return [m, tl, xl, al]


class Pulse extends PanelContainer:
	## The figures under the tower: income an hour (the status bar's own
	## number and form), a meter toward the next step (Game.next_step(), the
	## status bar's Next; a click goes there) and what this session earned.
	const H := 84
	const FIG := 26
	var income: DeskPanel.Stat
	var session: DeskPanel.Stat
	var next_btn: Button
	var _session_cell: Control
	var _income_cell: Control
	var _next_l: Label
	var _next_sub: Label
	var _bar: Bar
	var _line2: Control
	var _target := ""
	var _start := -1.0

	func _init() -> void:
		name = "EarnFigures"
		var sb := UI.box(UI.PANEL, Kit.radius())
		sb.set_border_width_all(1)
		sb.border_color = UI.DESK_EDGE
		add_theme_stylebox_override("panel", sb)
		mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size.y = H
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 0)
		add_child(h)
		income = DeskPanel.Stat.new("Income", "", false, FIG)
		_income_cell = _cell(income, 168)
		h.add_child(_income_cell)
		h.add_child(DeskUI.hairline(true))
		next_btn = Button.new()
		next_btn.name = "NextMeter"
		next_btn.focus_mode = Control.FOCUS_NONE
		next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		next_btn.set_meta("own_hover", true)
		next_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		next_btn.add_theme_stylebox_override("hover", UI.box(UI.HOVER, 0))
		next_btn.add_theme_stylebox_override("pressed", UI.box(UI.SELECTED, 0))
		next_btn.add_theme_stylebox_override("hover_pressed", UI.box(UI.SELECTED, 0))
		next_btn.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		next_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		next_btn.pressed.connect(_on_next)
		h.add_child(next_btn)
		var nm := MarginContainer.new()
		nm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for side in ["left", "right"]:
			nm.add_theme_constant_override("margin_" + side, 16)
		next_btn.add_child(nm)
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 4)
		nv.alignment = BoxContainer.ALIGNMENT_CENTER
		nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.add_child(nv)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nv.add_child(top)
		var cap := UI.label("Next", Kit.fs_caption(), EarnDesk.sub())
		cap.size_flags_horizontal = Control.SIZE_FILL   # the words on the right take the rest
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(cap)
		_next_sub = UI.label("", Kit.fs_caption(), EarnDesk.sub())
		_next_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_next_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_next_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_next_sub.clip_text = true   # a narrow cell: "... to go" shortens (the tooltip has it whole), never spills into the column beside
		_next_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		top.add_child(_next_sub)
		_next_l = UI.label("", Kit.fs_body() + 2, UI.TEXT, true)
		_next_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a narrow window wraps it, never cuts it
		_next_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nv.add_child(_next_l)
		_bar = Bar.new()
		nv.add_child(_bar)
		_line2 = DeskUI.hairline(true)
		h.add_child(_line2)
		session = DeskPanel.Stat.new("This session", "Everything earned since you opened Sol this time: taps, income, dividends, claimed rewards and pay for time away.", false, FIG)
		_session_cell = _cell(session, 168)
		h.add_child(_session_cell)
		resized.connect(func(): fit_width(size.x))

	func fit_width(w: float) -> void:
		## Called before the page sets this width (else the minimum of the wide
		## form, with This session, would hold it wider than the tower).
		var wide := w >= 600.0   # a narrow window keeps income and the next step
		_session_cell.visible = wide
		_line2.visible = wide
		# Beside the inspector the tower is narrow: income takes less, so the
		# next step keeps its words inside its own cell.
		_income_cell.custom_minimum_size.x = 168.0 if w >= 420.0 else 136.0
		# Narrower still (a small window with the inspector open): the next
		# step alone, so its words are never broken letter by letter. The
		# status bar keeps showing income.
		_income_cell.visible = w >= 300.0
		(_income_cell.get_parent().get_child(_income_cell.get_index() + 1) as Control).visible = w >= 300.0

	static func _cell(st: Control, w: float) -> Control:
		var m := MarginContainer.new()
		m.custom_minimum_size.x = w
		m.mouse_filter = Control.MOUSE_FILTER_PASS
		for side in ["left", "right"]:
			m.add_theme_constant_override("margin_" + side, 16)
		st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		m.add_child(st)
		return m

	func refresh() -> void:
		var inc := Game.income_per_hour
		income.set_value(EarnDesk.per_h(inc))
		income.tooltip_text = "Income per hour now: %s" % Game.money_short(inc)
		if _start < 0.0 or Game.total_earned < _start:
			_start = Game.total_earned   # a new session, or a rebirth started the count again
		var got := Game.total_earned - _start
		session.set_value(("+" + Game.money_short(got)) if got >= 0.01 else Game.money_short(0.0))
		var st: Dictionary = Game.next_step()
		var kind := String(st.get("kind", ""))
		var txt := String(st.get("text", ""))
		var tg := String(st.get("target", ""))
		var cost := float(st.get("cost", 0.0))
		var wait_s := float(st.get("wait_s", 0.0))
		if kind == "wait" and is_inf(wait_s):
			tg = ""   # no income yet ("Tap the tower to earn"): nothing to open
		_target = tg
		next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if tg != "" else Control.CURSOR_ARROW
		var shown := txt if txt != "" else "Nothing waiting"
		if _next_l.text != shown:
			_next_l.text = shown
		var prog := 0.0
		var sub := ""
		# The words already name the price: the right side says how far off it is.
		if kind == "ready" or (cost > 0.0 and Game.cash >= cost):
			prog = 1.0
			sub = "Ready now"
		elif cost > 0.0:
			prog = clampf(Game.cash / cost, 0.0, 1.0)
			var wait := BusinessPage.eta(cost) if kind != "wait" else ""   # a "wait" step's words already say how long
			sub = Game.money_short(cost - Game.cash) + " to go" + ((" · " + wait) if wait != "" else "")
		_next_sub.text = sub
		_bar.set_value(prog, UI.TEXT)
		var tip := shown + ("\n" + sub if sub != "" and sub != "Ready now" else "")
		if cost > 0.0:
			tip += "\nCosts %s. You have %s." % [Game.money_short(cost), Game.money_short(Game.cash)]
		next_btn.tooltip_text = tip + ("" if tg == "" else "\nClick to go there")

	func next_text() -> String:
		## The next step as shown (tests).
		return _next_l.text

	func _on_next() -> void:
		if _target == "":
			return
		var main := get_tree().root.get_node_or_null("Main")
		if main != null and main.has_method("_open_target"):
			Kit.tick()
			main.call("_open_target", _target)


class GoalsBrief extends DeskPanel:
	## Goals in brief: today's, then this week's and this month's when the
	## column has room (earn_page.gd decides, set_shown). Each row: a glyph
	## for the kind, the goal, the count and a thin bar. The Goals section
	## holds the full lists and their claims.
	const ROW_GAP := 10
	var shown := 3
	var _parts: Array = []    # [holder, box, note label] for "day", "week", "month"
	var _rows := {}           # "<list>:<id>" -> [row, icon, name, count, bar]
	var _sig := ""

	func _init() -> void:
		super("Goals")
		name = "GoalsBrief"
		var all := DeskUI.button("All goals", "plain")
		all.focus_mode = Control.FOCUS_NONE
		all.custom_minimum_size.y = 28
		all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		all.tooltip_text = "Open Goals (6): every list, the season and the rewards calendar"
		all.pressed.connect(func():
			var main := get_tree().root.get_node_or_null("Main")
			if main != null and main.has_method("tab_request"):
				Kit.tick()
				main.call("tab_request", 5))
		header_right.add_child(all)
		body.add_theme_constant_override("separation", 14)
		for t in ["Today", "This week", "This month"]:
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", ROW_GAP)
			body.add_child(v)
			var head := HBoxContainer.new()
			v.add_child(head)
			var cap := DeskUI.caption(t)
			cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.add_child(cap)
			var note := DeskUI.caption("")
			head.add_child(note)
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", ROW_GAP)
			v.add_child(box)
			_parts.append([v, box, note])

	func part_h(i: int) -> float:
		## What part i (0 today, 1 week, 2 month) adds to the panel, worked
		## out from its rows' count and the tallest row seen (a hidden part's
		## wrapping labels can't measure themselves).
		var head := (_parts[i][0] as Control).get_child(0) as Control
		var n := (_parts[i][1] as Control).get_child_count()
		for p in _parts:
			for r in (p[1] as Control).get_children():
				if (r as Control).is_visible_in_tree():
					_row_h = maxf(_row_h, (r as Control).size.y)
		return head.get_combined_minimum_size().y + float(n) * (_row_h + ROW_GAP) + 14.0

	var _row_h := 30.0

	func chrome_h() -> float:
		## The panel's own height with no parts: its title and padding.
		if visible and body.is_visible_in_tree():
			_chrome = maxf(0.0, get_combined_minimum_size().y - body.get_combined_minimum_size().y)
		return _chrome

	var _chrome := 64.0

	func set_shown(n: int) -> void:
		## 0 hides the panel (Recent comes first on a short column).
		n = clampi(n, 0, 3)
		if n == shown:
			return
		shown = n
		visible = n > 0
		for i in range(_parts.size()):
			(_parts[i][0] as Control).visible = i < n

	func refresh() -> void:
		var day: Array = Game.daily_tasks()
		var week: Array = Game.weekly_tasks()
		var month: Array = []
		for g in Game.monthly_goals():
			month.append({"id": g["id"], "text": g["text"], "goal": g["need"], "progress": g["have"],
				"done": g["done"], "money": false})
		var left := 86400.0 - fmod(Game.now(), 86400.0)
		(_parts[0][2] as Label).text = "New in " + BusinessPage.clk(left)
		(_parts[1][2] as Label).text = "New in " + BusinessPage.clk(Game.week_left())
		var days := int(ceil(Game.month_left() / 86400.0))
		(_parts[2][2] as Label).text = "Last day" if days <= 1 else "%d days left" % days
		tooltip_text = "Today's goals pay %s each, this week's %s, this month's %s. Finished goals wait in To claim." % [
			Game.money_short(Game.daily_reward()), Game.money_short(Game.weekly_reward()), Game.money_short(Game.monthly_reward())]
		var sig := str(day) + str(week) + str(month)
		if sig == _sig:
			return
		_sig = sig
		_fill(_parts[0][1], "day", day)
		_fill(_parts[1][1], "week", week)
		_fill(_parts[2][1], "month", month)

	func _fill(box: VBoxContainer, list: String, tasks: Array) -> void:
		var want := {}
		var i := 0
		for t in tasks:
			var id := String(t["id"])
			var key := "%s:%s" % [list, id]
			want[key] = true
			if not _rows.has(key):
				_rows[key] = _new_row(box, id)
			var r: Array = _rows[key]
			box.move_child(r[0], i)
			i += 1
			var done := GoalsPage.GoalRow.finished(t)
			var g := float(t["goal"])
			var p := minf(float(t["progress"]), g)
			var money := bool(t.get("money", false))
			var ic := r[1] as Icon
			ic.kind = "check" if done else GoalsPage.goal_icon(id)
			ic.set_style(UI.TEXT if done else EarnDesk.sub(), done)
			(r[2] as Label).text = String(t["text"])
			(r[2] as Label).add_theme_color_override("font_color", EarnDesk.sub() if done else UI.TEXT)
			(r[3] as Label).text = "Done" if done else "%s / %s" % [GoalsPage.GoalRow._n(p, money), GoalsPage.GoalRow._n(g, money)]
			(r[4] as Bar).visible = not done
			(r[4] as Bar).set_value(clampf(p / g, 0.0, 1.0) if g > 0.0 else 1.0, UI.TEXT)
		for k in _rows.keys():
			if String(k).begins_with(list + ":") and not want.has(k):
				(_rows[k][0] as Node).queue_free()
				_rows.erase(k)

	func _new_row(box: VBoxContainer, id: String) -> Array:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(h)
		var ic := Icon.new(GoalsPage.goal_icon(id), EarnDesk.sub(), 16.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var nl := UI.label("", Kit.fs_secondary(), UI.TEXT)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(nl)
		var cl := UI.label("", Kit.fs_caption(), EarnDesk.sub())
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(cl)
		var b := Bar.new()
		v.add_child(b)
		return [v, ic, nl, cl, b]
