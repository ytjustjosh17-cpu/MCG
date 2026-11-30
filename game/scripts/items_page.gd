class_name ItemsPage
extends Page
## Items tab: your home and the collections. What they do, in plain words:
## a full set (every item in it) adds its bonus to all income for good, each
## move up the home ladder adds +1%, and any item sells back for 80%.

var _sum_pct: Label
var _sum_cash: Label
var _total: Label
var _casino_row: Row
var _casino_lock: Icon
var _casino_chev: Control
var _cols: TwoColMove
var _relic_sep: Control
var _rows := {}
var _home_art: Control
var _home_kind := ""
var _home_name: Label
var _home_sub: Label
var _steps: Label
var _move: Button
var _next: Label
var _ladder: Array = []


func _init() -> void:
	super("Items")
	wide = true   # wide screens (Plain.two_cols()): the summary on the left, the collections on the right


static func gain_h(delta: float) -> float:
	## Extra income an hour if `delta` were added to the income bonus (full
	## sets and the home add to the same bonus, which the Holding doubles).
	var k := 2.0 if Game.mergers.has("holding") else 1.0
	return Game.base_income() * delta * k / maxf(Game.global_mult(), 0.01)


static func bonus_now() -> float:
	## Income bonus from your home and full sets together.
	var b := Data.HOME_BONUS * float(Game.home)
	for c in Game.collections():
		if Game.collection_done(String(c["id"])):
			b += float(c["bonus"])
	return b


static func wait_text(cost: float) -> String:
	## Roughly how long until you can afford it. Game.afford_text() counts
	## tapping too (day 1: "a few minutes of tapping"); older games: income only.
	if Kit.desktop and Game.has_method("afford_plan"):
		# A computer: the one duration style (UI.dur), "~1d 5h", "~45m of tapping".
		var plan: Dictionary = Game.call("afford_plan", cost)
		var s := float(plan.get("s", 0.0))
		if s <= 0.0 or s == INF:
			return ""
		# An estimate reads rounded: whole days from 2 days, whole hours from 2 hours.
		if s >= 2.0 * 86400.0:
			s = roundf(s / 86400.0) * 86400.0
		elif s >= 2.0 * 3600.0:
			s = roundf(s / 3600.0) * 3600.0
		return "~" + UI.dur(s) + (" of tapping" if bool(plan.get("tap", false)) else "")
	if Game.has_method("afford_text"):
		return String(Game.call("afford_text", cost))
	return Game.eta(cost)


static func pct(v: float) -> String:
	return "+%d%%" % int(round(v * 100.0))


func build() -> void:
	if Kit.desktop:
		_build_desk()
		return
	# What all of this does for you, before anything asks for money.
	var sc := card()
	var sp := padded(sc, 16, 14)
	sp.add_theme_constant_override("separation", 4)
	sp.add_child(UI.label("Income bonus from items", 13, UI.SUB))
	var sh := HBoxContainer.new()
	sp.add_child(sh)
	_sum_pct = UI.display("+0%", 28)
	_sum_pct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(_sum_pct)
	_sum_cash = UI.label("", 15, UI.TEXT, true)
	_sum_cash.size_flags_vertical = Control.SIZE_SHRINK_END   # sits on the big number's baseline
	sh.add_child(_sum_cash)
	var how := UI.label("Finish a set to keep its bonus. Items sell back for %d%%." % int(round(Data.ITEM_RESALE * 100.0)), 13, UI.SUB)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sp.add_child(how)

	# Home: where you live, and the next step up.
	var hc := card()
	# The home picture is a button: tap it to look inside (1.2).
	var hb := Button.new()
	hb.focus_mode = Control.FOCUS_NONE
	hb.flat = true
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		hb.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	hb.custom_minimum_size = Vector2(0, 76)
	hb.clip_contents = true
	hb.pressed.connect(_look_inside)
	Kit.press_fx(hb)
	hc.add_child(hb)
	_home_art = Control.new()
	_home_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_child(_home_art)
	# Name and bonus, with "Look inside" as a clear row of its own (never
	# text over the art).
	var hp := padded(hc, 16, 4)
	var nh := HBoxContainer.new()
	hp.add_child(nh)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 2)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nh.add_child(nv)
	_home_name = UI.label("", 17, UI.TEXT, true)
	nv.add_child(_home_name)
	_home_sub = UI.label("", 13, UI.SUB)
	_home_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # one line on phones; two on a fold's cover
	nv.add_child(_home_sub)
	var inside := UI.pill("Look inside", UI.RAISED, UI.TEXT, 15, 24)
	Plain.outline(inside)   # Move is the filled one; this is a way in, not a purchase
	inside.custom_minimum_size = Vector2(0, UI.BTN_H)
	inside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inside.pressed.connect(_look_inside)
	Kit.press_fx(inside)
	nh.add_child(inside)
	# The ladder: one small step mark per home, lit up to where you are.
	var lad := HBoxContainer.new()
	lad.add_theme_constant_override("separation", 4)
	lad.custom_minimum_size = Vector2(0, 28)
	hp.add_child(lad)
	for i in range(1, Data.HOMES.size()):
		var sq := ColorRect.new()
		sq.custom_minimum_size = Vector2(0, 6)
		sq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lad.add_child(sq)
		_ladder.append(sq)
	_steps = UI.label("", 13, UI.SUB)
	_steps.custom_minimum_size = Vector2(40, 0)
	_steps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lad.add_child(_steps)
	# A normal-height button: lit when you can move, a quiet row with the
	# wait inside it when you can't (never a big greyed-out call to action).
	_move = button("", true, _on_move)
	hp.add_child(_move)
	_next = UI.label("", 13, UI.SUB)
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # one line on phones; two on a fold's cover
	hp.add_child(_next)

	# The casino lives with your lifestyle.
	var cc := card()
	_casino_row = Row.new()
	_casino_row.set_lead(CasinoPage.CasinoArt.new("roulette", 44.0))
	# Locked: a lock where the value goes, and the art dimmed.
	_casino_lock = Icon.new("lock", UI.SUB, 18.0)
	_casino_lock.size_flags_horizontal = Control.SIZE_SHRINK_END
	_casino_row.value_l.get_parent().add_child(_casino_lock)
	_casino_chev = _casino_row._h.get_child(_casino_row._h.get_child_count() - 1)   # no chevron while locked
	_casino_row.pressed.connect(func():
		Kit.tick()
		push_page.emit(CasinoPage.new()))
	cc.add_child(_casino_row)

	_total = section("Collections")   # right: "Complete 2 / 6"
	var list := card()
	var all_cols: Array = Data.COLLECTIONS + [Data.RELICS]   # relics show once unlocked in the tree
	for i in range(all_cols.size()):
		if i > 0:
			separator(list)
			if i == all_cols.size() - 1:
				_relic_sep = list.get_child(list.get_child_count() - 1)
		var col: Dictionary = all_cols[i]
		var r := Row.new()
		var cid: String = col["id"]
		r.set_lead(ItemArt.new(cid, 5, 44.0))   # each set shows its top item
		r.pressed.connect(func():
			Kit.tick()
			push_page.emit(CollectionPage.new(cid)))
		list.add_child(r)
		_rows[cid] = r
	# Wide: summary, home and casino on the left; the collections on the right.
	_cols = TwoColMove.new(body, [sc.get_parent(), hc.get_parent(), cc.get_parent()], [_total.get_parent(), list.get_parent()], 0.5)
	_fit_cols.call_deferred()
	Kit.layout_changed.connect(_fit_cols)   # after TwoColMove's own Kit.wide
	resized.connect(_fit_cols.bind(false), CONNECT_DEFERRED)   # a resize within one size class


func _fit_cols(_l := false) -> void:
	_cols.apply(Plain.two_cols())


func refresh() -> void:
	if _total == null:
		return
	if Kit.desktop:
		_dk_refresh()
		return
	var open := Game.casino_open()
	if open:
		# A very narrow row (a fold's cover): the amount without "Chips".
		var narrow := Kit.narrow()
		_casino_row.set_texts("Casino", "Slots and tables", (("" if narrow else "Chips ") + Game.money_short(Game.chips())) if Game.chips() >= 0.01 else "")
		_casino_row.sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if narrow else TextServer.AUTOWRAP_OFF
	else:
		_casino_row.set_texts("Casino", "Unlocks in the Rebirth tree", "")
	_casino_row.lead.modulate.a = 1.0 if open else 0.35
	_casino_chev.visible = open
	_casino_row.title_l.add_theme_color_override("font_color", UI.TEXT if open else UI.SUB)
	_casino_lock.visible = not open
	_casino_row.value_l.visible = open
	var now := bonus_now()
	_sum_pct.text = pct(now)
	_sum_cash.text = ("+" + Game.money_short(gain_h(now)) + " /h") if now > 0.0 and Game.base_income() > 0.0 else ""
	var h: Array = Data.HOMES[Game.home]
	if _home_kind != String(h[3]):
		_home_kind = h[3]
		for ch in _home_art.get_children():
			ch.queue_free()
		var sc := Art.Scene.new(h[3], 16.0)
		sc.seed_id = String(h[0])
		sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_home_art.add_child(sc)
	_home_name.text = h[0]
	var step := int(round(Data.HOME_BONUS * 100.0))
	_home_sub.text = ("Each move up: +%d%% income" % step) if Game.home == 0 else ("Home bonus +%d%% income" % (step * Game.home))
	for i in range(_ladder.size()):
		_ladder[i].color = UI.TEXT if i < Game.home else UI.RAISED
	_steps.text = "%d / %d" % [Game.home, _ladder.size()]
	var nc := Game.next_home_cost()
	_move.visible = nc > 0.0
	if nc > 0.0:
		var can := Game.cash >= nc
		var wait := wait_text(nc)
		if can:
			_move.text = "Move up · " + Game.money_short(nc)
		else:
			_move.text = Game.money_short(nc) + ((" · afford in " + wait) if wait != "" else "")
		Page.set_enabled(_move, can)
		var g := gain_h(Data.HOME_BONUS)
		_next.text = "Next: %s, +%d%% income" % [String(Data.HOMES[Game.home + 1][0]), step] + ((" (+" + Game.money_short(g) + " /h)") if g >= 1.0 else "")
	else:
		_next.text = "Top home"
	var done := 0
	var relics := Game.rb("u_relics") > 0.0
	_rows["relics"].visible = relics
	if _relic_sep:
		_relic_sep.visible = relics
	for col in Game.collections():
		var cid: String = col["id"]
		var n := Game.collection_count(cid)
		var total: int = col["items"].size()
		var b := float(col["bonus"])
		var sub := ""
		if n == total:
			done += 1
			sub = "Done · %s income" % pct(b)
		else:
			sub = "Full set %s income" % pct(b)   # the £ an hour lives on the set's page
		var r: Row = _rows[cid]
		r.set_texts(col["name"], sub, "%d / %d" % [n, total])
	_total.text = "Complete %d / %d" % [done, Game.collections().size()]


class CollectionPage extends Page:
	## One set: what finishing it gives, how far you are, and each item with
	## what buying it does.
	var cid := ""
	var _hero_art: ItemArt
	var _bonus: Label
	var _gain: Label
	var _bar: ProgressBar
	var _have: Label
	var _left: Label
	var _rows: Array = []
	var _bought_at := {}  # row index -> ms; a quick second tap must not offer to sell
	var _two: TwoColMove

	func _init(c := "") -> void:
		cid = c
		super(Game.collection(c)["name"], true)
		wide = true   # wide screens (Plain.two_cols()): the set card on the left, the items on the right

	func build() -> void:
		if Kit.desktop:
			_build_desk()
			return
		var col := Game.collection(cid)
		# The reward, first and big.
		var hc := card()
		var hp := padded(hc, 16, 14)
		hp.add_theme_constant_override("separation", 10)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 14)
		hp.add_child(top)
		_hero_art = ItemArt.new(cid, col["items"].size() - 1, 72.0)
		_hero_art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(_hero_art)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(tv)
		tv.add_child(UI.label("Full set bonus", 13, UI.SUB))
		_bonus = UI.display("", 28)
		tv.add_child(_bonus)
		_gain = UI.label("", 13, UI.SUB)
		tv.add_child(_gain)
		# How far through the set you are, and what's left to pay.
		_bar = ProgressBar.new()
		_bar.show_percentage = false
		_bar.max_value = col["items"].size()
		_bar.custom_minimum_size = Vector2(0, 6)
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_theme_stylebox_override("background", UI.box(UI.TRACK, 3))
		_bar.add_theme_stylebox_override("fill", UI.box(UI.TEXT, 3))
		hp.add_child(_bar)
		var lh := HBoxContainer.new()
		hp.add_child(lh)
		_have = UI.label("", 13, UI.SUB)
		_have.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lh.add_child(_have)
		_left = UI.label("", 13, UI.SUB)
		lh.add_child(_left)
		var list := card()
		for i in range(col["items"].size()):
			if i > 0:
				separator(list)
			var r := Row.new("", "", false)
			var idx := i
			r.set_lead(ItemArt.new(cid, i, 48.0))   # each item has its own picture
			r.custom_minimum_size.y = 62   # every row the same height, with or without a sub-line
			r.pressed.connect(func(): _tap(idx))
			list.add_child(r)
			_rows.append(r)
		_two = TwoColMove.new(body, [hc.get_parent()], [list.get_parent()])
		_fit_cols.call_deferred()
		Kit.layout_changed.connect(_fit_cols)   # after TwoColMove's own Kit.wide
		resized.connect(_fit_cols.bind(false), CONNECT_DEFERRED)   # a resize within one size class

	func _fit_cols(_l := false) -> void:
		_two.apply(Plain.two_cols())

	func _bonus_text() -> String:
		return ItemsPage.pct(float(Game.collection(cid)["bonus"])) + " income"

	func refresh() -> void:
		if Kit.desktop:
			if _dk_t != null:
				_refresh_desk()
			return
		var col := Game.collection(cid)
		var total: int = col["items"].size()
		var have := Game.collection_count(cid)
		var done := Game.collection_done(cid)
		var b := float(col["bonus"])
		# The set's top piece, always drawn properly; faded until the set is done.
		_hero_art.set_owned(true)
		_hero_art.modulate.a = 1.0 if done else 0.55
		_bonus.text = _bonus_text()
		var g := ItemsPage.gain_h(b)
		if done:
			_gain.text = "Until you rebirth" + ((" · +" + Game.money_short(g) + " /h") if g >= 1.0 else "")
		else:
			_gain.text = ("+" + Game.money_short(g) + " /h at your income now") if g >= 1.0 else "Adds to all your income"
		_bar.value = have
		_have.text = "%d of %d owned" % [have, total]
		var cost_left := 0.0
		for i in range(total):
			if not Game.item_owned(cid, i):
				cost_left += float(col["items"][i][1])
		_left.text = "" if done else Game.money_short(cost_left) + " to finish"
		var next := -1
		for i in range(_rows.size()):
			var it: Array = col["items"][i]
			var r: Row = _rows[i]
			(r.lead as ItemArt).set_owned(Game.item_owned(cid, i))
			var price := float(it[1])
			if Game.item_owned(cid, i):
				r.set_texts(it[0], "Owned")
				# Plain text: selling is there if you want it, never a call to action.
				BusinessPage.plain_value(r, "Sell " + Game.money_short(price * Data.ITEM_RESALE), UI.SUB)
				continue
			var can := Game.cash >= price
			# Only the next one to buy says what it does (repeating it on
			# every row was noise); the last missing one says it finishes.
			var sub := "Completes the set" if have == total - 1 else ""
			if next < 0:
				next = i
				var wait := ItemsPage.wait_text(price)
				if sub == "":
					sub = "Next · %d of %d" % [have + 1, total]
				if not can and wait != "":
					sub = "Afford in " + wait   # one idea per line, so "~4 min of tapping" fits
			r.set_texts(it[0], sub)
			# Only the next one, when you can pay, is a filled pill (the list's one
			# action); every other price is plain text, dimmer when out of reach.
			if can and i == next:
				BusinessPage.price_pill(r, Game.money_short(price), true)
			else:
				Plain.price(r, Game.money_short(price), UI.TEXT if can else UI.SUB)

	# ---- desktop (Kit.desktop) -----------------------------------------------
	# In the inspector: the reward and progress in one panel, then the items
	# as a table with a Buy (or Sell) button on each line.

	var _dk_t: DeskTable
	var _dk_btns: Array = []

	func _build_desk() -> void:
		var col := Game.collection(cid)
		var hp := DeskPanel.new("")
		body.add_child(hp)
		var top := Plain.desk_row(14)
		hp.body.add_child(top)
		_hero_art = ItemArt.new(cid, col["items"].size() - 1, 64.0)
		_hero_art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(_hero_art)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(tv)
		tv.add_child(DeskUI.caption("Full set bonus"))
		_bonus = UI.display("", Kit.fs_figure())
		tv.add_child(_bonus)
		_gain = DeskUI.caption("")
		tv.add_child(_gain)
		_bar = Plain.desk_bar(4.0)
		_bar.max_value = col["items"].size()
		hp.body.add_child(_bar)
		var lh := Plain.desk_row(8)
		hp.body.add_child(lh)
		_have = DeskUI.caption("")
		_have.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lh.add_child(_have)
		_left = DeskUI.caption("")
		lh.add_child(_left)
		var ip := DeskPanel.new("Items", true)
		body.add_child(ip)
		_dk_t = DeskTable.new([
			{"key": "name", "title": "Item", "min": 100, "semibold": true, "sortable": false},
			{"key": "price", "title": "Price", "width": 80, "align": "right", "sortable": false},
			{"key": "act", "title": "", "width": 76, "align": "right", "sortable": false},
		])
		_dk_t.selectable = false
		_dk_t.row_height = 48
		ip.body.add_child(_dk_t)
		for i in range(col["items"].size()):
			var idx := i
			var art := ItemArt.new(cid, i, 32.0)
			art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_rows.append(art)
			var b := DeskUI.button("", "secondary")
			b.custom_minimum_size = Vector2(68, 28)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.pressed.connect(func(): _tap(idx))
			_dk_btns.append(b)

	func _refresh_desk() -> void:
		var col := Game.collection(cid)
		var items: Array = col["items"]
		var total: int = items.size()
		var have := Game.collection_count(cid)
		var done := Game.collection_done(cid)
		var b := float(col["bonus"])
		_hero_art.set_owned(true)
		_hero_art.modulate.a = 1.0 if done else 0.55
		_bonus.text = _bonus_text()
		var g := ItemsPage.gain_h(b)
		if done:
			_gain.text = "Until you rebirth" + ((" · " + Plain.per_h(g, true)) if g >= 1.0 else "")
		else:
			_gain.text = (Plain.per_h(g, true) + " at your income now") if g >= 1.0 else "Adds to all your income"
		_bar.value = have
		_have.text = "%d of %d owned" % [have, total]
		var cost_left := 0.0
		for i in range(total):
			if not Game.item_owned(cid, i):
				cost_left += float(items[i][1])
		_left.text = "" if done else Game.money_short(cost_left) + " to finish"
		var rows: Array = []
		var next := -1
		for i in range(total):
			var it: Array = items[i]
			var price := float(it[1])
			var own := Game.item_owned(cid, i)
			(_rows[i] as ItemArt).set_owned(own)
			var bt: Button = _dk_btns[i]
			var tip := ""
			if own:
				bt.text = "Sell"
				Page.set_enabled(bt, true, false)   # the same outlined button as Buy, so it reads as one
				bt.tooltip_text = "Sell for %s (%d%%)" % [Game.money_short(price * Data.ITEM_RESALE), int(round(Data.ITEM_RESALE * 100.0))]
				tip = "Owned"
			else:
				if next < 0:
					next = i
				var can := Game.cash >= price
				bt.text = "Buy"
				Plain.desk_enabled(bt, can)
				var wait := ItemsPage.wait_text(price)
				bt.tooltip_text = ("Buy for " + Game.money(price)) if can else ("Need %s more" % Game.money_short(price - Game.cash) + (" · afford in " + wait if wait != "" else ""))
				tip = "Completes the set" if have == total - 1 else ("Next to buy" if i == next else "")
			rows.append({"id": str(i), "lead": _rows[i], "tip": (String(it[0]) + ("\n" + tip if tip != "" else "")),
				"cells": {"name": it[0], "price": "Owned" if own else Game.money_short(price), "act": bt},
				"colors": {"price": Plain.sub_col() if own or Game.cash < price else UI.TEXT}})
		_dk_t.set_rows(rows)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			for n in _dk_btns + _rows:
				if is_instance_valid(n) and (n as Node).get_parent() == null:
					(n as Node).free()

	func _tap(i: int) -> void:
		var it: Array = Game.collection(cid)["items"][i]
		if Game.item_owned(cid, i):
			if Time.get_ticks_msec() - int(_bought_at.get(i, -100000)) < 600:
				return  # double tap after buying: ignore, don't offer to sell
			var note := "The set bonus stops until you buy it back." if Game.collection_done(cid) else ""
			Kit.alert("Sell for %s (%d%%)?" % [Game.money_short(float(it[1]) * Data.ITEM_RESALE), int(round(Data.ITEM_RESALE * 100.0))], note, [
				{"text": "Keep", "style": "primary"},
				{"text": "Sell", "style": "secondary", "call": func():
					Game.sell_item(cid, i)
					Kit.toast("Sold")},
			])
		elif Game.buy_item(cid, i):
			_bought_at[i] = Time.get_ticks_msec()
			Kit.tick(20)
			if Game.collection_done(cid):
				Kit.haptic("success")
				Kit.toast("Set done · " + _bonus_text() + " until you rebirth", true)
			else:
				Kit.toast("Bought %s · %d of %d" % [String(it[0]), Game.collection_count(cid), Game.collection(cid)["items"].size()], true)
		else:
			Kit.toast("Need " + Game.money_short(float(it[1]) - Game.cash) + " more")


func _look_inside() -> void:
	Kit.tick()
	push_page.emit(HomePage.new())


func _on_move() -> void:
	var nc := Game.next_home_cost()
	if nc <= 0.0:
		return
	var nh: Array = Data.HOMES[Game.home + 1]
	Kit.sheet(nh[0], "+%d%% income until you rebirth" % int(round(Data.HOME_BONUS * 100.0)), [
		{"text": "Move for " + Game.money_short(nc), "style": "primary", "call": func():
			if Game.move_home():
				Kit.haptic("success")
				Motion.pop(_home_name, 1.08)
				Kit.toast("Moved to " + String(nh[0]), true)},
		{"text": "Not yet", "style": "plain"},
	])


# ---- desktop (Kit.desktop) ---------------------------------------------------
# The bonus in figures across the top; the collections as a grid of tiles
# (full rows: 6, 3 or 2 across for six sets; hover for what is in the set,
# click to open it in the inspector) and under it the next item to buy in
# each set (its price, and when you can afford it); your home and the casino
# in a column beside them, or above them when the page is narrow. Panels end
# at their content.

const DK_TILE_W := 156.0
const DK_LEFT_W := 340.0
var _dk_stats: Array = []
var _dk_how: Label   # the line under the figures: the bonus's base, how sets work
var _dk_split: BoxContainer
var _dk_left: VBoxContainer
var _dk_grid: GridContainer
var _dk_sets: DeskPanel
var _dk_tiles := {}       # collection id -> {btn, bar, count, bonus, art}
var _dk_home: DeskPanel
var _dk_casino: DeskPanel
var _dk_main: VBoxContainer   # the sets and the next buys
var _dk_n := -1              # how many sets the grid was tiled for
var _dk_next: DeskPanel
var _dk_next_t: DeskTable
var _dk_next_art := {}        # "cid:i" -> ItemArt (reused)
var _dk_cas_sub: Label
var _dk_cas_btn: Button
var _dk_cas_art: Control
var _dk_wide := -1


func _fit_column() -> void:
	if Kit.desktop:
		Plain.desk_fit(self)
		_dk_arrange()
		return
	super()


func _build_desk() -> void:
	var sp := DeskPanel.new("")
	body.add_child(sp)
	_dk_stats = Plain.desk_stats(sp.body, [
		["Income bonus", "Full sets and your home add to all income until you rebirth", true],
		["Adds to income", ""],
		["Sets complete", "A set counts once you own every item in it"],
		["Home", "Each move up adds +%d%% income" % int(round(Data.HOME_BONUS * 100.0))],
	])
	_dk_stats[0].size_flags_stretch_ratio = 1.4
	_sum_pct = _dk_stats[0].val
	var how := DeskUI.caption("")
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sp.body.add_child(how)
	_dk_how = how
	_dk_split = BoxContainer.new()
	_dk_split.add_theme_constant_override("separation", 16)
	body.add_child(_dk_split)
	_dk_main = Plain.desk_col(16)
	_dk_left = Plain.desk_col(16)
	_dk_left.size_flags_horizontal = Control.SIZE_FILL
	_dk_left.custom_minimum_size.x = DK_LEFT_W
	# Collections: a grid of tiles.
	_dk_sets = DeskPanel.new("Collections")
	_total = UI.label("", Kit.fs_caption(), Plain.sub_col())
	_dk_sets.header_right.add_child(_total)
	_dk_grid = GridContainer.new()
	_dk_grid.add_theme_constant_override("h_separation", 12)
	_dk_grid.add_theme_constant_override("v_separation", 12)
	_dk_sets.body.add_child(_dk_grid)
	for col in Data.COLLECTIONS + [Data.RELICS]:
		_dk_grid.add_child(_dk_tile(col))
	_dk_main.add_child(_dk_sets)
	# The next buy in each set, cheapest first.
	_dk_next = DeskPanel.new("Next to buy", true)
	_dk_next_t = DeskTable.new([
		{"key": "name", "title": "Item", "min": 120, "semibold": true, "sortable": false},
		{"key": "set", "title": "Set", "min": 90, "ratio": 0.7, "sortable": false},
		{"key": "price", "title": "Price", "width": 80, "align": "right", "sortable": false},
		{"key": "when", "title": "Afford", "width": 120, "align": "right", "sortable": false, "tip": "When your cash covers it at your income now"},
	])
	_dk_next_t.name = "NextItems"
	_dk_next_t.selectable = false
	_dk_next_t.row_clicked.connect(func(id):
		Kit.tick()
		push_page.emit(CollectionPage.new(String(id).get_slice(":", 0))))
	_dk_next.body.add_child(_dk_next_t)
	_dk_main.add_child(_dk_next)
	_dk_split.add_child(_dk_main)
	_dk_split.add_child(_dk_left)
	# Home: the picture, the ladder, the next move.
	_dk_home = DeskPanel.new("Home")
	_dk_left.add_child(_dk_home)
	var inside := DeskUI.button("Look inside", "plain", "Walk round your home")
	inside.custom_minimum_size.y = 28
	inside.pressed.connect(_look_inside)
	_dk_home.header_right.add_child(inside)
	var hb := Button.new()
	hb.focus_mode = Control.FOCUS_NONE
	hb.tooltip_text = "Look inside"
	for st in ["normal", "pressed", "focus", "disabled"]:
		hb.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var ring := UI.box(Color(0, 0, 0, 0), Kit.radius())
	ring.draw_center = false
	ring.set_border_width_all(1)
	ring.border_color = Plain.sub_col()
	hb.add_theme_stylebox_override("hover", ring)   # the picture is a way in: a thin edge on hover
	hb.set_meta("own_hover", true)
	hb.custom_minimum_size = Vector2(0, 112)
	hb.clip_contents = true
	hb.pressed.connect(_look_inside)
	_dk_home.body.add_child(hb)
	_home_art = Control.new()
	_home_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_child(_home_art)
	_home_name = UI.label("", Kit.fs_body(), UI.TEXT, true)
	_dk_home.body.add_child(_home_name)
	_home_sub = UI.label("", Kit.fs_caption(), Plain.sub_col())
	_dk_home.body.add_child(_home_sub)
	var lad := Plain.desk_row(3)
	_dk_home.body.add_child(lad)
	for i in range(Data.HOMES.size()):   # one mark per home, the first included (home 7 of 9, as its page says)
		var sq := ColorRect.new()
		sq.custom_minimum_size = Vector2(0, 4)
		sq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lad.add_child(sq)
		_ladder.append(sq)
	_steps = UI.label("", Kit.fs_caption(), Plain.sub_col())
	_steps.custom_minimum_size = Vector2(40, 0)
	_steps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lad.add_child(_steps)
	_move = DeskUI.button("", "primary")
	_move.pressed.connect(func():
		if _move.get_meta("blocked", false):
			Motion.shake(_move)
			return
		_on_move())
	_dk_home.body.add_child(_move)
	_next = UI.label("", Kit.fs_caption(), Plain.sub_col())
	_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dk_home.body.add_child(_next)
	# The casino: a line and a way in.
	_dk_casino = DeskPanel.new("Casino")
	_dk_left.add_child(_dk_casino)
	var ch := Plain.desk_row(12)
	_dk_casino.body.add_child(ch)
	_dk_cas_art = CasinoPage.CasinoArt.new("roulette", 36.0)
	_dk_cas_art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ch.add_child(_dk_cas_art)
	_dk_cas_sub = UI.label("", Kit.fs_secondary(), Plain.sub_col())
	_dk_cas_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dk_cas_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dk_cas_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ch.add_child(_dk_cas_sub)
	_dk_cas_btn = DeskUI.button("Open", "secondary")
	_dk_cas_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dk_cas_btn.pressed.connect(func():
		Kit.tick()
		push_page.emit(CasinoPage.new()))
	ch.add_child(_dk_cas_btn)


func _dk_tile(col: Dictionary) -> Control:
	## One set: its top item, name, how far you are, and its bonus.
	var cid: String = col["id"]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(DK_TILE_W, 0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := UI.box(UI.BG, 8)
	n.set_border_width_all(1)
	n.border_color = UI.DESK_LINE
	var hv := n.duplicate() as StyleBoxFlat
	hv.bg_color = UI.BG.lerp(UI.TEXT, 0.06)
	hv.border_color = UI.DIM
	var pr := n.duplicate() as StyleBoxFlat
	pr.bg_color = UI.BG.lerp(UI.TEXT, 0.1)
	for st in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, n)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", pr)
	b.set_meta("own_hover", true)
	b.pressed.connect(func():
		Kit.tick()
		push_page.emit(CollectionPage.new(cid)))
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	b.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	var art := ItemArt.new(cid, (col["items"] as Array).size() - 1, 64.0)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(art)
	var name_l := UI.label(String(col["name"]), Kit.fs_body(), UI.TEXT, true)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(name_l)
	var bar := Plain.desk_bar(4.0)
	bar.max_value = (col["items"] as Array).size()
	v.add_child(bar)
	var h := Plain.desk_row(6)
	v.add_child(h)
	var cnt := UI.label("", Kit.fs_caption(), Plain.sub_col())
	cnt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(cnt)
	var bon := UI.label("", Kit.fs_caption(), Plain.sub_col(), true)
	h.add_child(bon)
	# The layout needs the tile's own height: the margin box sizes the button.
	m.resized.connect(func(): b.custom_minimum_size.y = m.get_combined_minimum_size().y)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dk_tiles[cid] = {"btn": b, "bar": bar, "count": cnt, "bonus": bon, "art": art}
	return b


func _dk_arrange() -> void:
	if _dk_split == null:
		return
	var cw := Plain.desk_width()
	var wide := cw >= DK_LEFT_W + 16.0 + 3.0 * DK_TILE_W + 2.0 * 12.0 + 32.0
	if int(wide) != _dk_wide:
		_dk_wide = int(wide)
		_dk_split.vertical = not wide
		_dk_left.custom_minimum_size.x = DK_LEFT_W if wide else 0.0
		# Narrow: home and the casino first (as on phones), then the sets.
		_dk_split.move_child(_dk_left, 0 if not wide else 1)
	var gw := (cw - (DK_LEFT_W + 16.0 if wide else 0.0)) - 32.0
	_dk_n = Game.collections().size()
	_dk_grid.columns = full_rows(_dk_n, clampi(int((gw + 12.0) / (DK_TILE_W + 12.0)), 2, 8))


static func full_rows(n: int, most: int) -> int:
	## Tiles a row so the grid has no half-empty last row where it can: the
	## most columns (up to `most`) that leave the fewest gaps (6 sets: 6, 3
	## or 2 across; 7: 7, else 4 and 3).
	var best := clampi(most, 1, maxi(1, n))
	var gaps := 1 << 20
	for c in range(clampi(most, 1, maxi(1, n)), 1, -1):
		var g := (c - n % c) % c
		if g < gaps:
			gaps = g
			best = c
	return best


func _dk_refresh() -> void:
	var now := bonus_now()
	_dk_stats[0].set_value(pct(now))
	_dk_stats[1].set_value(Plain.per_h(gain_h(now), true) if now > 0.0 and Game.base_income() > 0.0 else "-")
	# Name the base: the bonus is a % of income before every bonus (gain_h).
	var before := gain_h(1.0)
	var based := now > 0.0 and before > 0.0
	_dk_stats[1].tooltip_text = ("%s of %s, your income before bonuses (achievements, sets and home)" % [pct(now), Plain.per_h(before)]) if based else "What the bonus adds an hour at your income now"
	var ht := ("The bonus is %s of %s, your income before bonuses. " % [pct(now), Plain.per_h(before)] if based else "") + "Finish a set to keep its bonus. Items sell back for %d%%." % int(round(Data.ITEM_RESALE * 100.0))
	if _dk_how.text != ht:
		_dk_how.text = ht
	_dk_stats[3].set_value("%d of %d" % [Game.home + 1, Data.HOMES.size()])   # counted as the home's own page counts
	# Home.
	var h: Array = Data.HOMES[Game.home]
	if _home_kind != String(h[3]):
		_home_kind = h[3]
		for c in _home_art.get_children():
			c.queue_free()
		var sc := Art.Scene.new(h[3], float(Kit.radius()))
		sc.seed_id = String(h[0])
		sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_home_art.add_child(sc)
	_home_name.text = h[0]
	var step := int(round(Data.HOME_BONUS * 100.0))
	_home_sub.text = ("Each move up: +%d%% income" % step) if Game.home == 0 else ("Home bonus +%d%% income" % (step * Game.home))
	for i in range(_ladder.size()):
		_ladder[i].color = UI.TEXT if i <= Game.home else UI.RAISED
	_steps.text = "%d / %d" % [Game.home + 1, _ladder.size()]
	var nc := Game.next_home_cost()
	_move.visible = nc > 0.0
	if nc > 0.0:
		var can := Game.cash >= nc
		var wait := wait_text(nc)
		var t := ("Move up · " + Game.money_short(nc)) if can else Game.money_short(nc) + ((" · afford in " + wait) if wait != "" else "")
		if _move.text != t:
			_move.text = t
		Plain.desk_enabled(_move, can, true)
		var g := gain_h(Data.HOME_BONUS)
		_next.text = "Next: %s, +%d%% income" % [String(Data.HOMES[Game.home + 1][0]), step] + ((" (" + Plain.per_h(g, true) + ")") if g >= 1.0 else "")
	else:
		_next.text = "Top home"
	# Casino.
	var open := Game.casino_open()
	_dk_cas_sub.text = ("Slots and tables" + (" · chips " + Game.money_short(Game.chips()) if Game.chips() >= 0.01 else "")) if open else "Unlocks in the Rebirth tree"
	_dk_cas_art.modulate.a = 1.0 if open else 0.35
	_dk_cas_btn.visible = open
	# Sets.
	var done := 0
	(_dk_tiles["relics"]["btn"] as Control).visible = Game.rb("u_relics") > 0.0
	for col in Game.collections():
		var cid: String = col["id"]
		var t: Dictionary = _dk_tiles[cid]
		var items: Array = col["items"]
		var n := Game.collection_count(cid)
		var total := items.size()
		var b := float(col["bonus"])
		var full := n == total
		if full:
			done += 1
		(t["bar"] as ProgressBar).value = n
		(t["count"] as Label).text = "Done" if full else "%d / %d" % [n, total]
		(t["bonus"] as Label).text = pct(b)
		(t["bonus"] as Label).add_theme_color_override("font_color", UI.TEXT if full else Plain.sub_col())
		(t["art"] as ItemArt).set_owned(true)
		(t["art"] as Control).modulate.a = 1.0 if full else 0.55
		var tip := "%s: the full set adds %s income" % [String(col["name"]), pct(b)]
		var g := gain_h(b)
		if g >= 1.0:
			tip += " (%s now)" % Plain.per_h(g)
		tip += "\n"
		var left := 0.0
		for i in total:
			var own := Game.item_owned(cid, i)
			tip += "\n%s  %s" % [String(items[i][0]), "owned" if own else Game.money_short(float(items[i][1]))]
			if not own:
				left += float(items[i][1])
		if left > 0.0:
			tip += "\n\n%s to finish. Click to open." % Game.money_short(left)
		(t["btn"] as Control).tooltip_text = tip
	_dk_stats[2].set_value("%d of %d" % [done, Game.collections().size()])
	_total.text = "Complete %d / %d" % [done, Game.collections().size()]
	if _dk_n != Game.collections().size():
		_dk_arrange()   # relics joined: tile the rows again
	_dk_refresh_next()


func _dk_refresh_next() -> void:
	## The cheapest item you don't own in each set (the price the set's page
	## charges), cheapest first, with when your cash covers it.
	var rows: Array = []
	for col in Game.collections():
		var cid: String = col["id"]
		var items: Array = col["items"]
		var pick := -1
		for i in items.size():
			if not Game.item_owned(cid, i) and (pick < 0 or float(items[i][1]) < float(items[pick][1])):
				pick = i
		if pick < 0:
			continue
		var price := float(items[pick][1])
		var can := Game.cash >= price
		var key := "%s:%d" % [cid, pick]
		var art: ItemArt = _dk_next_art.get(key, null)
		if art == null:
			art = ItemArt.new(cid, pick, 24.0)
			art.set_owned(true)
			art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_dk_next_art[key] = art
		var wait := "" if can else wait_text(price)
		var left := items.size() - Game.collection_count(cid)
		rows.append({"id": key, "lead": art, "sort": {"price": price},
			"tip": "%s, %s set\n%s%s. Click to open the set." % [String(items[pick][0]), String(col["name"]), "Completes the set" if left == 1 else "%d left to finish the set" % left, "" if can else " · need %s more" % Game.money_short(price - Game.cash)],
			"cells": {"name": String(items[pick][0]), "set": String(col["name"]), "price": Game.money_short(price), "when": "Now" if can else (wait if wait != "" else "-")},
			"colors": {"price": Plain.afford_col(can), "when": Plain.afford_col(can), "set": Plain.sub_col()}})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["sort"]["price"]) < float(b["sort"]["price"]))
	_dk_next_t.set_rows(rows)
	_dk_next.visible = not rows.is_empty()


func _notification(what: int) -> void:
	# Pictures waiting out of the next-buys table go with the page.
	if what == NOTIFICATION_PREDELETE:
		for a in _dk_next_art.values():
			if is_instance_valid(a) and (a as Node).get_parent() == null:
				(a as Node).free()
