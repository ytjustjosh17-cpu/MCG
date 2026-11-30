class_name AssetDetail
extends Page
## One company share or one coin: chart, what you own, buy, sell, staking and news.

const RANGES := ["1H", "1D", "1W"]
const RANGE_MIN := [60, 1440, 10080]

var kind := "share"   # "share" or "coin"
var sym := ""
var _price: Label
var _change: Label
var _seg: Segmented
var _chart: PriceChart
var _own_card: Control
var _own_qty: Label
var _own_val: Label
var _own_earn: Label
var _profit: Label
var _avg: Label
var _div_pct: Label
var _mine_line: Control
var _mine_rate: Label
var _why: Label
var _news_title: Control
var _sell: Button
var _convert: Row
var _lock_row: Row
var _profit_cap: Label
var _news_box: VBoxContainer
var _news_count := -1
var _scrubbing := false
var _tc: TwoCol


func _fit_cols(_l := false) -> void:
	## Side by side only when both columns fit (TwoCol alone flips at
	## Kit.wide, which is too tight for the buttons and what you own).
	_tc.vertical = not Plain.two_cols()
	_tc.add_theme_constant_override("separation", 12 if _tc.vertical else 20)


func _init(k := "share", s := "") -> void:
	kind = k
	sym = s
	var a := _asset()
	super(a[1] if not a.is_empty() else sym, true)
	wide = true   # wide screens: the chart left; buttons and what you own right (TwoCol)


func _asset() -> Array:
	return Game._stock(sym) if kind == "share" else Game._coin(sym)


func _book() -> Dictionary:
	return Game.shares if kind == "share" else Game.coins


func build() -> void:
	var a := _asset()
	# Under the title: ticker and sector (shares) or ticker (coins).
	var info: String = ("%s · %s" % [sym, a[4]]) if kind == "share" else ("Crypto" if String(a[1]) == sym else sym + " · Crypto")
	info += " · %s risk" % InvestPage.risk_name(kind, sym)   # how much it swings, as plain words
	body.add_child(UI.label(info, 15, UI.SUB))
	# Header: the badge beside the price and how it moved.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	body.add_child(head)
	var tile := AssetTile.new(sym, 56.0)
	tile.cut = UI.BG
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tile)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	_price = UI.display("", 40)
	hv.add_child(_price)
	_change = UI.label("", 15)
	hv.add_child(_change)
	# Narrow: one column. Wide (Plain.two_cols()): the chart on the left; Buy and
	# Sell, what you own, locking and news on the right.
	var tc := TwoCol.new()
	body.add_child(tc)
	_tc = tc
	_fit_cols()
	Kit.layout_changed.connect(_fit_cols)
	resized.connect(_fit_cols.bind(false), CONNECT_DEFERRED)   # a resize within one size class
	var lcol := tc.left
	var rcol := tc.right
	_chart = PriceChart.new(sym, "1H", true)
	_chart.line_col = UI.TEXT   # one neutral line; the end dot shows up or down
	_chart.show_range = true
	_chart.custom_minimum_size = Vector2(0, 180)
	_chart.scrub.connect(_on_scrub)
	lcol.add_child(_chart)
	_seg = Segmented.new(RANGES, "bare")
	var r := clampi(int(Game.ui.get("range", 1)), 0, 2)  # default 1D, the lists' window
	_seg.select(r)
	_chart.set_range(RANGES[r])
	_seg.changed.connect(func(i: int):
		Kit.haptic("selection")
		Game.ui["range"] = i
		_chart.set_range(RANGES[i])
		refresh())
	lcol.add_child(_seg)
	# Buy (the main action) and Sell sit right under the chart, so the tab bar
	# never hides them; wide, they head the right column, beside the chart.
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	rcol.add_child(bv)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	bv.add_child(h)
	_sell = button("Sell", false, _on_sell)
	_sell.custom_minimum_size.y = UI.BTN_PRIMARY_H
	h.add_child(_sell)
	var buy := button("Buy", true, _on_buy)
	buy.custom_minimum_size.y = UI.BTN_PRIMARY_H
	h.add_child(buy)
	# Shares: what one pays; or why there is nothing to sell yet.
	_why = UI.label("", 13, UI.SUB)
	_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(_why)

	if kind == "coin":
		# Locking (the income) first, so it sits above the fold; converting is
		# a quiet second row on the same card.
		var lc := card(rcol)
		_lock_row = Row.new("lock", "", true)
		_lock_row.pressed.connect(_on_stake)
		lc.add_child(_lock_row)
		separator(lc, 50)
		_convert = Row.new("update", "", true)
		InvestPage._wrap(_convert)   # a narrow column wraps it, never "..."
		_convert.set_texts("Convert to another coin", "Swap at the usual %s%% fee" % str(snappedf(Data.SELL_SPREAD * 100.0, 0.1)))
		_convert.pressed.connect(func():
			Kit.tick()
			_on_convert())
		lc.add_child(_convert)
	# What you own, in one card on one three-column grid: hidden when you own none.
	var c := card(rcol)
	_own_card = c.get_parent()
	var cols := _cols(c, ["Shares" if kind == "share" else "Coins", "Value", "Earns"])
	_own_qty = cols[0]
	_own_val = cols[1]
	_own_earn = cols[2]
	separator(c)
	var third := "Dividend" if kind == "share" else "Mines"
	var pc := _cols(c, ["Profit", "Avg buy", third])
	_profit = pc[0]
	_profit_cap = _profit.get_parent().get_child(0)
	_avg = pc[1]
	if kind == "share":
		_div_pct = pc[2]
	else:
		_mine_rate = pc[2]
		_mine_line = pc[2].get_parent()

	_news_title = UI.label("News", 17, UI.TEXT, true)
	rcol.add_child(_news_title)
	_news_box = card(rcol)


func _cols(c: Control, caps: Array, ratios: Array = []) -> Array:
	## Labelled columns: a small caption over each value. Returns the value labels.
	## Two-column rows use 2:1, so their second column lines up with the third above.
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	c.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	m.add_child(h)
	var out: Array = []
	for k in caps.size():
		var cap: String = caps[k]
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_stretch_ratio = float(ratios[k]) if k < ratios.size() else 1.0
		h.add_child(v)
		v.add_child(UI.label(String(cap), 13, UI.SUB))
		var l := UI.label("", 17, UI.TEXT, true)
		v.add_child(l)
		out.append(l)
	return out


static func price_text(p: float) -> String:
	if p <= 0.0:
		return Game.CUR + "0.00"
	if p < 0.01:
		# Tiny prices (Shiba Inu, Pepe): three significant figures.
		var dec := clampi(int(ceil(-log(p) / log(10.0))) + 2, 3, 12)
		return Game.CUR + ("%." + str(dec) + "f") % p
	if p < 1.0:
		return Game.CUR + "%.3f" % p
	return Game.money(p)


static func qty_text(q: float) -> String:
	if q >= 1000.0:
		return Game.group(int(q))
	if q >= 1.0:
		return "%.2f" % q
	if q < 1e-9:
		return "0"
	return "%.4f" % q


static func div_pct_day(s: String) -> float:
	## A share's dividend as a % a day at today's price (the pay per share is
	## set; as a % it moves with the price).
	return Game.dividend_rate(s) * 24.0 / maxf(Game.price(s), 0.0001) * 100.0


static func pct_text(v: float) -> String:
	## A % that reads well at any size: 24%, 5.8%, 0.30%.
	if v >= 10.0:
		return "%d%%" % int(round(v))
	if v >= 1.0:
		return "%.1f%%" % v
	if v > 0.0 and v < 0.01:
		return "under 0.01%"   # a lock deep past the limit: never "0.00%"
	return "%.2f%%" % v


static func lock_after(s: String, extra: float) -> Dictionary:
	## What a coin's lock really pays once `extra` more coins are locked, after
	## the limit on all locks together. Uses Game.stake_rate_day() when the game
	## has it; else asks stake_earn_per_hour() with the new amount for a moment,
	## then puts it back, so nothing changes.
	## {day: % a day, hour: money an hour, capped: paid less than the coin's full rate}
	var full := Game.stake_rate(s) * 24.0 * 100.0
	var p := Game.price(s)
	if not Game.coins.has(s) or p <= 0.0:
		return {"day": full, "hour": 0.0, "capped": false}
	var keep := Game.staked(s)
	var amt := keep + maxf(0.0, extra)
	var day := 0.0
	if Game.has_method("stake_rate_day"):
		# The game's own preview (a % a day, after the shared limit).
		day = float(Game.call("stake_rate_day", s, maxf(0.0, extra)))
	else:
		var c: Dictionary = Game.coins[s]
		var had := c.has("staked")
		c["staked"] = amt if amt > 0.0 else 1.0e-6   # nothing yet: the rate the first coin would get
		var ph := Game.stake_earn_per_hour(s)
		day = ph * 24.0 / (float(c["staked"]) * p) * 100.0
		if had:
			c["staked"] = keep
		else:
			c.erase("staked")
	return {"day": day, "hour": amt * p * day / 100.0 / 24.0, "capped": day < full * 0.999}


static func lock_earn_text(la: Dictionary, who := "Earns") -> String:
	## "Earns 0.30% a day (+144 /h)." from lock_after(); the £ an hour is for
	## the whole lock, so a preview names it (who: "All your locked XRP then earns").
	var t := "%s %s a day" % [who, pct_text(float(la["day"]))]
	if float(la["hour"]) >= 0.01:
		t += " (%s /h)" % Game.money_short(float(la["hour"]))
	return t + "."


static func lock_limit_text() -> String:
	## Why a lock can pay less than the coin's own rate, in plain words.
	return "All locks together pay at most %d%% of your income." % int(round(Data.STAKE_CAP * 100.0))


static func change_text(pct: float) -> String:
	return "%s%.2f%%" % ["▲ +" if pct >= 0.0 else "▼ −", absf(pct)]


func _on_scrub(p: float, i: int, n: int) -> void:
	_scrubbing = p >= 0.0
	if _scrubbing:
		_price.text = price_text(p)
		var steps := n - 1 - i
		var unit: int = [1, 15, 60][_seg.index]
		_change.text = "now" if steps == 0 else "%s ago" % Game.clock(float(steps * unit * 60))
		_change.add_theme_color_override("font_color", UI.SUB)
	else:
		refresh()


func refresh() -> void:
	if _price == null:
		return
	if not _scrubbing:
		_price.text = price_text(Game.price(sym))
		var move := Game.change_pct(sym, RANGE_MIN[_seg.index])
		_change.text = "%s · %s" % [change_text(move), RANGES[_seg.index]]
		_change.add_theme_color_override("font_color", UI.change_color(move))
		_chart.queue_redraw()
	var book := _book()
	var free := Game.holding(book, sym)
	var locked := Game.staked(sym) if kind == "coin" else 0.0
	var total := free + locked
	var worth := total * Game.price(sym)
	var paid: float = float(book[sym]["cost"]) if book.has(sym) else 0.0
	var avg := Game.avg_price(book, sym) if total > 0.0 else 0.0
	_chart.avg_price = avg
	_own_card.visible = total > 0.0
	var earn := free * Game.dividend_rate(sym) if kind == "share" else Game.stake_earn_per_hour(sym) + Game.mine_per_hour(sym) * Game.price(sym)
	_own_qty.text = InvestPage.qty_short(total)
	_own_val.text = Game.money_short(worth)
	_own_earn.text = "+%s /h" % Game.money_short(earn) if earn > 0.0 else Game.CUR + "0 /h"
	var gain := worth - paid
	var pct := gain / paid * 100.0 if paid > 0.0 else 0.0
	# The money in the value, the % in its caption, so all three columns fit.
	_profit.text = "%s%s" % ["+" if gain >= 0 else "−", Game.money_short(absf(gain))]
	_profit_cap.text = "Profit (%s%.1f%%)" % ["+" if gain >= 0 else "−", absf(pct)] if paid > 0.0 and absf(pct) >= 0.05 else "Profit"
	_profit.add_theme_color_override("font_color", UI.change_color(gain))
	_avg.text = price_text(avg) if paid > 0.0 else "Free (mined)"
	if paid <= 0.0 and worth > 0.0:
		_profit.text = "+" + Game.money_short(worth)
		_profit.add_theme_color_override("font_color", UI.UP)
	elif absf(pct) < 0.05:
		_profit.text = "No change"
		_profit.add_theme_color_override("font_color", UI.TEXT)
	var div_line := ""
	if kind == "share":
		# A set amount per share each hour; as a % it moves with the price.
		var dp := div_pct_day(sym)
		_div_pct.text = "%s a day" % pct_text(dp)
		div_line = "Pays %s a day in dividends, every hour" % pct_text(dp)
	if kind == "coin":
		var nr := Game.rig_count(sym)
		# The column stays, so the three columns line up with the row above.
		# With the coin's ticker, kept short (123K) so it fits its third of the row.
		var mq := Game.mine_per_hour(sym)
		var mt := Game.money_short(mq).substr(Game.CUR.length()) if mq >= 1000.0 else InvestPage.qty_short(mq)
		_mine_rate.text = "%s %s /h" % [mt, sym] if nr > 0 else "-"
		_lock_row.get_parent().get_parent().visible = total > 0.0   # nothing to lock until you own some
		var left := Game.stake_left(sym)
		# The real % a day (after the limit on all locks): for what is locked,
		# or, before any lock, for locking all you hold.
		var la := lock_after(sym, 0.0 if locked > 0.0 else free)
		var rate := "%s a day" % pct_text(float(la["day"]))
		if locked <= 0.0:
			_lock_row.set_texts("Lock to earn", "%s · %d hours" % [rate, int(Data.STAKE_LOCK_H)], "")
		elif left > 0.0:
			_lock_row.set_texts("Locked " + InvestPage.qty_short(locked), "Free %s · %s" % [InvestPage.qty_short(free), rate], Game.clock(left))
		else:
			_lock_row.set_texts("Locked " + InvestPage.qty_short(locked), "Earning · can unlock", "Unlock")
		_convert.modulate.a = 1.0 if free > 0.0 else 0.55
	Page.set_enabled(_sell, free > 0.0, false)
	# Why Sell can't be used goes on the button itself, so it can't be missed.
	var sell_t := "Sell"
	if free <= 0.0 and locked > 0.0:
		sell_t = ("Sell · locked " + Game.clock(Game.stake_left(sym))) if Game.stake_left(sym) > 0.0 else "Sell · unlock first"
	if _sell.text != sell_t:
		_sell.text = sell_t
	var why := ""
	if total <= 0.0:
		why = div_line if div_line != "" else "Buy some to sell later"
	_why.text = why
	_why.visible = why != ""
	var news_n := int(Game.counters.get("news_total", 0))
	if news_n != _news_count:
		_news_count = news_n
		_fill_news()


func _fill_news() -> void:
	for ch in _news_box.get_children():
		ch.queue_free()
	var items := Game.news_for(sym)
	# No news: no empty section at all.
	_news_title.visible = not items.is_empty()
	_news_box.get_parent().visible = not items.is_empty()
	if items.is_empty():
		return
	for i in range(mini(items.size(), 3)):
		if i > 0:
			separator(_news_box)
		_news_box.add_child(NewsPage.news_row(items[i], false))


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and _scrubbing:
		_scrubbing = false
		if _chart:
			_chart.set_range(_chart.range_name)


func _on_buy() -> void:
	if Game.cash < 0.01:
		Kit.toast("No cash to spend")
		return
	TradeSheet.open(kind, sym, "buy")


func _blocked_sell() -> bool:
	## True (with a reason shown) when there are no free coins or shares to move.
	if Game.holding(_book(), sym) > 0.0:
		return false
	Kit.haptic("error")
	if kind == "coin" and Game.staked(sym) > 0.0 and Game.stake_left(sym) > 0.0:
		Kit.toast("All locked · free in " + Game.clock(Game.stake_left(sym)))
	elif kind == "coin" and Game.staked(sym) > 0.0:
		Kit.toast("Unlock them first (tap Locked)")
	else:
		Kit.toast("You don't own any yet")
	return true


func _on_sell() -> void:
	if not _blocked_sell():
		TradeSheet.open(kind, sym, "sell")


func _on_convert() -> void:
	if not _blocked_sell():
		TradeSheet.open(kind, sym, "convert")


func _on_stake() -> void:
	## One sheet for locking and unlocking.
	Kit.tick()
	var free := Game.holding(Game.coins, sym)
	var locked := Game.staked(sym)
	var actions: Array = []
	if locked > 0.0 and Game.stake_left(sym) <= 0.0:
		actions.append({"text": "Unlock " + qty_text(locked), "style": "primary", "call": _on_unstake})
	var matured := locked > 0.0 and Game.stake_left(sym) <= 0.0
	if free > 0.0 and not matured:   # unlock first, so ready coins are never re-locked by mistake
		# Any amount: slider, chips or a typed amount.
		TradeSheet.open(kind, sym, "lock")
		return
	actions.append({"text": "Close", "style": "plain"})
	var la := lock_after(sym, 0.0)
	var body_t := "%s Locked for %d hours." % [lock_earn_text(la), int(Data.STAKE_LOCK_H)]
	if bool(la["capped"]):
		body_t += "\n" + lock_limit_text()
	if free <= 0.0 and locked <= 0.0:
		body_t = "Buy some %s first, then lock them to earn more." % sym
	elif locked > 0.0 and Game.stake_left(sym) > 0.0:
		body_t += "\nUnlocks in " + Game.clock(Game.stake_left(sym)) + "."
	Kit.sheet("Lock " + sym, body_t, actions)


func _on_unstake() -> void:
	if Game.unstake(sym):
		Kit.haptic("success")
		Kit.toast("Unlocked " + sym, true)
