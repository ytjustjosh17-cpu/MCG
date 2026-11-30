class_name HeadOfficePage
extends Page
## Head office: one-off upgrades that change how the game works, in four
## small groups so the list never reads as a wall.

var _rows := {}
var _away: Row   # Away time: +1 h a step (1.3.x), not a one-off upgrade
const ICONS := {"tap": "earn", "deals": "coins", "fast1": "level", "sun": "star",
	"lock": "lock", "mine": "cpu", "fast2": "gauge", "mgr": "profile"}
const GROUPS := [
	["Taps and luck", ["tap", "deals", "sun"]],
	["While away", ["away"]],
	["Companies", ["fast1", "fast2", "mgr"]],
	["Crypto", ["lock", "mine"]],
]


func _init() -> void:
	super("Head office", true)
	wide = true   # wide screens: the groups stand in two columns across the width


func build() -> void:
	var hint := UI.label("Each upgrade stays until you rebirth.", 15, UI.SUB)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(hint)
	# Each group (heading and card) is one block; blocks go one under another
	# on a phone and two across when the screen is wide.
	var cols := AdaptiveCols.new(2)
	body.add_child(cols)
	var placed := {}
	for g in GROUPS:
		var c := _group(cols, g[0])
		var first := true
		for uid in g[1]:
			if uid == "away":
				_away = Row.new("clock", "", false)
				_away.pressed.connect(_on_away)
				c.add_child(_away)
				first = false
				continue
			if Game.upgrade(uid).is_empty():
				continue
			if not first:
				separator(c, 50)
			first = false
			_add_row(c, uid)
			placed[uid] = true
	# Anything added later without a group still shows, at the end.
	var others: Array = []
	for u in Data.UPGRADES:
		if not placed.has(u[0]):
			others.append(u[0])
	if not others.is_empty():
		var c2 := _group(cols, "More")
		for i in range(others.size()):
			if i > 0:
				separator(c2, 50)
			_add_row(c2, others[i])


func _group(cols: Container, head: String) -> VBoxContainer:
	## A heading and its card in one block (the same look as section() + card()).
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # columns share the width evenly
	v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cols.add_child(v)
	var h: Control = section(head).get_parent()
	body.remove_child(h)
	v.add_child(h)
	return card(v)


func _add_row(c: Control, uid: String) -> void:
	var r := Row.new(ICONS.get(uid, "sparkle"), "", false)
	r.pressed.connect(func(): _on_tap(uid))
	c.add_child(r)
	_rows[uid] = r


func refresh() -> void:
	if _away != null:
		var st := Game.away_steps()
		var hn := int(st["hours_now"])
		_away.set_texts("Away time", "Earn while away up to %d h" % hn)
		if int(st["level"]) >= int(st["max"]):
			BusinessPage.plain_value(_away, "Full: %d h" % hn)
		else:
			var price := float(st["next_price"])
			BusinessPage.price_pill(_away, "+%d h · %s" % [int(st["next_hours"]) - hn, Game.money_short(price)], Game.cash >= price)
	for u in Data.UPGRADES:
		var r: Row = _rows.get(u[0])
		if r == null:
			continue
		var cost := float(u[3])
		if Game.has_up(u[0]):
			r.set_texts(u[1], u[2])
			BusinessPage.plain_value(r, "Owned")
		else:
			r.set_texts(u[1], change_line(String(u[0]), String(u[2])))
			BusinessPage.price_pill(r, Game.money_short(cost), Game.cash >= cost)


static func change_line(uid: String, fallback: String) -> String:
	## What buying this would change for you now, before -> after, where it can
	## be worked out ("£379 → £569 a tap"). Otherwise the plain description.
	match uid:
		"tap":
			return BusinessPage.change_text(Game.tap_value(), _with_up(uid, func(): return Game.tap_value()), " a tap")
		"mine":
			var m := Game.mining_value_per_hour()
			if m > 0.0:
				return "Mining " + BusinessPage.change_text(m, _with_up(uid, func(): return Game.mining_value_per_hour()))
		"fast2":
			return "Another 15% quicker"
		"mgr":
			return "Manager cut %d%% → %d%%" % [int(round(Game.manager_cut() * 100.0)), int(round(_with_up(uid, func(): return Game.manager_cut()) * 100.0))]
	return fallback


static func _with_up(uid: String, f: Callable) -> float:
	## Works a value out as if this upgrade were owned, then puts things back.
	if Game.has_up(uid):
		return float(f.call())
	Game.upgrades[uid] = true
	var v := float(f.call())
	Game.upgrades.erase(uid)
	return v


func _on_tap(id: String) -> void:
	Kit.tick()
	if Game.has_up(id):
		return
	var u := Game.upgrade(id)
	var cost := float(u[3])
	var can := Game.cash >= cost
	var wait := Game.eta(cost)
	Kit.sheet(u[1], String(u[2]) + ". Stays until you rebirth.", [
		{"text": ("Buy · " + Game.money_short(cost)) if can else ("Need %s more" % Game.money_short(cost - Game.cash)) + (" · " + wait if wait != "" else ""), "style": "primary", "disabled": not can, "call": func():
			if Game.buy_upgrade(id):
				Kit.haptic("success")
				Kit.toast(String(u[1]) + " · done", true)
				Game.flush_changes()},
		{"text": "Close", "style": "plain"},
	])


func _on_away() -> void:
	## Away time: each step lets companies earn one more hour while you're away.
	Kit.tick()
	var st := Game.away_steps()
	var hn := int(st["hours_now"])
	if int(st["level"]) >= int(st["max"]):
		Kit.sheet("Away time", "Full: companies earn for up to %d h while you're away.\nResets when you rebirth." % hn,
			[{"text": "Close", "style": "plain"}])
		return
	var price := float(st["next_price"])
	var can := Game.cash >= price
	var wait := Game.eta(price)
	Kit.sheet("Away time", "Companies earn for up to %d h while you're away.\nNext step: %d h. Resets when you rebirth." % [hn, int(st["next_hours"])], [
		{"text": ("Buy +1 h · " + Game.money_short(price)) if can else ("Need %s more" % Game.money_short(price - Game.cash)) + (" · " + wait if wait != "" else ""), "style": "primary", "disabled": not can, "call": func():
			if Game.buy_away_step():
				Kit.haptic("success")
				Kit.toast("Away time %d h" % int(Game.away_steps()["hours_now"]), true)
				Game.flush_changes()},
		{"text": "Close", "style": "plain"},
	])
