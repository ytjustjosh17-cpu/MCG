class_name BusinessPage
extends Page
## Business tab: income, the free double-income boost and your companies.

var _income: CountLabel
var _income_row: HBoxContainer
var _boost: Row
var _count: Label
var _list: AdaptiveCols   # one column on phones, two or three when wide
var _cards := {}
var _empty: Control
var _actions: HBoxContainer
var _more: Button
var _deal_row: Row
var _deal_card: Control

signal deal_open
var _boost_card: Control


var _head: HBoxContainer      # income (left) and, sideways, New and More (right)
var _income_box: VBoxContainer


func _init() -> void:
	super("Business")
	wide = true   # wide screens: companies in two or three columns across the width


func _ready() -> void:
	super()
	Kit.layout_changed.connect(func(_l: bool): _arrange())
	_arrange()


func _arrange() -> void:
	## One column: income, boost, New/More, then one column of companies.
	## Wide: income with New/More beside it, and companies two or three
	## across (AdaptiveCols reflows itself).
	if _head == null:
		return
	var land := Kit.wide
	if land and _actions.get_parent() != _head:
		_actions.get_parent().remove_child(_actions)
		_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_head.add_child(_actions)
	elif not land and _actions.get_parent() == _head:
		_head.remove_child(_actions)
		body.add_child(_actions)
		body.move_child(_actions, _boost_card.get_index() + 1)


func build() -> void:
	# Income: the big Tanker number with "/h" beside it (the "/h" says what it is).
	_head = HBoxContainer.new()
	_head.add_theme_constant_override("separation", 24)
	body.add_child(_head)
	_income_box = VBoxContainer.new()
	_income_box.add_theme_constant_override("separation", 0)
	_head.add_child(_income_box)
	_income_row = HBoxContainer.new()
	_income_row.add_theme_constant_override("separation", 6)
	_income_box.add_child(_income_row)
	_income = CountLabel.new(Game.money_short)
	_income.add_theme_font_size_override("font_size", 28)   # 28, so it doesn't fight the cash pill
	_income.add_theme_font_override("font", UI.DISPLAY)
	_income.add_theme_color_override("font_color", UI.TEXT)
	_income_row.add_child(_income)
	var ph := UI.label("/h", 15, UI.SUB)
	ph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_income_row.add_child(ph)
	var c := card()
	_boost_card = c.get_parent()
	_boost = Row.new("bolt", "", false)
	(_boost.lead as Icon).set_style(UI.TEXT)   # one red per screen: the tab already has it
	_boost.pressed.connect(_on_boost)
	c.add_child(_boost)
	# One row of actions: New, and everything else in a drop-down.
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 8)
	body.add_child(_actions)
	_actions.add_child(button("+ New", true, func(): push_page.emit(StartBusinessPage.new())))
	_more = Kit.drop_pill("More")
	_more.add_theme_font_size_override("font_size", 17)
	_more.custom_minimum_size = Vector2(0, 48)
	outline(_more, UI.TEXT)   # one filled button here: + New
	_more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_more.pressed.connect(_on_more)
	Kit.press_fx(_more)
	_actions.add_child(_more)
	# A deal waiting quietly (when deal pop-ups are turned off).
	var dc := card()
	_deal_row = Row.new("sparkle")
	_deal_row.pressed.connect(func():
		Kit.tick()
		deal_open.emit())
	dc.add_child(_deal_row)
	_deal_card = dc.get_parent()
	_count = section("My companies")
	_list = AdaptiveCols.new(3)
	body.add_child(_list)
	# Empty state: one clear way forward.
	var first: Dictionary = Data.BUSINESSES[0]
	var er := Row.new("business")
	er.custom_minimum_size = Vector2(0, 72)
	er.set_texts("Open a company", "Earns while you're away", Game.money_short(float(first["cost"])))
	er.pressed.connect(func():
		Kit.tick()
		push_page.emit(StartBusinessPage.new()))
	var ec := card(_list)
	ec.add_child(er)
	_empty = ec.get_parent()
	(_empty as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func refresh() -> void:
	if _income == null:
		return
	_income.set_value(Game.business_per_hour())
	var has := Game.companies() > 0
	_boost_card.visible = has
	_head.visible = has
	_actions.visible = has
	_count.get_parent().visible = has
	if Game.ibost_active():
		_boost.set_texts("×2 income on", "", "")
		plain_value(_boost, Game.clock(Game.ibost_left()) + " left", UI.TEXT)
	elif Game.ibost_ready():
		_boost.set_texts("×2 income", "4 hours, then it rests", "")
		price_pill(_boost, "Start", false)   # a quiet pill: the action, not a second primary
	else:
		_boost.set_texts("×2 income", "", "")
		plain_value(_boost, "Ready in " + Game.clock(Game.ibost_cooldown_left()))
	_count.text = "%d of %d" % [Game.companies(), Game.businesses().size()]
	_deal_card.visible = not Game.deal.is_empty()   # deals wait here, never pop up
	if _deal_card.visible:
		_deal_row.set_texts(String(Game.deal.get("title", "Deal")), String(Game.deal.get("text", "")))
		plain_value(_deal_row, "Deal", UI.TEXT)
	_empty.visible = not has
	for b in Game.businesses():
		var id: String = b["id"]
		if Game.owns(id) and not _cards.has(id):
			var bc := BizCard.new(id)
			bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bc.pressed.connect(func():
				Kit.tick()
				push_page.emit(BusinessDetail.new(id)))
			Kit.press_fx(bc)
			_list.add_child(bc)
			_cards[id] = bc
		if _cards.has(id):
			(_cards[id] as BizCard).refresh()



func _fill_plan() -> Array:
	## Dry run of Fill all (cheapest first): [units, total cost].
	var units := {}
	for id in Game.biz.keys():
		units[id] = int(Game.biz[id]["units"])
	var cash := Game.cash
	var n := 0
	var total := 0.0
	while n < 1000:
		var best := ""
		var best_p := INF
		for id in units.keys():
			if int(units[id]) < Game.capacity(id):
				var p := Data.unit_price(Data.business(id), int(units[id]) - 1)
				if p < best_p:
					best = id
					best_p = p
		if best == "" or cash < best_p:
			break
		cash -= best_p
		total += best_p
		units[best] = int(units[best]) + 1
		n += 1
	return [n, total]


func _expand_plan() -> Array:
	## Dry run of Expand all (cheapest first): [count, total cost].
	var ids := Game.expandable()
	ids.sort_custom(func(a, b): return Game.expansion_cost(a) < Game.expansion_cost(b))
	var cash := Game.cash
	var n := 0
	var total := 0.0
	for id in ids:
		var c := Game.expansion_cost(id)
		if cash < c:
			continue
		cash -= c
		total += c
		n += 1
	return [n, total]


func _on_more() -> void:
	Kit.tick()
	var opts: Array = []
	var fill := _fill_plan()
	if int(fill[0]) > 0:
		opts.append(["fill", "Fill all · " + Game.money_short(float(fill[1]))])
	var ex := _expand_plan()
	if int(ex[0]) > 0:
		opts.append(["expand", "Expand %d · %s" % [ex[0], Game.money_short(float(ex[1]))]])
	opts.append(["mergers", "Mergers"])
	opts.append(["office", "Head office · %d/%d" % [Game.upgrades.size(), Data.UPGRADES.size()]])
	Kit.pick("More", opts, "", _on_more_pick)


func _on_more_pick(v) -> void:
	if v == "fill":
		_on_fill()
	elif v == "expand":
		_on_expand_all()
	elif v == "mergers":
		push_page.emit(MergersPage.new())
	elif v == "office":
		push_page.emit(HeadOfficePage.new())


func _on_fill() -> void:
	var n := Game.fill_all()
	if n > 0:
		Kit.haptic("success")
		Kit.toast("Bought %d unit%s" % [n, "" if n == 1 else "s"], true)
		Game.flush_changes()


func _on_expand_all() -> void:
	var n := Game.expand_all()
	if n > 0:
		Kit.haptic("success")
		Kit.toast("%d expanding" % n, true)
		Game.flush_changes()


func _on_boost() -> void:
	if Game.start_ibost():
		Kit.tick(20)
		Kit.toast("×2 income for 4 h", true)
	elif Game.companies() == 0:
		Kit.toast("Open a company first")
	elif not Game.ibost_active():
		Kit.toast("Ready in " + Game.clock(Game.ibost_cooldown_left()))


# ---- one-shot buttons -------------------------------------------------------

const ONCE_MS := 450   # a second tap this soon is the same tap (a fast double tap)


static func once(n: Object, ms := ONCE_MS) -> bool:
	## For a button that should act once per tap (buy the next upgrade, merge,
	## start): true for the first tap, false for another within ms, so a fast
	## double tap can't do it twice before the page has redrawn.
	var t := Time.get_ticks_msec()
	if n.has_meta("once_ms") and t - int(n.get_meta("once_ms")) < ms:
		return false
	n.set_meta("once_ms", t)
	return true


# ---- price pills (shared by the Business and Items pages) ------------------

static func price_pill(r: Row, text: String, can: bool) -> void:
	## A row's price drawn as a pill: TEXT fill when you can pay, RAISED when
	## not. The pill is only a picture; the whole row stays the one tap target.
	var l := r.value_l
	l.text = text
	var key := "pill|%s" % can
	if l.get_meta("look", "") != key:
		l.set_meta("look", key)
		l.add_theme_stylebox_override("normal", UI.box(UI.TEXT if can else UI.RAISED, 16, 14, 6))
		l.add_theme_color_override("font_color", UI.INK if can else UI.TEXT)
		l.add_theme_font_override("font", UI.SEMI)
		l.add_theme_font_size_override("font_size", 15)


static func outline(b: Button, fg: Color) -> void:
	## A second action drawn as a 1 px line with no fill, so the one filled
	## button on a screen stays the main action (the shared UI look).
	UI.paint_outline(b, fg, 24)

static func set_outline(b: Button, on: bool, block := true) -> void:
	## Outline button that can be "not yet": SUB label, and (block) a tap
	## shakes instead of acting. The label stays readable either way.
	b.disabled = false
	if block:
		b.set_meta("blocked", not on)
	outline(b, UI.TEXT if on else UI.SUB)


static func plain_value(r: Row, text: String, color: Color = UI.SUB) -> void:
	## Back to a plain value (Owned, Done, Sell ...).
	var l := r.value_l
	l.text = text
	var key := "plain|%s" % color.to_html()
	if l.get_meta("look", "") != key:
		l.set_meta("look", key)
		l.remove_theme_stylebox_override("normal")
		l.add_theme_color_override("font_color", color)
		l.add_theme_font_override("font", UI.REG)
		l.add_theme_font_size_override("font_size", 15)


# ---- before -> after (what an upgrade changes) --------------------------------

static func change_text(before: float, after: float, unit := " /h", pct := true) -> String:
	## "£2.4K → £3.5K /h (+45%)": what a purchase changes, short enough for a
	## row's sub-line on a phone. Only presentation: the numbers come from the game.
	var s := "%s → %s%s" % [Game.money_short(before), Game.money_short(after), unit]
	if pct and before > 0.0 and absf(after - before) >= before * 0.005:
		var p := (after - before) / before * 100.0
		s += " (%s%d%%)" % ["+" if p >= 0.0 else "−", int(round(absf(p)))]
	return s


static func unit_gain(id: String, n: int) -> float:
	## This company's income per hour with n more units (milestones included).
	## Works on the numbers for a moment and puts them back: the game is unchanged.
	if not Game.biz.has(id) or n <= 0:
		return Game.biz_income(id)
	var s: Dictionary = Game.biz[id]
	var keep := int(s["units"])
	# 1.3: the new units are the chosen model, not always Standard.
	var mk := ["mb", "", "mp"][clampi(Game.model_of(id), 0, 2)] as String
	var had_m := mk != "" and s.has(mk)
	var keep_m = s.get(mk, 0) if mk != "" else 0
	s["units"] = keep + n
	if mk != "":
		s[mk] = int(keep_m) + n
	var after := Game.biz_income(id)
	s["units"] = keep
	if mk != "":
		if had_m:
			s[mk] = keep_m
		else:
			s.erase(mk)
	return after


class BizCard extends Button:
	## One compact row: picture, name and status, income, and a thin bar
	## (units filled, or time left on an expansion). "Can expand" under the
	## income says when a bigger step is ready; "Well kept" shows the bonus.
	const ART_W := 72.0
	const ART_H := 56.0
	const TALL_H := 104.0   # three lines on a very narrow card
	var id := ""
	var _scene: Art.Scene
	var _name: Label
	var _status: Label
	var _income: Label
	var _hint: Label
	var _track: ColorRect
	var _fill: ColorRect
	var _bar_tw: Tween
	var _badge: CompanyBadge

	func _init(biz_id: String) -> void:
		id = biz_id
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0, 84)
		var bg := UI.box(UI.PANEL, 16)
		for st in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(st, bg)
		var b := Data.business(id)
		_scene = Art.Scene.new(b["kind"], 8.0)
		_scene.seed_id = id
		_scene.muted = true
		add_child(_scene)
		_name = UI.label("", 17, UI.TEXT, true)
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_status = UI.label("", 13, UI.SUB)
		_income = UI.label("", 17, UI.TEXT, true)
		_income.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_hint = UI.label("", 13, UI.TEXT, true)
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_track = ColorRect.new()
		_track.color = UI.TRACK
		_fill = ColorRect.new()
		_fill.color = UI.TEXT
		for n in [_name, _status, _income, _hint, _track, _fill]:
			(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(n)
		# 1.3: bronze / silver / gold medal on the picture's corner by stage.
		_badge = CompanyBadge.new(20.0)
		add_child(_badge)
		resized.connect(_layout)

	func _layout() -> void:
		_scene.position = Vector2(12, (size.y - ART_H) / 2.0)
		_scene.size = Vector2(ART_W, ART_H)
		_badge.position = _scene.position + Vector2(ART_W - 14.0, ART_H - 14.0)
		_badge.size = Vector2(20, 20)
		var x := ART_W + 26.0
		var right := size.x - 16.0
		_income.size = Vector2(110, 24)
		_income.position = Vector2(right - 110, 16)
		_name.position = Vector2(x, 16)
		_name.size = Vector2(maxf(40.0, right - 116 - x), 24)
		_status.position = Vector2(x, 42)
		_hint.size = Vector2(110, 18)
		_hint.position = Vector2(right - 110, 43)
		_track.position = Vector2(x, size.y - 16)
		_track.size = Vector2(right - x, 3)
		_fill.position = _track.position
		_fit_key = ""   # positions were reset: fit the name again
		refresh()

	var _fit_key := ""

	func refresh() -> void:
		if not Game.biz.has(id):
			return
		var s: Dictionary = Game.biz[id]
		_name.text = s["name"]
		_income.text = Game.money_short(Game.biz_income(id)) + " /h"
		_scene.lit = 1 + int(s["stage"]) / 4
		_badge.set_stage(int(s["stage"]))
		var cap := Game.capacity(id)
		var units := int(s["units"])
		var frac := float(units) / float(maxi(1, cap))
		var unit_word: String = Data.business(id).get("units", "units")
		if Game.expanding(id):
			_status.text = "Expanding · %s" % Game.clock(Game.expansion_left(id))
			frac = 1.0 - Game.expansion_left(id) / maxf(1.0, Game.expansion_seconds(id))
			_hint.text = ""
		elif units >= cap and int(s["stage"]) < Data.MAX_STAGE:
			_status.text = "Stage %d · full" % s["stage"]
			_hint.text = "Can expand" if Game.can_expand(id) else ""
		elif units >= cap:
			_status.text = "Stage %d · max" % s["stage"]
			_hint.text = ""
		else:
			_status.text = "Stage %d · %d/%d %s" % [s["stage"], units, cap, unit_word]
			_hint.text = ""   # the bar already says there's room; words only for bigger news
		if _hint.text == "" and Game.well_kept(id) > 0.0:
			_hint.text = "Well kept +%d%%" % int(round(Data.WELL_KEPT * Game.well_kept(id) * 100.0))   # 1.3: a reward, never a warning
		# The bar glides to its new length instead of jumping.
		var want := _track.size.x * clampf(frac, 0.0, 1.0)
		_fill.size.y = 3
		if absf(_fill.size.x - want) > 1.5 and is_visible_in_tree():
			if _bar_tw != null and _bar_tw.is_valid():
				_bar_tw.kill()
			_bar_tw = create_tween()
			_bar_tw.tween_property(_fill, "size:x", want, Motion.d(0.35)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_fill.size.x = want
		# Name gets all the room the income doesn't need.
		# Measuring text is slow: only when the income text or width changed.
		var key := "%s|%s|%d" % [_income.text, _name.text, int(size.x)]
		if key != _fit_key:
			_fit_key = key
			var f := _income.get_theme_font("font")
			var iw := f.get_string_size(_income.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var x := ART_W + 26.0
			var room := size.x - 16.0 - iw - 12.0 - x
			# A very narrow card (a fold's cover): the name gets its own line
			# and the income and hint go on a third, so nothing is cut off.
			var tall := size.x > 1.0 and f.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > room
			custom_minimum_size.y = TALL_H if tall else 84.0
			_name.size.x = (size.x - 16.0 - x) if tall else maxf(40.0, room)
			_name.position.y = 12.0 if tall else 16.0
			_status.position.y = 38.0 if tall else 42.0
			_income.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if tall else HORIZONTAL_ALIGNMENT_RIGHT
			_income.position = Vector2(x, 60.0) if tall else Vector2(size.x - 16.0 - 110.0, 16.0)
			_hint.position.y = 63.0 if tall else 43.0
