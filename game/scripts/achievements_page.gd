class_name AchievementsPage
extends Page
## Achievements as medals: one per kind, climbing a tier at a time, with a filter.

const FILTERS := [["all", "All"], ["taps", "Taps"], ["worth", "Net worth"], ["biz", "Companies"], ["invest", "Investing"], ["other", "Other"]]
const GROUP := {
	"taps": "taps", "boosts": "taps", "level": "taps",
	"worth": "worth", "home": "worth",
	"biz": "biz", "expansions": "biz", "managers": "biz", "synergies": "biz", "full50": "biz", "upgrades": "biz", "mergers": "biz", "deals": "biz", "rivals": "biz",
	"props": "invest", "shares": "invest", "crypto_profit": "invest", "dividends": "invest", "stake_earned": "invest",
}
const KIND_ICON := {"taps": "earn", "boosts": "bolt", "level": "level", "worth": "pie", "home": "home",
	"biz": "business", "expansions": "level", "managers": "profile", "mergers": "check", "deals": "coins",
	"rivals": "goal", "props": "home", "shares": "invest", "crypto_profit": "coins", "dividends": "coins",
	"stake_earned": "lock", "collections": "diamond", "suns": "star", "goals": "list", "synergies": "sparkle",
	"full50": "business", "upgrades": "gear"}
const MONEY := ["worth", "shares", "crypto_profit", "dividends", "stake_earned"]
## How to earn a medal whose name doesn't say it (Profile's "Next" line and the
## medal rows). Game.medal_how(metric), if the game has one, comes first.
const HOW := {
	"crypto_profit": "Sell a coin for more than you paid",
	"dividends": "Own shares that pay dividends",
	"stake_earned": "Lock coins to earn more coins",
	"collections": "Finish a set on the Items tab",
	"mergers": "Merge companies on the Business tab",
	"synergies": "Buy a synergy on a company page",
	"managers": "Hire a manager on a company page",
	"upgrades": "Buy upgrades in Head office",
	"deals": "Take a deal when one comes",
}
## The same, short enough for a medal row beside its "0 / 10".
const HOW_SHORT := {
	"crypto_profit": "Sell a coin at a profit",
	"dividends": "Own dividend shares",
	"stake_earned": "Lock coins to earn",
	"collections": "Finish an Items set",
	"mergers": "Merge on Business tab",
	"synergies": "Buy a synergy",
	"managers": "Hire a manager",
	"upgrades": "Buy in Head office",
	"deals": "Take a deal",
}
## Medals that need a company before they can move.
const NEEDS_BIZ := ["expansions", "managers", "synergies", "full50", "mergers"]

static var _filter := "all"
var _pill: Button
var _bonus: Label
var _list: VBoxContainer   # holds the medal card (phone) or the medal grid (wide)
var _sig := ""
var _rows: Array = []


func _init() -> void:
	super("Achievements", true)
	compact_title_land = true
	wide = true   # wide screens: medals in two columns


func build() -> void:
	_pill = Kit.drop_pill("All")
	_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for st in ["normal", "hover", "pressed", "disabled"]:
		(_pill.get_theme_stylebox(st) as StyleBoxFlat).content_margin_left = 0   # in line with "To claim" and the cards
	_pill.pressed.connect(func():
		Kit.tick()
		Kit.pick("Show", FILTERS, _filter, func(v):
			_filter = v
			_sig = ""
			refresh()))
	Kit.press_fx(_pill)
	body.add_child(ClaimList.new(["ach"]))   # earned achievements wait here for a tap
	body.add_child(_pill)
	_bonus = UI.label("", 13, UI.SUB)
	body.add_child(_bonus)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 0)
	body.add_child(_list)
	# One card of rows on a phone, a grid of medal cards when wide: the rows
	# are rebuilt (they only show the game's own numbers), nothing is lost.
	Kit.layout_changed.connect(func(_l: bool):
		_sig = ""
		refresh())


static func _label(v: String) -> String:
	for f in FILTERS:
		if f[0] == v:
			return f[1]
	return "All"


func refresh() -> void:
	if _list == null:
		return
	_pill.text = "Show: " + _label(_filter) + "  ▾"
	_bonus.text = "+%.1f%% income from achievements (max %d%%)" % [Game.ach_bonus() * 100.0, int(Data.ACH_BONUS_CAP * 100.0)]
	# One medal per kind of achievement. Waiting rewards first, then the ones
	# under way (closest first), finished medals last.
	var gs: Array = []
	for grp in Game.medal_groups():
		if _filter != "all" and String(GROUP.get(grp["metric"], "other")) != _filter:
			continue
		gs.append(grp)
	gs.sort_custom(func(x, y):
		return _rank(x) > _rank(y))
	var sig := _filter
	for grp in gs:
		sig += "|%s:%d:%d" % [grp["metric"], int(grp["level"]), _waiting(grp)]
	if sig != _sig:
		_sig = sig
		_rows.clear()
		for ch in _list.get_children():
			_list.remove_child(ch)
			ch.queue_free()
		var grid: AdaptiveCols = AdaptiveCols.new(2) if Kit.wide else null
		var one: VBoxContainer = null if Kit.wide else card(_list)
		if grid != null:
			_list.add_child(grid)
		for i in range(gs.size()):
			if one != null and i > 0:
				separator(one, 68)
			var grp: Dictionary = gs[i]
			var r := MedalRow.new(grp, KIND_ICON.get(String(grp["metric"]), "trophy"))
			var box := one
			if box == null:
				box = card(grid)
				box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_child(r)
			_rows.append(r)
	else:
		# Same medals in the same order: just update their progress.
		for i in range(mini(_rows.size(), gs.size())):
			(_rows[i] as MedalRow).set_group(gs[i])


static func _waiting(grp: Dictionary) -> int:
	var n := 0
	for t in grp["tiers"]:
		if t["done"] and not t["claimed"]:
			n += 1
	return n


static func _rank(grp: Dictionary) -> float:
	if _waiting(grp) > 0:
		return 3.0
	if int(grp["next"]) < 0:
		return 0.0   # every tier done
	return 1.0 + float(grp["progress"])


static func _progress(a: Dictionary) -> String:
	var have := minf(Game.metric(a["m"]), float(a["goal"]))
	if a["m"] in MONEY:
		return "%s / %s" % [Game.money_short(have), Game.money_short(a["goal"])]
	return "%s / %s" % [Game.group(int(have)), Game.group(int(a["goal"]))]


static func how(metric: String) -> String:
	## One plain line on how to earn this kind of medal ("" when its name says it).
	if Game.has_method("medal_how"):
		var s := String(Game.call("medal_how", metric))
		if s != "":
			return s
	if metric == "suns":
		return "Catch golden suns, up to %d a day" % Game.sun_per_day()
	return String(HOW.get(metric, ""))


static func suns_today() -> int:
	## Golden suns that have come today (the daily cap counts these).
	return Game.sun_count if Game.sun_day == Game._today() else 0


static func why(grp: Dictionary) -> String:
	## A short line in place of "next: ..." on a medal row: why it can't move
	## yet, or how to start it. "" when the next tier's name says enough.
	if int(grp["next"]) < 0:
		return ""
	var m := String(grp["metric"])
	if m == "suns":
		var cap := Game.sun_per_day()
		var n := mini(suns_today(), cap)   # the daily cap, in sight
		return ("%d/%d today, more tomorrow" % [n, cap]) if n >= cap else ("%d/%d suns so far today" % [n, cap])
	if m in NEEDS_BIZ and Game.biz.is_empty():
		return "Start a company first"
	if Game.metric(m) > 0.0:
		return ""
	match m:
		"crypto_profit", "stake_earned":
			if Game.book_value(Game.coins) <= 0.0:
				return "Buy a coin first"
		"dividends":
			if Game.book_value(Game.shares) <= 0.0:
				return "Buy shares first"
	return String(HOW_SHORT.get(m, ""))

