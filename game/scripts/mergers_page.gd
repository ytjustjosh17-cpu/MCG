class_name MergersPage
extends Page
## Join companies into bigger groups for income bonuses (kept until you
## rebirth). At the top, the open merger's companies as overlapping
## pictures. One list: only the next one is open, the rest are one row each.

var _cards: Array = []  # [m, row, panel, need_rows, button, chip, reason]
var _open = null  # merger id shown open; null = the next one not merged
var _hero: Stack
var _hero_id := "-"
var _merged_ms := -100000   # when the last merge went through


func _init() -> void:
	super("Mergers", true)


func build() -> void:
	_hero = Stack.new()
	body.add_child(_hero)
	var intro := UI.label("Join companies to lift their income. The bonus stays until you rebirth.", 15, UI.SUB)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(intro)
	pin_left(_hero)   # sideways: pictures and intro stand on the left, the list scrolls
	pin_left(intro)
	# One list, like Head office: the open merger unfolds in place.
	var c := card()
	for m in Data.MERGERS:
		var id: String = m["id"]
		if not _cards.is_empty():
			separator(c)
		var row := Row.new("check")   # the chevron says it opens
		row.pressed.connect(func():
			if Time.get_ticks_msec() - _merged_ms < BusinessPage.ONCE_MS:
				return   # the second half of a double tap on Merge
			Kit.tick()
			_open = "" if _current_open() == id else id
			refresh())
		c.add_child(row)
		row.title_l.add_theme_font_override("font", UI.SEMI)
		# The bonus as plain text after the name; the price is the one value.
		row.title_l.size_flags_horizontal = Control.SIZE_FILL
		var chip := UI.label("", 15, UI.SUB, true)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.title_l.get_parent().add_child(chip)
		var p := padded(c, 16, 6)
		p.get_parent().add_theme_constant_override("margin_top", 0)
		# Every company it lifts, by name (the row line only has room for one).
		var lifts := UI.label(lifts_text(m), 15, UI.SUB)
		lifts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.add_child(lifts)
		var rows: Array = []
		for n in m["needs"]:
			var r := HBoxContainer.new()
			r.custom_minimum_size = Vector2(0, 36)
			r.add_theme_constant_override("separation", 10)
			p.add_child(r)
			var tick := Tick.new()
			tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(tick)
			var l := UI.label("", 15)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(l)
			var have := UI.label("", 15, UI.SUB)
			have.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(have)
			rows.append([n, tick, l, have])
		var btn := button("Merge", true, func(): _merge(id))
		p.add_child(btn)
		# Why it can't merge yet, right under the button (never a silent grey).
		var reason := UI.label("", 15, UI.TEXT)
		reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.add_child(reason)
		_cards.append([m, row, p.get_parent(), rows, btn, chip, reason])


func _effect(m: Dictionary) -> String:
	if m["boost"].is_empty():
		return "Lifts everything"
	var names: Array = []
	for bid in m["boost"]:
		names.append(String(Data.business(bid)["name"]))
	# Short enough for one line: one name, then how many more.
	if names.size() == 1:
		return "Lifts " + names[0]
	return "Lifts %s and %d more" % [names[0], names.size() - 1]


func _need(n: Array) -> Array:
	## Short label and "have / need" text for one requirement.
	var st: Array = Game.need_status(n)
	match n[0]:
		"biz":
			if not Game.biz.has(n[1]):
				return [String(Data.business(n[1])["name"]), "Not owned"]
			return [String(Data.business(n[1])["name"]), "Stage %d / %d" % [int(Game.biz[n[1]]["stage"]), n[2]]]
		"props":
			return ["Properties", "%d / %d" % [Game.props_owned(), n[1]]]
		"shares":
			return ["Shares", "%s / %s" % [st[2], Game.money_short(float(n[1]))]]
		"crypto":
			return ["Crypto", "%s / %s" % [st[2], Game.money_short(float(n[1]))]]
		"collection":
			return [String(Game.collection(n[1])["name"]), String(st[2]).replace(" of ", " / ")]
		"mergers":
			return ["Other mergers", "%d / %d" % [mini(Game.mergers.size(), int(n[1])), n[1]]]
	return [String(st[1]), String(st[2])]


func _current_open() -> String:
	if _open != null:
		return _open
	for m in Data.MERGERS:
		if not Game.mergers.has(m["id"]):
			return m["id"]
	return ""


func refresh() -> void:
	var open := _current_open()
	if open != _hero_id:
		_hero_id = open
		_hero.set_kinds(_hero_kinds(open))
	for entry in _cards:
		var m: Dictionary = entry[0]
		var row: Row = entry[1]
		var done := Game.mergers.has(m["id"])
		(row.lead as Icon).visible = done
		(entry[5] as Label).text = "×" + str(snappedf(float(m["mult"]), 0.1))
		row.set_texts(m["name"], _effect(m), "Merged" if done else Game.money_short(float(m["cost"])))
		row.title_l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING   # short names; the chip sits right after
		row.value_l.add_theme_color_override("font_color", UI.SUB if done else UI.TEXT)
		(entry[2] as Control).visible = m["id"] == open
		for r in entry[3]:
			var ok: bool = Game.need_status(r[0])[0] or done
			var txt := _need(r[0])
			(r[1] as Tick).set_done(ok)
			(r[2] as Label).text = txt[0]
			(r[2] as Label).add_theme_color_override("font_color", UI.TEXT if ok else UI.SUB)
			(r[3] as Label).text = "Done" if done else txt[1]
		var btn: Button = entry[4]
		btn.visible = not done
		btn.text = "Merge · " + Game.money_short(float(m["cost"]))
		Page.set_enabled(btn, Game.merger_ready(m) and Game.cash >= float(m["cost"]))
		var reason: Label = entry[6]
		reason.text = _reason(m) if not done else ""
		reason.visible = reason.text != ""


func _reason(m: Dictionary) -> String:
	## Everything still missing, one per line in plain words, or the cash
	## still needed.
	return "\n".join(_reasons(m))


func _reasons(m: Dictionary) -> Array:
	var out: Array = []
	for n in m["needs"]:
		if not Game.need_status(n)[0]:
			out.append(_todo(n))
	if out.is_empty() and Game.cash < float(m["cost"]):
		var wait := Game.eta(float(m["cost"]))
		out.append("%s more to go" % Game.money_short(float(m["cost"]) - Game.cash) + ("" if wait == "" else ", about " + wait))
	return out


static func lifts_text(m: Dictionary) -> String:
	## Every company the merger lifts, by name: "Income ×1.5 for Shop, Taxi and Gym."
	var x := "×" + str(snappedf(float(m["mult"]), 0.1))
	if m["boost"].is_empty():
		return "Income %s for every company." % x
	var names: Array = []
	for bid in m["boost"]:
		names.append(String(Data.business(bid)["name"]))
	var list := String(names[0])
	if names.size() > 1:
		list = ", ".join(names.slice(0, names.size() - 1)) + " and " + String(names[-1])
	return "Income %s for %s." % [x, list]


static func _todo(n: Array) -> String:
	## One missing need as a short instruction: "Open Car dealer and get it to stage 3".
	match n[0]:
		"biz":
			var nm := String(Data.business(n[1])["name"])
			if not Game.biz.has(n[1]):
				return "Open %s and get it to stage %d" % [nm, int(n[2])]
			return "Get %s to stage %d" % [nm, int(n[2])]
		"props":
			return "Own %d properties (you have %d)" % [int(n[1]), Game.props_owned()]
		"shares":
			return "Hold %s in shares (you have %s)" % [Game.money_short(float(n[1])), String(Game.need_status(n)[2])]
		"crypto":
			return "Hold %s in crypto (you have %s)" % [Game.money_short(float(n[1])), String(Game.need_status(n)[2])]
		"collection":
			return "Finish the %s set" % String(Game.collection(n[1])["name"])
		"mergers":
			return "Make %d other mergers first" % int(n[1])
	return String(Game.need_status(n)[1])


func _hero_kinds(mid: String) -> Array:
	## The companies a merger joins: the ones it needs, then the ones it lifts.
	## None open (all merged): the last one.
	var m: Dictionary = Data.MERGERS[-1]
	for x in Data.MERGERS:
		if x["id"] == mid:
			m = x
	var ids: Array = []
	for n in m["needs"]:
		if n[0] == "biz" and not ids.has(n[1]):
			ids.append(n[1])
	for bid in m["boost"]:
		if not ids.has(bid):
			ids.append(bid)
	var out: Array = []
	for bid in ids.slice(0, 4):
		out.append([String(Data.business(bid)["kind"]), String(bid), not Game.biz.has(bid)])
	return out


func _merge(id: String) -> void:
	# A fast double tap merges once: the next merger opens in its place, and
	# the second tap mustn't land on it (or say "more to go" for this one).
	if not BusinessPage.once(self):
		return
	if Game.merge(id):
		_merged_ms = Time.get_ticks_msec()
		Kit.tick(40)
		Kit.toast("Merged", true)
		_open = null
		Game.flush_changes()
		refresh()
	else:
		var m: Dictionary = {}
		for x in Data.MERGERS:
			if x["id"] == id:
				m = x
		var why := _reasons(m)
		if not why.is_empty():
			Kit.toast(String(why[0]))   # a toast stays short; the card lists the rest


class Tick extends Control:
	## Done: a filled TEXT check. Not yet: an empty ring. Easy to tell apart.
	var done := false

	func _init() -> void:
		custom_minimum_size = Vector2(20, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_done(d: bool) -> void:
		if d != done:
			done = d
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		if done:
			draw_circle(c, 10.0, UI.TEXT)
			draw_polyline(PackedVector2Array([c + Vector2(-4.5, 0.5), c + Vector2(-1.2, 3.8), c + Vector2(5.0, -3.2)]), UI.INK, 2.2, true)
		else:
			draw_arc(c, 9.0, 0.0, TAU, 40, UI.SUB, 1.5, true)


class Stack extends Control:
	## The open merger's companies as pictures that overlap, left to right,
	## each with a thin page-coloured edge so they read as separate cards.
	## Ones you don't own yet have a quieter sun.
	var _kinds: Array = []   # [kind, id, muted]

	func _init() -> void:
		custom_minimum_size = Vector2(0, 104)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(_place)

	func set_kinds(k: Array) -> void:
		if k == _kinds:
			return
		_kinds = k
		for ch in get_children():
			ch.queue_free()
		for i in range(k.size()):
			var edge := UI.panel(UI.BG, 19)
			edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(edge)
			var sc := Art.Scene.new(String(k[i][0]), 16.0)
			sc.seed_id = String(k[i][1])
			sc.muted = bool(k[i][2])
			sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(sc)
		_place()

	func _place() -> void:
		var n := _kinds.size()
		if n == 0 or get_child_count() < n * 2:
			return
		var h := size.y - 6.0
		var w := minf(h * 1.45, size.x)
		var step := 0.0 if n == 1 else minf(w * 0.72, (size.x - 6.0 - w) / float(n - 1))
		for i in range(n):
			var x := 3.0 + step * float(i)
			var edge: Control = get_child(i * 2)
			var sc: Control = get_child(i * 2 + 1)
			edge.position = Vector2(x - 3.0, 0.0)
			edge.size = Vector2(w + 6.0, h + 6.0)
			sc.position = Vector2(x, 3.0)
			sc.size = Vector2(w, h)
