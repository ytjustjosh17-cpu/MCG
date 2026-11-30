class_name RecordsPage
extends Page
## Bests, pushed from Profile. The highest net worth leads in big type; then
## this run's times (so a new run has something to beat), then the all-time
## rows with the day each was set. Records live in Game.counters, so they
## last through rebirths; the run_* ones start again at each rebirth.

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var _hero_v: Label
var _hero_when: Label
var _rows: Array = []
var _days: Row
var _run_l: Label
var _run_rows: Array = []
var _grids: Array = []   # the row grids: one column on a phone, two when wide
var _seps: Array = []    # the All time lines (hidden when the rows stand in two columns)


func _init() -> void:
	super("Records", true)
	compact_title_land = true
	wide = true   # wide screens: the rows in two columns


func build() -> void:
	# A compact hero: one line of label and date, then the number.
	var hc := card()
	var hp := padded(hc, 16, 2)
	_hero_when = UI.label("", 13, UI.SUB)
	hp.add_child(_hero_when)
	_hero_v = UI.display("", 40, UI.TEXT)
	hp.add_child(_hero_v)
	# This run: times and the best day since the last rebirth.
	_run_l = section("This run", " ")
	var rc := _grid(card())
	for i in range(run_lines().size()):
		var sep: Control = null
		if i > 0:
			separator(rc, 16)
			sep = rc.get_child(rc.get_child_count() - 1)
		var rr := Row.new("", "", false)
		rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rc.add_child(rr)
		_run_rows.append([sep, rr])
	section("All time")
	var lc := _grid(card())
	var recs: Array = Game.records()
	for i in range(1, recs.size()):
		if i > 1:
			separator(lc, 16)
			_seps.append(lc.get_child(lc.get_child_count() - 1))
		var r := Row.new("", "", false)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lc.add_child(r)
		_rows.append(r)
	separator(lc, 16)
	_seps.append(lc.get_child(lc.get_child_count() - 1))
	_days = Row.new("", "", false)
	_days.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lc.add_child(_days)
	Kit.layout_changed.connect(func(_l: bool): _relayout())
	_relayout()


func _grid(parent: Control) -> GridContainer:
	## The rows of a card: one column (with lines between) on a phone, two
	## columns side by side when the screen is wide (Kit.cols).
	var g := GridContainer.new()
	g.add_theme_constant_override("h_separation", 0)
	g.add_theme_constant_override("v_separation", 0)
	parent.add_child(g)
	_grids.append(g)
	return g


func _relayout() -> void:
	var n := clampi(Kit.cols, 1, 2)
	for g in _grids:
		(g as GridContainer).columns = n
		for ch in (g as Node).get_children():
			(ch as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sep in _seps:
		(sep as Control).visible = n == 1
	refresh()


func refresh() -> void:
	if _hero_v == null:
		return
	var recs: Array = Game.records()
	_hero_v.text = Game.money_short(float(recs[0][1]))
	_hero_v.add_theme_font_override("font", ProfilePage.caps_font(_hero_v.text))
	var hw := when_text(float(recs[0][2]), "")
	_hero_when.text = "Highest net worth" + ((" · " + hw.trim_prefix("Set ")) if hw != "" else "")
	_run_l.text = run_title()
	var lines := run_lines()
	for i in range(mini(_run_rows.size(), lines.size())):
		var ln: Array = lines[i]
		var rr: Row = _run_rows[i][1]
		rr.visible = bool(ln[4])
		if _run_rows[i][0] != null:
			(_run_rows[i][0] as Control).visible = rr.visible and Kit.cols < 2
		rr.set_texts(String(ln[0]), String(ln[1]), String(ln[2]))
		rr.value_l.add_theme_color_override("font_color", UI.TEXT if bool(ln[3]) else UI.SUB)
	for i in range(_rows.size()):
		var rec: Array = recs[i + 1]
		var r: Row = _rows[i]
		var v := float(rec[1])
		# The date only when it isn't today (three "Set 28 Nov" in a row was
		# noise); an empty record just says "Not yet" once, on the right.
		var sub := when_text(float(rec[2]), "") if v > 0.0 else ""
		r.set_texts(str(rec[0]), sub, value_text(v, str(rec[3])) if v > 0.0 else "Not yet")
		r.value_l.add_theme_color_override("font_color", UI.TEXT if v > 0.0 else UI.SUB)
	_days.set_texts("Days played", "Counts every day you open the game", value_text(float(Game.days_played()), "days"))


static func run_start() -> float:
	## When this run began: the last rebirth, or the first day for run 1.
	var t := float(Game.counters.get("run_started", 0.0))
	return t if t > 0.0 else Game.started_at


static func run_title() -> String:
	var day := int(maxf(0.0, Game.now() - run_start()) / 86400.0) + 1
	return "Run %d · day %d" % [Game.rebirths() + 1, day]


static func run_top() -> float:
	## The highest net worth this run (history is cleared at each rebirth).
	var top := Game.net_worth()
	for p in Game.history:
		if (p as Array).size() > 1:
			top = maxf(top, float(p[1]))
	return top


static func run_lines() -> Array:
	## [title, sub, value, reached, shown] for each This run row. Times are
	## from the start of the run (counters run_1b_s, run_10b_s), with the
	## fastest of any run under them (best_1b_s, best_10b_s); then the best
	## day (run_best_day). "Not yet" only when this run really hasn't got
	## there; a mark passed before its time was kept says "Reached".
	var c := Game.counters
	var top := run_top()
	var out: Array = []
	for t in [[1e9, "1b"], [1e10, "10b"]]:
		var v := float(c.get("run_%s_s" % t[1], 0.0))
		var best := float(c.get("best_%s_s" % t[1], 0.0))
		var reached := v > 0.0 or top >= float(t[0])
		var val := span_text(v) if v > 0.0 else ("Reached" if reached else "Not yet")
		out.append(["Time to %s" % Game.money_short(float(t[0])), ("Fastest ever %s" % span_text(best)) if best > 0.0 else "",
			val, reached, true])
	var day_best := float(c.get("best_day", 0.0))
	# Before a first rebirth this run is every run, so the all-time day counts.
	# After one, the row waits until the game keeps this run's best day.
	var known := c.has("run_best_day") or Game.rebirths() == 0
	var day := float(c.get("run_best_day", day_best if Game.rebirths() == 0 else 0.0))
	out.append(["Best day", ("Best ever %s" % Game.money_short(day_best)) if day_best > 0.0 else "",
		Game.money_short(day) if day > 0.0 else "Not yet", day > 0.0, known])
	return out


static func span_text(s: float) -> String:
	## "3d 4h", "5h 20m", "40 min": how long something took.
	var m := int(s / 60.0)
	if m < 60:
		return "%d min" % maxi(1, m)
	if m < 1440:
		return "%dh %02dm" % [m / 60, m % 60]
	return "%dd %dh" % [m / 1440, (m % 1440) / 60]


static func value_text(v: float, kind: String) -> String:
	match kind:
		"rate":
			return Game.money_short(v) + " /h"
		"days":
			return "%d day%s" % [int(v), "" if int(v) == 1 else "s"]
		"count":
			return Game.group(int(v))
	return Game.money_short(v)


static func when_text(at: float, fallback: String) -> String:
	## "Set 27 Nov" (the year only when it isn't this one).
	if at <= 0.0:
		return fallback
	var d := Time.get_datetime_dict_from_unix_time(int(at))
	var now := Time.get_datetime_dict_from_unix_time(int(Game.now()))
	if int(d["year"]) == int(now["year"]) and int(d["month"]) == int(now["month"]) and int(d["day"]) == int(now["day"]):
		return fallback   # set today: no date needed
	var s := "Set %d %s" % [int(d["day"]), MONTHS[int(d["month"]) - 1]]
	if int(d["year"]) != int(now["year"]):
		s += " %d" % int(d["year"])
	return s
