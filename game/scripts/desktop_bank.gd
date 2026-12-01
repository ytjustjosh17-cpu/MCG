class_name DeskBank
extends RefCounted
## The Bank's pictures on a computer (BankPage, Kit.desktop): the savings
## growth chart, a fixed term's bar on the term ladder and the loan's
## payments on a timeline. Every figure comes from the game's own sums:
## savings grow by Game.savings_per_hour() (asked through
## BankPage.saved_earns()), a term pays its Data rate, a loan its payments.
##
## E1 (economy, 1.4) slots: project() uses Game.savings_projection(start,
## hours) and loan_quote() Game.loan_quote(amount) when the game has them;
## term_payout() reads the payout Game.terms() reports.


static func project(start: float, hours: int) -> Array:
	## Savings hour by hour for `hours` hours from `start`, interest left in
	## (as the game pays it): the game's own rate and its cap.
	if Game.has_method("savings_projection"):
		var got = Game.call("savings_projection", start, hours)
		if got is Array and (got as Array).size() == hours + 1:
			return got
	var out: Array = [start]
	var b := start
	for h in hours:
		b += BankPage.saved_earns(b)
		out.append(b)
	return out


static func loan_quote(amount: float) -> Dictionary:
	## {payment, count, every_h, total} for a loan of `amount` (the same sums
	## Game.take_loan uses).
	if Game.has_method("loan_quote"):
		var q = Game.call("loan_quote", amount)
		if q is Dictionary and (q as Dictionary).has("payment"):
			return q
	var total := Game.loan_total(amount)
	return {"payment": total / float(Data.LOAN_PAYMENTS), "count": Data.LOAN_PAYMENTS, "every_h": Data.LOAN_EVERY_H, "total": total}


static func project_unpaused(start: float, hours: int, full: float) -> Array:
	## What the savings would do with no loan running: the full rate
	## (Data.BANK_RATE_H) up to `full` (BankPage.full_rate_up_to()), the
	## same sum the game pays. Drawn as a faint "would earn" line while paused.
	var out: Array = [maxf(0.0, start)]
	var b := maxf(0.0, start)
	var cap := full * Data.BANK_RATE_H
	for h in hours:
		b += minf(b * Data.BANK_RATE_H, cap) if cap > 0.0 else b * Data.BANK_RATE_H
		out.append(b)
	return out


static func term_payout(amount: float, rate: float) -> float:
	## What a fixed term pays back at the end (Game.terms() "payout").
	return amount * (1.0 + rate)


static func _font() -> Font:
	return UI.REG


class GrowthChart extends Control:
	## Savings over the next days: a pale line with a soft fill for what you
	## have saved, a dashed line for "with your cash put in too", the line
	## where the full rate stops, and the day marks under it. The mouse reads
	## a value at any hour.
	var days := 7
	var _main: Array = []
	var _more: Array = []
	var _cap := 0.0
	var _paused := false     # a loan runs: _more is the "would earn" ghost
	var _hover := -1.0
	var _sig := ""

	func _init() -> void:
		custom_minimum_size = Vector2(0, 168)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		resized.connect(queue_redraw)
		mouse_exited.connect(func():
			_hover = -1.0
			queue_redraw())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			_hover = e.position.x
			queue_redraw()

	func update(saved: float, cash: float, cap: float, paused := false) -> void:
		## Works the lines out again when the inputs moved enough to show
		## (savings move every second with interest: only when a figure shown
		## to three places changes).
		var sig := "%s|%s|%s|%s" % [Game.money_short(saved), Game.money_short(cash), Game.money_short(cap), paused]
		if sig == _sig:
			return
		_sig = sig
		_cap = cap
		_paused = paused
		_main = DeskBank.project(saved, days * 24)
		if paused:
			# Savings are flat while you owe: the faint line shows what they
			# would earn without the loan, so the pause has a price you can see.
			_more = DeskBank.project_unpaused(saved, days * 24, cap) if saved >= 1.0 else []
		else:
			_more = DeskBank.project(saved + cash, days * 24) if cash >= 1.0 and saved + cash > saved * 1.01 else []
		queue_redraw()

	func gain(hours: int) -> float:
		## What the savings gain in `hours` hours (from the line already worked out).
		if _main.size() <= hours:
			return 0.0
		return float(_main[hours]) - float(_main[0])

	func _draw() -> void:
		if _main.size() < 2 or size.x < 60.0 or size.y < 60.0:
			return
		var font := DeskBank._font()
		var fs := Kit.fs_caption()
		var bottom := float(fs) + 10.0   # the day marks
		var right := 8.0
		var top := float(fs) + 8.0
		# The scale starts a little under today's savings, so a week's
		# interest reads as growth (the guides and the hover give the values).
		var lo := float(_main[0])
		var hi := float(_main.back())
		if not _more.is_empty():
			hi = maxf(hi, float(_more.back()))
		if hi - lo < maxf(1.0, hi * 0.02):
			hi = lo + maxf(1.0, hi * 0.02)
		var room := hi - lo
		lo = maxf(0.0, lo - room * 0.35)
		hi += room * 0.12
		var w := size.x - right
		var h := size.y - bottom - top
		var n := _main.size()
		var to_xy := func(i: int, v: float) -> Vector2:
			return Vector2(w * float(i) / float(n - 1), top + h - (v - lo) / (hi - lo) * h)
		# Day marks and faint guides.
		for d in range(days + 1):
			var x := w * float(d) / float(days)
			draw_line(Vector2(x, top), Vector2(x, top + h), Color(UI.DESK_LINE, 0.9), 1.0)
			var t := "Now" if d == 0 else UI.dur(float(d) * 86400.0)
			var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tx := clampf(x - tw * 0.5, 0.0, size.x - tw)
			draw_string(font, Vector2(tx, size.y - 2.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.sub())
		# Where the full rate stops: above it the line grows slower.
		if _cap > 0.0 and _cap < hi:
			var cy: float = to_xy.call(0, _cap).y
			draw_dashed_line(Vector2(0, cy), Vector2(w, cy), Color(UI.WARN, 0.55), 1.0, 4.0)
			var ct := "Full rate up to " + Plain.money(_cap)
			draw_string(font, Vector2(4.0, cy - 4.0), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UI.WARN, 0.9))
		# With your cash too: dashed, quieter.
		if not _more.is_empty():
			var mp := PackedVector2Array()
			for i in range(0, n, 2):
				mp.append(to_xy.call(i, float(_more[i])))
			for i in range(mp.size() - 1):
				if i % 2 == 0:
					draw_line(mp[i], mp[i + 1], Color(UI.sub(), 0.6) if _paused else UI.sub(), 1.5, true)
			if _paused and mp.size() > 1:
				# Its end value, quiet, so the ghost reads as "would be".
				var gt := "Would be " + Plain.money(float(_more.back()))
				var gw := font.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var gp := mp[mp.size() - 1]
				draw_string(font, Vector2(clampf(gp.x - gw, 0.0, size.x - gw), maxf(float(fs), gp.y - 8.0)), gt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.sub())
		# Your savings: a line with a soft fill under it.
		var pts := PackedVector2Array()
		for i in range(n):
			pts.append(to_xy.call(i, float(_main[i])))
		var area := PackedVector2Array(pts)
		area.append(Vector2(pts[pts.size() - 1].x, top + h))
		area.append(Vector2(0, top + h))
		var cols := PackedColorArray()
		for p in area:
			cols.append(Color(UI.TEXT, 0.16 * (1.0 - clampf((p.y - top) / maxf(h, 1.0), 0.0, 1.0))))
		draw_polygon(area, cols)
		draw_polyline(pts, UI.TEXT, 2.0, true)
		draw_circle(pts[0], 4.0, UI.TEXT)
		# The end value.
		var et := Plain.money(float(_main.back()))
		var ew := font.get_string_size(et, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var ep := pts[pts.size() - 1]
		draw_string(font, Vector2(clampf(ep.x - ew, 0.0, size.x - ew), maxf(float(fs), ep.y - 8.0)), et, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.TEXT)
		if _hover >= 0.0:
			var i := clampi(int(round(_hover / w * float(n - 1))), 0, n - 1)
			var p := pts[i]
			draw_line(Vector2(p.x, top), Vector2(p.x, top + h), UI.sub(), 1.0)
			draw_circle(p, 4.5, UI.TEXT)
			var lines: Array = ["%s: %s" % ["Now" if i == 0 else "In " + UI.dur(float(i) * 3600.0), Plain.money(float(_main[i]))],
				"Interest " + ("+" + Plain.money(float(_main[i]) - float(_main[0])) if i > 0 and float(_main[i]) - float(_main[0]) >= 0.01 else Plain.money(0.0))]
			if not _more.is_empty():
				lines.append(("Without the loan: " if _paused else "With your cash: ") + Plain.money(float(_more[i])))
			var bw := 0.0
			for t in lines:
				bw = maxf(bw, font.get_string_size(String(t), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			bw += 16.0
			var bh := float(lines.size()) * (float(fs) + 6.0) + 8.0
			var bx := p.x + 10.0 if p.x + 10.0 + bw < size.x else p.x - 10.0 - bw
			var r := Rect2(bx, top, bw, bh)
			draw_rect(r, UI.PANEL)
			draw_rect(r, UI.DESK_LINE, false, 1.0)
			for k in lines.size():
				draw_string(font, Vector2(bx + 8.0, top + 4.0 + float(k + 1) * (float(fs) + 6.0) - 4.0), String(lines[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.TEXT if k == 0 else UI.sub())


class TermBar extends Control:
	## One fixed term on the ladder's shared time line (0 to `span` days): a
	## track, the lock as a bar, and (a running term) how far it has come.
	var days := 1.0
	var span := 7.0
	var progress := -1.0     # a running term: 0 to 1; an offer: -1
	var label := ""          # at the end of the bar ("Back Thu 14:00")

	func _init() -> void:
		custom_minimum_size = Vector2(120, 28)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_bar(d: float, s: float, prog: float, text: String) -> void:
		if d == days and s == span and absf(prog - progress) < 0.002 and text == label:
			return
		days = d
		span = s
		progress = prog
		label = text
		queue_redraw()

	func _draw() -> void:
		var font := DeskBank._font()
		var fs := Kit.fs_caption()
		var y := size.y * 0.5
		var bh := 8.0
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# Every bar on the ladder shares one scale: the room left after the
		# widest label any line can have.
		var reserve := font.get_string_size("Back Wed 00:00", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 12.0
		var full := maxf(20.0, size.x - reserve)
		var w := full * clampf(days / maxf(span, 0.01), 0.0, 1.0)
		# The shared line (what the longest term spans), faint, with a gap
		# where the label sits, so the words never sit on the line.
		var lx := minf(w + 8.0, size.x - tw)
		if label != "" and lx < full:
			draw_rect(Rect2(0, y - 1.0, maxf(0.0, lx - 6.0), 2.0), Color(UI.DESK_LINE, 1.0))
			var after := lx + tw + 6.0
			if after < full:
				draw_rect(Rect2(after, y - 1.0, full - after, 2.0), Color(UI.DESK_LINE, 1.0))
		else:
			draw_rect(Rect2(0, y - 1.0, full, 2.0), Color(UI.DESK_LINE, 1.0))
		if progress < 0.0:
			draw_rect(Rect2(0, y - bh * 0.5, w, bh), Color(UI.TEXT, 0.82))
		else:
			draw_rect(Rect2(0, y - bh * 0.5, w, bh), UI.track())
			draw_rect(Rect2(0, y - bh * 0.5, w * clampf(progress, 0.0, 1.0), bh), UI.TEXT)
		if label != "":
			draw_string(font, Vector2(lx, y + float(fs) * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.sub())


class LoanLine extends Control:
	## The loan's payments on a time line from when it was taken to the last
	## one: paid ones filled, the next one ringed, the rest hollow, each with
	## its amount and when. With no loan it shows what the biggest loan would
	## look like, quieter.
	var _pts: Array = []    # [{t, amount, state: "paid"/"next"/"later"/"preview"}]
	var _t0 := 0.0
	var _t1 := 1.0
	var _now := 0.0
	var _sig := ""

	func _init() -> void:
		custom_minimum_size = Vector2(0, 76)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func update() -> void:
		var l := Game.loan()
		var now := Game.now()
		var pts: Array = []
		var every := Game.loan_every_h() * 3600.0
		if l.is_empty():
			var q := DeskBank.loan_quote(Game.loan_limit())
			every = float(q["every_h"]) * 3600.0
			for k in int(q["count"]):
				pts.append({"t": now + float(k + 1) * every, "amount": float(q["payment"]), "state": "preview"})
			_t0 = now
		else:
			var left := int(l["left"])
			var count := Game.loan_payments()
			var paid := count - left
			var first := float(l["next"]) - float(paid) * every
			for k in count:
				var st := "paid" if k < paid else ("next" if k == paid else "later")
				pts.append({"t": first + float(k) * every, "amount": float(l["payment"]), "state": st})
			_t0 = first - every
		_t1 = float(pts.back()["t"]) if not pts.is_empty() else _t0 + 1.0
		_pts = pts
		_now = now
		var sig := "%d:%d:%s" % [pts.size(), int(now / 30.0), str(l.get("left", -1))]
		if sig != _sig:
			_sig = sig
			queue_redraw()

	func _draw() -> void:
		if _pts.is_empty() or size.x < 80.0:
			return
		var font := DeskBank._font()
		var fs := Kit.fs_caption()
		var pad := 28.0
		var y := 14.0
		var w := size.x - pad * 2.0
		var span := maxf(1.0, _t1 - _t0)
		var x_of := func(t: float) -> float: return pad + w * clampf((t - _t0) / span, 0.0, 1.0)
		var preview: bool = String(_pts[0]["state"]) == "preview"
		draw_line(Vector2(pad, y), Vector2(pad + w, y), UI.track(), 2.0)
		if not preview:
			draw_line(Vector2(pad, y), Vector2(x_of.call(_now), y), UI.TEXT, 2.0)
			# Taken: a short tick at the start.
			draw_line(Vector2(pad, y - 5.0), Vector2(pad, y + 5.0), UI.sub(), 1.0)
		var gap := w / float(maxi(1, _pts.size()))
		for p in _pts:
			var x: float = x_of.call(float(p["t"]))
			var st := String(p["state"])
			match st:
				"paid":
					draw_circle(Vector2(x, y), 5.0, UI.TEXT)
				"next":
					draw_circle(Vector2(x, y), 8.0, UI.PANEL)
					draw_arc(Vector2(x, y), 7.0, 0.0, TAU, 24, UI.TEXT, 2.0, true)
					draw_circle(Vector2(x, y), 3.0, UI.TEXT)
				_:
					draw_circle(Vector2(x, y), 6.0, UI.PANEL)
					draw_arc(Vector2(x, y), 5.0, 0.0, TAU, 20, UI.sub() if st == "later" else UI.faint(), 1.5, true)
			var a := Plain.money(float(p["amount"]))
			var when := "Paid" if st == "paid" else ("in " + UI.dur(maxf(0.0, float(p["t"]) - _now)))
			var show := gap >= 50.0 or st == "next"
			if not show:
				continue
			var col := UI.TEXT if st == "next" else UI.sub()
			for k in 2:
				var t := a if k == 0 else when
				var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var tx := clampf(x - tw * 0.5, 0.0, size.x - tw)
				draw_string(font, Vector2(tx, y + 18.0 + float(fs) + float(k) * (float(fs) + 4.0)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col if k == 0 else UI.sub())
