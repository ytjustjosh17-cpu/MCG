class_name GoalsPage
extends Page
## The season, the rewards calendar, then today's, this week's and this
## month's goals. The reward shows once, in each header. Wide screens: two
## columns (see _relayout).

var _day_title: Label
var _day_note: Label
var _week_title: Label
var _week_note: Label
var _month_note: Label
var _day_box: VBoxContainer
var _week_box: VBoxContainer
var _month_box: VBoxContainer
var _day_done: Label
var _week_done: Label
var _sig := ""
var _month_sig := ""
var _season_bar: SeasonBar
var _season_title: Label
var _season_note: Label
var _season_hint: Label
# Rewards calendar (1.3.x): seven boxes, a missed day just waits.
var _cal_best: Label
var _cal_cols: Array = []   # [box, glyph holder, amount label] per day
var _cal_claim: Button
var _cal_next: Label
var _cal_strip: HBoxContainer
var _cal_line: Label   # the amounts as one line when they don't fit under the boxes
var _cal_sig := ""


func _init() -> void:
	super("Goals", true)


# Wide screens (Kit.cols >= 2): two columns, the season, calendar and this
# month on the left, what to claim, today and this week on the right. On a
# phone the same nodes stack in today's order (this month last); turning the
# screen only moves them, never rebuilds them.
const COL_MAX := 600.0   # each column reads no wider than this
var _cols: AdaptiveCols
var _left: VBoxContainer
var _right: VBoxContainer
var _month_grp: VBoxContainer


func build() -> void:
	wide = true   # the page column is ours: _fit_wrap caps and centres it
	compact_title_land = true
	_cols = AdaptiveCols.new(2)
	body.add_child(_cols)
	_left = _col_box(_cols)
	_right = _col_box(_cols)
	# The weekly season bar first: goals, golden suns and the day's first tap fill it.
	var sc := card(_left)
	var sp := padded(sc, 16, 6)
	var sh := HBoxContainer.new()
	sp.add_child(sh)
	_season_title = UI.label("Season", 17, UI.TEXT, true)
	_season_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(_season_title)
	_season_note = UI.label("", 13, UI.SUB)
	_season_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(_season_note)
	_season_bar = SeasonBar.new()
	sp.add_child(_season_bar)
	_season_hint = UI.label("", 13, UI.SUB)
	_season_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sp.add_child(_season_hint)
	_build_calendar()
	# Finished goals, season rewards, day milestones and old gifts wait here
	# for a tap. Calendar gifts and monthly goals claim in their own cards.
	_right.add_child(GoalsClaims.new(["goal", "streak", "season", "days", "term"]))   # ended bank terms too, so none are missed
	var d := _header(_right)
	_day_title = d[0]
	_day_note = d[1]
	_day_box = card(_right)
	var w := _header(_right)
	_week_title = w[0]
	_week_note = w[1]
	_week_box = card(_right)
	_month_grp = _col_box(null)
	var mo := _header(_month_grp)
	(mo[0] as Label).text = "This month"
	_month_note = mo[1]
	_month_box = card(_month_grp)
	_relayout()
	Kit.layout_changed.connect(func(_l: bool): _relayout.call_deferred())
	scroll.resized.connect(_fit_wrap)


func _col_box(into: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if into != null:
		into.add_child(v)
	return v


func _relayout() -> void:
	## This month sits under the calendar when there are two columns, and
	## last of all (as on a phone) when there is one.
	var to := _left if Kit.cols >= 2 else _right
	if _month_grp.get_parent() != to:
		if _month_grp.get_parent() != null:
			_month_grp.get_parent().remove_child(_month_grp)
		to.add_child(_month_grp)
	_fit_wrap()


func _fit_wrap() -> void:
	## Two columns never read wider than COL_MAX each: past that the pair
	## (and the title over it) is centred.
	if _cols == null or _margin == null:
		return
	var avail := scroll.size.x - float(_margin.get_theme_constant("margin_left") + _margin.get_theme_constant("margin_right"))
	var cap := COL_MAX * float(_cols.columns) + float(_cols.get_theme_constant("h_separation")) * float(_cols.columns - 1)
	var centre := Kit.cols >= 2 and avail > cap
	for c in [_title_label, _cols]:
		if c == null:
			continue
		(c as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER if centre else Control.SIZE_EXPAND_FILL
		(c as Control).custom_minimum_size.x = cap if centre else 0.0


func entered() -> void:
	## Content arrives in order, card by card, as on any page.
	var items: Array = [_title_label]
	items.append_array(_left.get_children())
	items.append_array(_right.get_children())
	Motion.enter_stagger(items)


func _header(parent: Control) -> Array:
	## Section title with a small line under it (reward once, then when it
	## resets), and a quiet right-hand note (hidden until it has text).
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	parent.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var t := UI.label("", 17, UI.TEXT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var right := UI.label("", 13, UI.SUB)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.visible = false
	top.add_child(right)
	var n := UI.label("", 13, UI.SUB)
	v.add_child(n)
	return [t, n, right]


# ---- rewards calendar --------------------------------------------------------

func _build_calendar() -> void:
	var hd := _header(_left)
	(hd[0] as Label).text = "Rewards calendar"
	(hd[1] as Label).text = "A missed day just waits."
	_cal_best = hd[2]
	var c := card(_left)
	var p := padded(c, 12, 12)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 4)
	p.add_child(strip)
	_cal_strip = strip
	strip.resized.connect(func(): _cal_sig = "")   # turned sideways: check the amounts fit again
	for i in range(Data.CAL_REWARDS.size()):
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		strip.add_child(col)
		var bx := CalBox.new()
		col.add_child(bx)
		var amt := UI.label("", 13, UI.SUB)
		amt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		amt.clip_text = true   # never widens the strip: _fit_amounts shows it only when it fits whole
		col.add_child(amt)
		_cal_cols.append([bx, amt])
	_cal_line = UI.label("", 13, UI.SUB)
	_cal_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cal_line.visible = false
	p.add_child(_cal_line)
	_cal_claim = button("Claim", false, _claim_calendar)
	_cal_claim.custom_minimum_size.y = UI.BTN_H
	p.add_child(_cal_claim)
	_cal_next = UI.label("", 13, UI.SUB)
	_cal_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(_cal_next)


func _cal_waiting() -> Array:
	## [cash waiting, a Rush waiting] in calendar gifts (what Claim pays).
	var amt := 0.0
	var rush := false
	for rw in Game.rewards:
		if String(rw.get("key", "")).begins_with("cal:"):
			amt += float(rw.get("amount", 0.0))
			if String(rw.get("boost", "")) == "rush":
				rush = true
	return [amt, rush]


static func rush_text() -> String:
	return "×2 income for %d min" % int(Data.RUSH_S / 60.0)


func _refresh_calendar() -> void:
	var st := Game.calendar_state()
	var best := maxi(int(float(Game.counters.get("best_streak", 0.0))), Game.streak)
	_cal_best.visible = best > 1
	_cal_best.text = "Best run %d days" % best
	var wt := _cal_waiting()
	var sig := str(st) + str(wt)
	if sig == _cal_sig:
		return
	_cal_sig = sig
	var rw: Array = st["rewards"]
	for i in range(_cal_cols.size()):
		var r: Dictionary = rw[i]
		var today := i == int(st["box"])
		var done := bool(r["done"])
		var rush := String(r["kind"]) == "rush"
		(_cal_cols[i][0] as CalBox).set_look(i + 1, done, today, rush)
		var l: Label = _cal_cols[i][1]
		l.text = String(r["label"])
		l.add_theme_color_override("font_color", UI.TEXT if today else UI.SUB)
	_fit_amounts(st)
	var ready := bool(st["ready"])
	_cal_claim.visible = ready
	_cal_next.visible = not ready
	if ready:
		var amt := float(wt[0])
		var parts: Array = []
		if amt > 0.0:
			parts.append(Game.money_short(amt))
		if bool(wt[1]):
			parts.append("Rush")
		_cal_claim.text = "Claim " + " and ".join(parts) if not parts.is_empty() else "Claim"
	else:
		_cal_next.text = "Next box tomorrow" if bool(st["today"]) else "Next box when you play today"


func _fit_amounts(st: Dictionary) -> void:
	## Each amount sits under its box. Very large amounts ("£98.8Qa") can be
	## wider than a box on a narrow phone: then today's and the next amount
	## go on one line under the strip instead (never cut short).
	var gap := float(_cal_strip.get_theme_constant("separation"))
	var col_w := (_cal_strip.size.x - gap * float(_cal_cols.size() - 1)) / float(_cal_cols.size())
	var widest := 0.0
	for cc in _cal_cols:
		var l: Label = cc[1]
		widest = maxf(widest, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
	var fits := _cal_strip.size.x <= 0.0 or widest + 2.0 <= col_w
	for cc in _cal_cols:
		(cc[1] as Label).visible = fits
	_cal_line.visible = not fits
	if not fits:
		var rw: Array = st["rewards"]
		var b := int(st["box"])
		var nb := (b + 1) % rw.size()
		_cal_line.text = "Day %d: %s · Day %d: %s" % [b + 1, String(rw[b]["label"]), nb + 1, String(rw[nb]["label"])]


func _claim_calendar() -> void:
	var wt := _cal_waiting()
	var got := Game.claim_calendar()
	if got <= 0.0 and not bool(wt[1]):
		return
	Kit.haptic("success")
	Kit.sound("fanfare")
	if got > 0.0:
		Kit.toast("+" + Game.money_short(got), true)
		Kit.fly_money(_cal_claim.get_global_rect().get_center(), got)
	if bool(wt[1]):
		Kit.toast("Rush on: " + rush_text(), true)
	Game.flush_changes()


func refresh() -> void:
	if _day_box == null:
		return
	var top_pts := 0
	if not Data.SEASON.is_empty():
		top_pts = int(Data.SEASON[Data.SEASON.size() - 1][0])
	_season_title.text = "Season"
	_season_note.text = "Resets in " + Game.clock(Game.season_week_left_s())
	_season_hint.text = "%d of %d pts. Goals, golden suns and each day's first tap add points." % [int(Game.season_pts()), top_pts]
	_season_bar.refresh()
	_refresh_calendar()
	var left := 86400.0 - fmod(Game.now(), 86400.0)
	_day_note.text = "+%s each · resets in %s" % [Game.money_short(Game.daily_reward()), Game.clock(left)]
	_week_note.text = "+%s each · resets in %s" % [Game.money_short(Game.weekly_reward()), Game.clock(Game.week_left())]
	var days := int(ceil(Game.month_left() / 86400.0))
	_month_note.text = "+%s each · %s" % [Game.money_short(Game.monthly_reward()), "last day" if days <= 1 else "%d days left" % days]
	_day_title.text = "Today"
	refresh_done_text()
	_week_title.text = "This week"
	var mg := Game.monthly_goals()
	# Rebuild on progress or a claim, not on the open reward (it follows income).
	var msig := ""
	for g in mg:
		msig += "%s:%s:%s:%s:%s|" % [g["id"], g["have"], g["done"], g["claimed"], g["reward"] if g["done"] else 0]
	if msig != _month_sig:
		_month_sig = msig
		_fill_month(mg)
	# Rebuild rows only when something changed, so the page doesn't flicker.
	var sig := str(Game.daily_tasks()) + str(Game.weekly_tasks())
	if sig == _sig:
		return
	_sig = sig
	_fill(_day_box, Game.daily_tasks())
	_fill(_week_box, Game.weekly_tasks())


func _fill_month(goals: Array) -> void:
	for ch in _month_box.get_children():
		ch.queue_free()
	# Same order as the list in the game (claim_monthly takes that index).
	for i in range(goals.size()):
		if i > 0:
			separator(_month_box, 52)
		var g: Dictionary = goals[i]
		var t := {"id": g["id"], "text": g["text"], "goal": g["need"], "progress": g["have"],
			"done": g["done"], "money": false}
		var idx := i
		var waiting: bool = g["done"] and not g["claimed"]
		_month_box.add_child(GoalRow.new(t, float(g["reward"]) if waiting else -1.0, func(): _claim_month(idx)))


func _claim_month(i: int) -> void:
	var got := Game.claim_monthly(i)
	if got <= 0.0:
		return
	Kit.haptic("success")
	Kit.sound("fanfare")
	Kit.toast("+" + Game.money_short(got), true)
	Game.flush_changes()


func refresh_done_text() -> void:
	if is_instance_valid(_day_done):
		_day_done.text = "All done. New goals in %s." % Game.clock(86400.0 - fmod(Game.now(), 86400.0))
	if is_instance_valid(_week_done):
		_week_done.text = "All done. New goals in %s." % Game.clock(Game.week_left())


func _fill(box: VBoxContainer, tasks: Array) -> void:
	for ch in box.get_children():
		ch.queue_free()
	var all_done := true
	for t in tasks:
		if not t["done"]:
			all_done = false
	if all_done and not tasks.is_empty():
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 16)
		m.add_theme_constant_override("margin_right", 16)
		m.custom_minimum_size = Vector2(0, UI.ROW_H)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		m.add_child(h)
		var ic := Icon.new("check", UI.TEXT, 22.0)
		ic.set_style(UI.TEXT, true)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var l := UI.label("", 15, UI.TEXT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(l)
		if box == _day_box:
			_day_done = l
		else:
			_week_done = l
		box.add_child(m)
		refresh_done_text()
		return
	# Goals still to do first; finished ones (or ones waiting to be claimed)
	# sink to the bottom, quiet, with a tick.
	var order: Array = tasks.duplicate()
	order.sort_custom(func(a, b): return int(GoalRow.finished(a)) < int(GoalRow.finished(b)))
	for i in range(order.size()):
		if i > 0:
			separator(box, 52)
		box.add_child(GoalRow.new(order[i]))


class GoalsClaims extends ClaimList:
	## The Goals page's "To claim": calendar gifts and monthly goals have
	## their own Claim on this page, so they aren't listed twice.
	func _mine() -> Array:
		var out: Array = []
		for r in super():
			var k := String(r.get("key", ""))
			if not k.begins_with("cal:") and not k.begins_with("goal:monthly:"):
				out.append(r)
		return out


class CalBox extends Control:
	## One calendar day: an outline box with the day number, a tick once
	## filled, or the bolt for the Rush day. Today's box has a bright edge.
	var _n := 1
	var _done := false
	var _today := false
	var _rush := false
	var _ic: Icon

	func _init() -> void:
		custom_minimum_size = Vector2(0, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ic = Icon.new("check", UI.TEXT, 20.0)
		_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_ic)
		resized.connect(_place)

	func set_look(n: int, done: bool, today: bool, rush: bool) -> void:
		_n = n
		_done = done
		_today = today
		_rush = rush
		_ic.visible = done or rush
		var col := UI.TEXT if (today or done) else UI.SUB
		_ic.kind = "bolt" if rush else "check"   # the Rush day keeps its bolt, filled once done
		_ic.set_style(col, done)
		_ic.queue_redraw()
		_place()
		queue_redraw()

	func _place() -> void:
		_ic.position = (size - Vector2(20, 20)) / 2.0

	func _draw() -> void:
		var r := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = UI.TEXT if _today else (UI.RAISED if _done else UI.DIM)
		sb.set_border_width_all(2 if _today else 1)
		sb.set_corner_radius_all(10)
		draw_style_box(sb, r)
		if not (_done or _rush):
			var f := UI.REG
			var s := str(_n)
			var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(f, Vector2((size.x - w) / 2.0, size.y / 2.0 + 5.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.TEXT if _today else UI.SUB)


class GoalRow extends Button:
	## Tap a goal to go where you can work on it. A monthly goal that is done
	## and waiting shows its Claim here instead (tap the row to claim).
	const TAB := {"taps": 0, "earn": 0, "boost": 0, "sun": 0, "level": 0, "suns": 0,
		"units": 1, "expand": 1, "deal": 1, "service": 1, "job": 1, "invest": 2, "item": 3, "wheel": 3}
	const STAY := ["days", "goals", "weeklies"]   # done by playing or on this page: nowhere to go
	var t: Dictionary

	static func finished(task: Dictionary) -> bool:
		## Done, or full and waiting in To claim: either way nothing left to do.
		return bool(task["done"]) or float(task["progress"]) >= float(task["goal"])

	func _init(task: Dictionary, claim_amt := -1.0, on_claim: Callable = Callable()) -> void:
		t = task.duplicate()
		t["done"] = finished(task)
		var waiting := claim_amt >= 0.0 and on_claim.is_valid()
		var stay := STAY.has(String(t["id"]))
		custom_minimum_size = Vector2(0, 56 if t["done"] else 64)
		focus_mode = Control.FOCUS_NONE
		flat = true
		for st in ["normal", "hover", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		add_theme_stylebox_override("pressed", UI.box(Color(UI.TEXT, 0.05), 0))
		pressed.connect(func():
			if waiting:
				on_claim.call()
				return
			if t["done"] or stay:
				return
			var main := get_tree().root.get_node_or_null("Main")
			if main and main.has_method("show_page"):
				Kit.tick()
				main.show_page(int(TAB.get(String(t["id"]), 0)))
				if String(t["id"]) == "wheel" and main.has_method("push"):
					main.push(CasinoPage.new()))   # the daily wheel is in the casino
		var done: bool = t["done"]
		var ic := Icon.new("check" if done else "goal", UI.TEXT if done else UI.SUB, 22.0)
		ic.set_style(UI.TEXT if done else UI.SUB, done)
		ic.position = Vector2(16, 17 if done else 14)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ic)
		var l := UI.label(String(t["text"]), 15, UI.TEXT if not done else UI.SUB)
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.position = Vector2(52, 17 if done else 12)
		add_child(l)
		var g := float(t["goal"])
		var p := minf(float(t["progress"]), g)
		var money: bool = t.get("money", false)
		var cnt := UI.label("Done" if done else "%s/%s" % [_n(p, money), _n(g, money)], 13, UI.SUB)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt.name = "Count"
		if waiting:
			# The one Claim look of the claim lists: an outline pill with the amount.
			cnt.text = "Claim +" + Game.money_short(claim_amt)
			cnt.add_theme_color_override("font_color", UI.TEXT)
			cnt.add_theme_font_override("font", UI.SEMI)
			var sb := ClaimList.claim_pill_box()
			sb.content_margin_left = 12
			sb.content_margin_right = 12
			cnt.add_theme_stylebox_override("normal", sb)
			cnt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_color_override("font_color", UI.TEXT)
		add_child(cnt)
		var chev: Icon = null
		if not done and not stay:
			chev = Icon.new("chevron", UI.DIM, 16.0)
			add_child(chev)
		resized.connect(func():
			var right := size.x - (38.0 if chev else 16.0)
			var cw := cnt.get_minimum_size().x + 2.0
			var chh := 32.0 if waiting else 20.0
			cnt.size = Vector2(cw, chh)
			cnt.position = Vector2(right - cw, (size.y - chh) / 2.0 if waiting else (17.0 if done else 14.0))
			l.size = Vector2(maxf(0.0, right - cw - 12 - 52), 22)
			if chev:
				chev.position = Vector2(size.x - 14 - 16, 16.0)   # level with the count, not between the title and the bar
			queue_redraw())

	static func _n(v: float, money: bool) -> String:
		return Game.money_short(v) if money else Game.group(int(v))

	func _draw() -> void:
		var g := float(t["goal"])
		var p := clampf(float(t["progress"]) / g, 0.0, 1.0) if g > 0.0 else 1.0
		var x0 := 52.0
		var x1 := size.x - 16.0   # one right edge on every row
		var y := size.y - 16.0
		if t["done"]:
			return   # a finished goal has no bar
		draw_line(Vector2(x0, y), Vector2(x1, y), UI.TRACK, 4.0, true)
		if p > 0.0:
			draw_line(Vector2(x0, y), Vector2(x0 + (x1 - x0) * p, y), UI.TEXT, 4.0, true)
