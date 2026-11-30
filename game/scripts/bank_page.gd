class_name BankPage
extends Page
## The bank: savings that earn interest every hour, fixed terms that lock
## cash for 1, 3 or 7 days at a set rate, and one loan at a time paid back in
## set payments.

const DAYS := ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

var _saved: Label
var _rate: Label
var _full: Label
var _loan_title: Label
var _loan_line: Label
var _loan_btn: Button
var _minus: Label
var _dots: HBoxContainer
var _paid_l: Label
var _room_l: Label
var _opt_rows: Array = []   # [Row, days, rate]
var _run_card: VBoxContainer
var _run_sig := "-"
var _repaid_ms := -100000   # a quick second tap after paying off must not open Borrow
var _cols: TwoColMove


func _init() -> void:
	super("Bank", true)
	wide = true   # wide screens: savings and the loan on the left, fixed terms on the right
	if Kit.desktop:
		set_meta("desk_full", true)   # a computer: the whole section area, not the inspector (main.gd)


func build() -> void:
	if Kit.desktop:
		_build_desk()
		return
	body.add_child(ClaimList.new(["term"]))   # ended terms wait here for a tap
	var sc := card()
	var sp := padded(sc, 16, 14)
	sp.add_child(UI.label("Savings", 13, UI.SUB))
	_saved = UI.display("", 40)
	sp.add_child(_saved)
	_rate = UI.label("", 15, UI.TEXT)
	sp.add_child(_rate)
	_full = UI.label("", 13, UI.SUB)
	sp.add_child(_full)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	sp.add_child(row)
	for spec in [["Deposit", "bank_in", true], ["Withdraw", "bank_out", false]]:
		var b := UI.pill(String(spec[0]), UI.TEXT if spec[2] else UI.RAISED, UI.INK if spec[2] else UI.TEXT, 17, 24)
		b.custom_minimum_size = Vector2(0, UI.BTN_PRIMARY_H)   # the same pair as Buy and Sell on a coin
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not spec[2]:
			Plain.outline(b)   # Deposit is the filled one; Withdraw is an outline
		var m: String = spec[1]
		b.pressed.connect(func():
			Kit.tick()
			if (m == "bank_in" and Game.cash < 0.01) or (m == "bank_out" and Game.savings() < 0.01):
				Kit.toast("Nothing to move")
				return
			TradeSheet.open("bank", "", m))
		Kit.press_fx(b)
		row.add_child(b)

	# Fixed terms: lock cash for a set time at a set rate; the return is shown
	# before you commit.
	var th := HBoxContainer.new()
	body.add_child(th)
	var tl := UI.label("Fixed terms", 17, UI.TEXT, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tl)
	_room_l = UI.label("", 13, UI.SUB)
	_room_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(_room_l)
	var oc := card()
	var first := true
	for r in Game.term_rates():
		if not first:
			separator(oc, 16)
		first = false
		var orow := Row.new("", "", true)
		var d := int(r["days"])
		var rate := float(r["rate"])
		orow.pressed.connect(func(): _open_term_sheet(d, rate))
		oc.add_child(orow)
		_opt_rows.append([orow, d, rate])
	_run_card = card()
	_run_card.visible = false

	var lc := card()
	var lp := padded(lc, 16, 14)
	_loan_title = UI.label("", 17, UI.TEXT, true)
	lp.add_child(_loan_title)
	_loan_line = UI.label("", 13, UI.SUB)
	_loan_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lp.add_child(_loan_line)
	# Payments as segments: paid ones lit, the rest a quiet track, with words under.
	_dots = HBoxContainer.new()
	_dots.add_theme_constant_override("separation", 6)
	lp.add_child(_dots)
	for i in Data.LOAN_PAYMENTS:
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(0, 6)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dots.add_child(d)
	_paid_l = UI.label("", 13, UI.SUB)
	lp.add_child(_paid_l)
	_loan_btn = UI.secondary_btn("")
	_loan_btn.pressed.connect(_on_loan)
	Kit.press_fx(_loan_btn)
	lp.add_child(_loan_btn)
	_minus = UI.label("", 13, UI.DOWN)
	_minus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_minus)
	# Narrow: one column, as built. Wide (Plain.two_cols()): savings and the loan on
	# the left, the fixed terms beside them. Nodes move, nothing is rebuilt.
	_cols = TwoColMove.new(body, [sc.get_parent(), lc.get_parent()], [th, oc.get_parent(), _run_card.get_parent()], 0.5)
	_fit_cols.call_deferred()
	Kit.layout_changed.connect(_fit_cols)   # after TwoColMove's own Kit.wide
	resized.connect(_fit_cols.bind(false), CONNECT_DEFERRED)   # a resize within one size class


func _fit_cols(_l := false) -> void:
	_cols.apply(Plain.two_cols())


func refresh() -> void:
	if _saved == null:
		return
	_saved.text = Game.money(Game.savings())
	# The real £ an hour (after the cap), and where the full rate stops.
	var full := full_rate_up_to()
	if Game.savings() >= 0.01:
		_rate.text = "Earns %s an hour" % Game.money_short(Game.savings_per_hour())
	else:
		_rate.text = "Earns %s%% an hour" % _pct(Data.BANK_RATE_H)
	_full.text = ("Only the first %s earns" if Game.savings() > full * 1.001 else "Full rate up to %s saved") % Game.money_short(full)
	var l := Game.loan()
	var has := not l.is_empty()
	var fee := int(round(Data.LOAN_FEE * 100.0))
	_dots.visible = has
	_paid_l.visible = has
	if has:
		var left := int(l["left"])
		var paid := Data.LOAN_PAYMENTS - left
		# The one thing that matters soon, in bold: the next payment.
		_loan_title.text = "Next payment %s in %s" % [Game.money_short(float(l["payment"])), Plain.dur(maxf(0.0, float(l["next"]) - Game.now()))]
		_loan_line.text = "Loan: %s left to pay" % Game.money_short(Game.loan_owed())
		for i in _dots.get_child_count():
			(_dots.get_child(i) as ColorRect).color = UI.TEXT if i < paid else UI.TRACK
		_paid_l.text = "%d of %d paid · %d%% fee included" % [paid, Data.LOAN_PAYMENTS, fee]
		_loan_btn.text = "Pay it all now · " + Game.money_short(Game.loan_owed())
		Plain.desk_enabled(_loan_btn, Game.cash >= Game.loan_owed())
	else:
		_loan_title.text = "Loan"
		_loan_line.text = "Borrow up to %s. Repay in %d parts, one every %d hours. Fee: %d%%." % [Game.money_short(Game.loan_limit()), Data.LOAN_PAYMENTS, int(Data.LOAN_EVERY_H), fee]
		_loan_btn.text = "Borrow"
		Page.set_enabled(_loan_btn, true, false)
	_refresh_terms()
	_minus.visible = Game.in_minus()
	_minus.text = "You're %s in the minus. Buying waits until your income covers it." % Game.money_short(-Game.cash)
	if Kit.desktop and not has:
		_loan_title.text = "No loan running"   # the panel is already called Loan


func _on_loan() -> void:
	Kit.tick()
	if Time.get_ticks_msec() - _repaid_ms < 600:
		return
	if Game.loan().is_empty():
		TradeSheet.open("loan", "", "loan")
	elif Game.repay_loan():
		_repaid_ms = Time.get_ticks_msec()
		Kit.haptic("success")
		Kit.toast("Loan paid off", true)
		Game.flush_changes()
	else:
		Kit.toast("Need %s more" % Game.money_short(Game.loan_owed() - Game.cash))


static func saved_earns(saved: float) -> float:
	## What this much in savings would really earn an hour: the game's own
	## savings_per_hour(), asked with the amount for a moment, then put back.
	var keep := Game.savings()
	Game.bank["saved"] = maxf(0.0, saved)
	var v := Game.savings_per_hour()
	Game.bank["saved"] = keep
	return v


static func full_rate_up_to() -> float:
	## Savings above this earn nothing more: the most an hour can pay, at the full rate.
	if Game.has_method("savings_rate_now"):
		return float((Game.call("savings_rate_now") as Dictionary).get("full_rate_up_to", 0.0))
	return saved_earns(1.0e30) / Data.BANK_RATE_H


static func back_pct() -> String:
	## Breaking a term early gives this % back (Data.TERM_BREAK_FEE).
	return _pct(1.0 - Data.TERM_BREAK_FEE)


static func per_day(rate: float, days: int) -> String:
	## A term's total rate as "24% a day", so terms compare with each other.
	return "%s%% a day" % str(int(round(rate / float(maxi(1, days)) * 100.0)))


static func when_text(unix: float) -> String:
	## "Mon 12:00" in local time.
	var d := Time.get_datetime_dict_from_unix_time(int(unix + float(Game._tz_bias_min) * 60.0))
	return "%s %02d:%02d" % [DAYS[int(d["weekday"])], int(d["hour"]), int(d["minute"])]


func _refresh_terms() -> void:
	if Kit.desktop:
		_dk_refresh_terms()
		return
	var room := Game.term_cap_left()
	_room_l.text = "Up to %s can be locked" % Game.money_short(room)
	for it in _opt_rows:
		var row: Row = it[0]
		var d: int = it[1]
		var rate: float = it[2]
		row.set_texts("%d day%s" % [d, "" if d == 1 else "s"], "Back %s · about %s" % [when_text(Game.now() + float(d) * 86400.0), per_day(rate, d)])
		# Plain bold text: these are choices, not the page's main button (Deposit is).
		Plain.price(row, "+%s%%" % _pct(rate))
	# Running terms: rebuilt only when the set changes; times update in place.
	var ts: Array = Game.terms()
	var sig := ""
	for t in ts:
		sig += "%d:%d," % [int(t["start"]), int(t["days"])]
	if sig != _run_sig:
		_run_sig = sig
		for ch in _run_card.get_children():
			ch.queue_free()
		for i in range(ts.size()):
			if i > 0:
				separator(_run_card, 16)
			var r := Row.new("", "", true)
			var idx := i
			r.pressed.connect(func(): _on_break(idx))
			_run_card.add_child(r)
	_run_card.visible = not ts.is_empty()
	var k := 0
	for ch in _run_card.get_children():
		if ch is Row and k < ts.size():
			var t: Dictionary = ts[k]
			(ch as Row).set_texts("%s for %d day%s" % [Game.money_short(float(t["amount"])), int(t["days"]), "" if int(t["days"]) == 1 else "s"],
				"%s back in %s" % [Game.money_short(float(t["payout"])), Plain.dur(float(t["left_s"]))] if float(t["left_s"]) > 0.0 else "Ready to collect",
				"Break")
			(ch as Row).value_l.add_theme_color_override("font_color", UI.SUB)
			k += 1


static func _pct(rate: float) -> String:
	var v := rate * 100.0
	return str(snappedf(v, 0.1)) if absf(v - round(v)) > 0.01 else str(int(round(v)))


func _open_term_sheet(days: int, rate: float) -> void:
	Kit.tick()
	if not Game.loan().is_empty():
		Kit.toast("Pay off your loan first")
		return
	var most := minf(Game.cash, Game.term_cap_left())
	if most < 1.0:
		Kit.toast("No room left" if Game.term_cap_left() < 1.0 else "No cash to lock")
		return
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var amt := UI.display("", Kit.fs_title() if Kit.desktop else 40)
	box.add_child(amt)
	var back := UI.label("", Kit.fs_secondary() if Kit.desktop else 15, UI.SUB)
	back.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(back)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	box.add_child(chips)
	var go := UI.primary_btn("")
	var cur := [most]
	var show := func():
		amt.text = Game.money_short(cur[0])
		back.text = "Get %s back on %s\n%s" % [Game.money_short(cur[0] * (1.0 + rate)), when_text(Game.now() + float(days) * 86400.0), "About " + per_day(rate, days)]
		go.text = "Lock %s for %d day%s" % [Game.money_short(cur[0]), days, "" if days == 1 else "s"]
	for f in [0.25, 0.5, 0.75, 1.0]:
		var c: Button
		if Kit.desktop:
			c = DeskUI.button("Max" if f == 1.0 else "%d%%" % int(f * 100.0), "secondary")
		else:
			c = UI.pill("Max" if f == 1.0 else "%d%%" % int(f * 100.0), UI.RAISED, UI.TEXT, 15, 16)
			c.custom_minimum_size = Vector2(0, 48)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ff: float = f
		c.pressed.connect(func():
			Kit.tick()
			cur[0] = maxf(1.0, most * ff)
			show.call())
		Kit.press_fx(c)
		chips.add_child(c)
	box.add_child(go)
	show.call()
	var root := Kit.sheet("%d-day term · +%s%%" % [days, _pct(rate)], "Locked until the end. Break early: get %s%% back, no interest." % back_pct(), [{"text": "Close", "style": "plain"}], true, box)
	if Kit.desktop:
		Kit.set_default(root, go)   # Enter locks
	var done := [false]   # a fast second tap while the sheet slides away opens nothing more
	go.pressed.connect(func():
		if done[0]:
			return
		if Game.open_term(days, cur[0]):
			done[0] = true
			Kit.haptic("success")
			Kit.toast("Locked %s for %d day%s" % [Game.money_short(cur[0]), days, "" if days == 1 else "s"], true)
			Game.flush_changes()
			Kit.close_top()
		else:
			Kit.haptic("error")
			Kit.toast("Couldn't lock that"))
	Kit.press_fx(go)


func _on_break(i: int) -> void:
	Kit.tick()
	var ts: Array = Game.terms()
	if i >= ts.size():
		return
	var t: Dictionary = ts[i]
	if float(t["left_s"]) <= 0.0:
		Kit.toast("It's in To claim at the top")
		return
	Kit.sheet("Break this term?", "You get %s back now (%s%%), with no interest. Waiting %s gets you %s." % [Game.money_short(float(t["amount"]) * (1.0 - Data.TERM_BREAK_FEE)), back_pct(), Plain.dur(float(t["left_s"])), Game.money_short(float(t["payout"]))], [
		{"text": "Keep it", "style": "primary"},
		{"text": "Break early", "style": "plain", "call": func():
			var got := Game.break_term(i)
			if got > 0.0:
				Kit.toast("%s back" % Game.money_short(got), true)
				Game.flush_changes()},
	])


# ---- desktop (Kit.desktop) ---------------------------------------------------
# Panels: savings and the loan side by side (one above the other when
# narrow); under them two columns: the fixed terms as a table (click a line
# to lock cash) and the running terms with Break on each, beside the loan's
# payments still to come and the bank's rules in figures. The page starts at
# the same left edge as every section (Plain.desk_fit) and each panel ends
# at its content. The figures are the phone's own refresh(); only the
# terms differ.

var _dk_split: BoxContainer
var _dk_lower: BoxContainer   # the terms beside the loan's payments and the rules
var _dk_interest: Label
var _dk_pay: DeskPanel
var _dk_pay_t: DeskTable
var _dk_rules: Array = []     # value labels of "How the bank works"
var _dk_how: DeskPanel
var _dk_how_g: GridContainer   # its lines: one column, or two (savings | loans) under both columns
var _dk_lc: VBoxContainer
var _dk_rc: VBoxContainer
var _dk_terms: DeskTable
var _dk_run: DeskPanel
var _dk_run_t: DeskTable
var _dk_break: Array = []   # Break buttons, one per running term


func _fit_column() -> void:
	if Kit.desktop:
		Plain.desk_fit(self)
		_dk_arrange()
		return
	super()


func _build_desk() -> void:
	body.add_child(ClaimList.new(["term"]))   # ended terms wait here for a click
	_dk_split = BoxContainer.new()
	_dk_split.add_theme_constant_override("separation", 16)
	body.add_child(_dk_split)
	var sv := DeskPanel.new("Savings")
	sv.size_flags_vertical = Control.SIZE_FILL
	_dk_split.add_child(sv)
	_saved = UI.display("", Kit.fs_title())
	sv.body.add_child(_saved)
	_rate = UI.label("", Kit.fs_body(), UI.TEXT)
	sv.body.add_child(_rate)
	_full = UI.label("", Kit.fs_caption(), Plain.sub_col())
	_full.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.body.add_child(_full)
	_dk_interest = UI.label("", Kit.fs_caption(), Plain.sub_col())
	DeskUI.tip(_dk_interest, "All the interest your savings have paid")
	sv.body.add_child(_dk_interest)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.body.add_child(gap)
	var row := Plain.desk_row(8)
	sv.body.add_child(row)
	for spec in [["Deposit", "bank_in", "primary", "Move cash into savings"], ["Withdraw", "bank_out", "secondary", "Move savings back to cash"]]:
		var b := DeskUI.button(String(spec[0]), String(spec[2]), String(spec[3]))
		b.custom_minimum_size.y = Kit.primary_h()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var m: String = spec[1]
		b.pressed.connect(func():
			Kit.tick()
			if (m == "bank_in" and Game.cash < 0.01) or (m == "bank_out" and Game.savings() < 0.01):
				Kit.toast("Nothing to move")
				return
			TradeSheet.open("bank", "", m))
		row.add_child(b)
	var lp := DeskPanel.new("Loan")
	lp.size_flags_vertical = Control.SIZE_FILL
	_dk_split.add_child(lp)
	_loan_title = UI.label("", Kit.fs_body(), UI.TEXT, true)
	_loan_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lp.body.add_child(_loan_title)
	_loan_line = UI.label("", Kit.fs_caption(), Plain.sub_col())
	_loan_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lp.body.add_child(_loan_line)
	_dots = HBoxContainer.new()
	_dots.add_theme_constant_override("separation", 4)
	lp.body.add_child(_dots)
	for i in Data.LOAN_PAYMENTS:
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(0, 4)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dots.add_child(d)
	_paid_l = UI.label("", Kit.fs_caption(), Plain.sub_col())
	lp.body.add_child(_paid_l)
	var gap2 := Control.new()
	gap2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lp.body.add_child(gap2)
	_loan_btn = DeskUI.button("", "secondary")
	_loan_btn.custom_minimum_size.y = Kit.primary_h()
	_loan_btn.pressed.connect(_on_loan)
	lp.body.add_child(_loan_btn)
	# Under them: the terms on the left, the loan's payments and the rules on the right.
	_dk_lower = BoxContainer.new()
	_dk_lower.add_theme_constant_override("separation", 16)
	body.add_child(_dk_lower)
	var lc := Plain.desk_col(16)
	_dk_lower.add_child(lc)
	var rc := Plain.desk_col(16)
	_dk_lower.add_child(rc)
	_dk_lc = lc
	_dk_rc = rc
	# Fixed terms: what each pays, and when it comes back.
	var tp := DeskPanel.new("Fixed terms", true)
	lc.add_child(tp)
	_room_l = UI.label("", Kit.fs_caption(), Plain.sub_col())
	tp.header_right.add_child(DeskUI.tip(_room_l, "All your running terms together can hold at most this much more"))
	_dk_terms = DeskTable.new([
		{"key": "term", "title": "Term", "min": 64, "semibold": true, "sortable": false},
		{"key": "rate", "title": "Pays", "width": 64, "align": "right", "sortable": false, "tip": "On top of what you lock, at the end"},
		{"key": "day", "title": "A day", "width": 64, "align": "right", "sortable": false},
		{"key": "back", "title": "Back on", "width": 96, "align": "right", "sortable": false},
	])
	_dk_terms.selectable = false
	_dk_terms.row_clicked.connect(func(id):
		for it in _opt_rows:
			if str(it[1]) == str(id):
				_open_term_sheet(int(it[1]), float(it[2])))
	tp.body.add_child(_dk_terms)
	for r in Game.term_rates():
		_opt_rows.append([null, int(r["days"]), float(r["rate"])])
	_dk_run = DeskPanel.new("Running terms", true)
	lc.add_child(_dk_run)
	_dk_run_t = DeskTable.new([
		{"key": "amt", "title": "Locked", "min": 70, "semibold": true, "sortable": false},
		{"key": "pay", "title": "Pays back", "width": 80, "align": "right", "sortable": false},
		{"key": "left", "title": "Ends in", "width": 72, "align": "right", "sortable": false},
		{"key": "brk", "title": "", "width": 72, "align": "right", "sortable": false},
	])
	_dk_run_t.selectable = false
	_dk_run.body.add_child(_dk_run_t)
	# The loan's payments still to come (only while one runs).
	_dk_pay = DeskPanel.new("Loan payments", true)
	rc.add_child(_dk_pay)
	_dk_pay_t = DeskTable.new([
		{"key": "n", "title": "Payment", "min": 80, "sortable": false},
		{"key": "amt", "title": "Amount", "width": 80, "align": "right", "sortable": false},
		{"key": "due", "title": "Due", "width": 96, "align": "right", "sortable": false},
		{"key": "in", "title": "In", "width": 80, "align": "right", "sortable": false},
	])
	_dk_pay_t.selectable = false
	_dk_pay.body.add_child(_dk_pay_t)
	# The rules, in figures (the same numbers the bank uses).
	var hw := DeskPanel.new("How the bank works")
	rc.add_child(hw)
	_dk_how = hw
	_dk_how_g = GridContainer.new()
	_dk_how_g.add_theme_constant_override("h_separation", 48)
	_dk_how_g.add_theme_constant_override("v_separation", 0)
	hw.body.add_child(_dk_how_g)
	for spec in [["Savings", "Interest is paid every hour"], ["Fixed terms", "All your running terms together"], ["Break a term early", "Get this part back now, with no interest"], ["Loan", "One at a time, paid back in equal parts"], ["Loan fee", "Already in the payments"], ["A payment due", "It is paid even if your cash runs out"]]:
		var ln: Array = Plain.desk_line(String(spec[0]), "", String(spec[1]))
		(ln[0] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_dk_how_g.add_child(ln[0])
		_dk_rules.append(ln[1])
	_minus = UI.label("", Kit.fs_secondary(), UI.DOWN)
	_minus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_minus)
	resized.connect(_dk_arrange, CONNECT_DEFERRED)
	Kit.layout_changed.connect(func(_l: bool): _dk_arrange())
	_dk_arrange.call_deferred()


func _dk_arrange() -> void:
	## Savings beside the loan when each gets about 240; the lower two
	## columns side by side when each gets about 400.
	if _dk_split == null or _dk_lower == null:
		return
	var w := Plain.desk_width()
	_dk_split.vertical = w < 500.0
	_dk_lower.vertical = w < 820.0
	for box in [_dk_split, _dk_lower]:
		for ch in (box as Control).get_children():
			(ch as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _dk_refresh_terms() -> void:
	var room := Game.term_cap_left()
	_room_l.text = "Room for %s" % Game.money_short(room)
	var rows: Array = []
	for it in _opt_rows:
		var d: int = it[1]
		var rate: float = it[2]
		rows.append({"id": str(d), "tip": "Lock cash for %d day%s: get it back with +%s%% on %s.\nBreak early: %s%% back, no interest. Click to choose how much." % [d, "" if d == 1 else "s", _pct(rate), when_text(Game.now() + float(d) * 86400.0), back_pct()],
			"cells": {"term": "%d day%s" % [d, "" if d == 1 else "s"], "rate": "+%s%%" % _pct(rate), "day": per_day(rate, d).replace(" a day", ""), "back": when_text(Game.now() + float(d) * 86400.0)}})
	_dk_terms.set_rows(rows)
	var ts: Array = Game.terms()
	_dk_run.visible = not ts.is_empty()
	while _dk_break.size() < ts.size():
		var idx := _dk_break.size()
		var b := DeskUI.button("Break", "plain", "Get the cash back now, less the fee, with no interest")
		b.custom_minimum_size = Vector2(64, 28)
		b.pressed.connect(func(): _on_break(idx))
		_dk_break.append(b)
	var run: Array = []
	for i in range(ts.size()):
		var t: Dictionary = ts[i]
		var ready := float(t["left_s"]) <= 0.0
		run.append({"id": str(i), "tip": "%s for %d day%s, back on %s" % [Game.money_short(float(t["amount"])), int(t["days"]), "" if int(t["days"]) == 1 else "s", when_text(Game.now() + float(t["left_s"]))],
			"cells": {"amt": Game.money_short(float(t["amount"])), "pay": Game.money_short(float(t["payout"])), "left": "Ready" if ready else Plain.dur(float(t["left_s"])), "brk": "" if ready else _dk_break[i]}})
	_dk_run_t.set_rows(run)
	_dk_refresh_more()


func _dk_refresh_more() -> void:
	## Interest so far, the loan's payments to come, and the rules in figures.
	var got := float(Game.counters.get("interest_earned", 0.0))
	_dk_interest.text = ("Interest so far " + Game.money_short(got)) if got >= 0.01 else ""
	_dk_interest.visible = got >= 0.01
	var l := Game.loan()
	_dk_pay.visible = not l.is_empty()
	# The rules: on the right beside the terms while no loan runs; with one,
	# the payments take the right, so the rules run under both columns in two
	# halves (savings | loans) and neither column hangs far below the other.
	var across := not l.is_empty() and not _dk_lower.vertical
	var to: Control = body if across else _dk_rc
	if _dk_how.get_parent() != to:
		_dk_how.get_parent().remove_child(_dk_how)
		to.add_child(_dk_how)
		if across:
			body.move_child(_dk_how, _dk_lower.get_index() + 1)
	var cols := 2 if across else 1
	if _dk_how_g.columns != cols:
		_dk_how_g.columns = cols
		# Two columns fill row by row: order the lines so the left half is
		# savings and terms, the right half the loan.
		var order: Array = [0, 3, 1, 4, 2, 5] if cols == 2 else [0, 1, 2, 3, 4, 5]
		var lines: Array = []
		for lb in _dk_rules:
			lines.append((lb as Control).get_parent())
		for k in order.size():
			_dk_how_g.move_child(lines[order[k]], k)
	if not l.is_empty():
		var left := int(l["left"])
		var rows: Array = []
		for k in range(left):
			var due := float(l["next"]) + float(k) * Data.LOAN_EVERY_H * 3600.0
			rows.append({"id": str(k), "cells": {"n": "%d of %d" % [Data.LOAN_PAYMENTS - left + k + 1, Data.LOAN_PAYMENTS],
				"amt": Game.money_short(float(l["payment"])), "due": when_text(due), "in": Plain.dur(maxf(0.0, due - Game.now()))},
				"colors": {"amt": UI.TEXT if k == 0 else Plain.sub_col(), "n": UI.TEXT if k == 0 else Plain.sub_col()}})
		_dk_pay_t.set_rows(rows)
	var days: Array = []
	for r in Game.term_rates():
		days.append(str(int(r["days"])))
	var dl: String = (", ".join(days.slice(0, days.size() - 1)) + " or " + String(days.back())) if days.size() > 1 else "".join(days)
	var vals := [
		"%s%% an hour, full rate up to %s" % [_pct(Data.BANK_RATE_H), Game.money_short(full_rate_up_to())],
		"%s days · up to %s locked" % [dl, Game.money_short(Game.term_cap())],
		"%s%% back, no interest" % back_pct(),
		"Up to %s · %d payments, one every %s" % [Game.money_short(Game.loan_limit()), Data.LOAN_PAYMENTS, Plain.hours(Data.LOAN_EVERY_H)],
		"%d%%" % int(round(Data.LOAN_FEE * 100.0)),
		"Comes out of cash, even into the minus",
	]
	for i in _dk_rules.size():
		if (_dk_rules[i] as Label).text != vals[i]:
			(_dk_rules[i] as Label).text = vals[i]


func _notification(what: int) -> void:
	# Break buttons out of the table go with the page.
	if what == NOTIFICATION_PREDELETE:
		for b in _dk_break:
			if is_instance_valid(b) and (b as Node).get_parent() == null:
				(b as Node).free()
