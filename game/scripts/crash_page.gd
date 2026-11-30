class_name CrashPage
extends CasinoGame
## Crash: the multiplier climbs until it crashes; cash out before it does.
## The crash point is fixed before the round starts (CrashMath) and kept in
## Game.ui["crash_round"] with the stake, so closing the app can't re-roll
## it. With an auto cash-out target the result is known at the start and is
## paid at once. A manual cash-out pays the moment you tap; leaving the page
## mid-climb cashes out there. A round left open by closing the app is
## settled as lost when you come back (unless the auto target already paid it).

const TARGETS := [0.0, 1.2, 1.5, 2.0, 3.0, 5.0, 10.0, 25.0, 100.0]   # 0 = off
const CRASH_HOLD_MS := 600   # after a crash, taps this soon were meant for Cash out

var _cm := CrashMath.new()
var _graph: Graph
var _bet: BetBar
var _go: Button
var _auto_row: HBoxContainer
var _auto_l: Label
var _pays_l: Label        # under the stepper: what the target pays at this bet
var _target_i := 0
var _round := {}          # the live round: crash, stake, target, paid
var _t := 0.0
var _running := false
var _hidden_win := 0.0
var _history: Array = []
var _go_key := ""


func _init() -> void:
	super("Crash", true)


func play_button() -> Button:
	return _go


func finish_for_test() -> void:
	if _running:
		_on_go()   # cash out at once
	await get_tree().create_timer(0.2).timeout


func build_game() -> void:
	_settle_left_over()
	add_results_strip("crash_x")
	_graph = Graph.new()
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.add_child(_graph)
	pin_results(_graph)   # the last crash points ride the graph's top edge
	_bet = BetBar.new()
	_bet.key = game_id()
	dock.add_child(_bet)
	# Auto cash-out target: - and + step through the choices.
	_auto_row = HBoxContainer.new()
	_auto_row.add_theme_constant_override("separation", 8)
	dock.add_child(_auto_row)
	var al := UI.label("Auto cash out", 15, UI.TEXT)
	al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_auto_row.add_child(al)
	var down := icon_quiet("minus", func(): _step_target(-1))
	_auto_row.add_child(down)
	_auto_l = UI.label("", 17, UI.TEXT, true)
	_auto_l.custom_minimum_size = Vector2(84, 0)
	_auto_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_auto_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_auto_row.add_child(_auto_l)
	var up := icon_quiet("plus", func(): _step_target(1))
	_auto_row.add_child(up)
	for b in [down, up]:
		b.size_flags_horizontal = Control.SIZE_FILL
	_pays_l = UI.label("", 13, UI.SUB)
	_pays_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pays_l.clip_text = true
	_pays_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	dock.add_child(_pays_l)
	_go = primary("Bet", _on_go)
	dock.add_child(_go)
	_target_i = clampi(int(Game.ui.get("crash_target_i", 0)), 0, TARGETS.size() - 1)
	tree_exiting.connect(_on_leave)


func go_word() -> String:
	return "bet, cash out"


func game_id() -> String:
	return "crash"


func details_text(_extra := "") -> String:
	return super("The crash point is set when you bet.")


func info_content() -> Control:
	return how_to(["Watch the number climb. Tap Cash out before it crashes.", "Win your bet times the number. Crash first and you lose the bet.", "Auto cash out: sets your exit number for you."])


func _on_leave() -> void:
	## Leaving mid-climb cashes out at the current multiplier (if it hasn't crashed).
	if _running:
		_cash_out()
		Game.ui.erase("crash_round")
		Game.save_game()


func _settle_left_over() -> void:
	## A round still open from before the app closed: lost (if not already paid).
	if Game.ui.has("crash_round"):
		var r: Dictionary = Game.ui["crash_round"]
		GameLog.info("casino", "Crash round left open settled (%s)" % ("paid" if bool(r.get("paid", false)) else "lost"))
		Game.ui.erase("crash_round")
		Game.save_game()


func _step_target(d: int) -> void:
	if _running:
		return
	Kit.haptic("selection")
	_target_i = clampi(_target_i + d, 0, TARGETS.size() - 1)
	Game.ui["crash_target_i"] = _target_i
	refresh()


func refresh() -> void:
	if _go == null:
		return
	_bet.locked = _running
	_bet.refresh()
	var tg: float = TARGETS[_target_i]
	_auto_l.text = "Off" if tg <= 0.0 else "at %s×" % _fmt(tg)
	# What the target (or 2× with Auto off) pays back at this bet, after the house cut.
	var at := tg if tg > 0.0 else 2.0
	_pays_l.text = "Pays %s at %s×" % [Game.money_short(Game.casino_net(_bet.value * at)), _fmt(at)]
	_auto_row.modulate.a = 0.4 if _running else 1.0
	status.set_chips(Game.chips() - _hidden_win)
	_update_go()


func _update_go() -> void:
	## Touches the button only when its words change (this runs every frame
	## mid-round). Cash out is the one red button while it climbs.
	var t := "Bet · " + Game.money_short(_bet.value)
	var state := 0
	if _running and not bool(_round.get("paid", false)):
		t = "Cash out · " + Game.money_short(Game.casino_net(float(_round["stake"]) * CrashMath.at(_t)))
		state = 1
	elif _running:
		t = "Skip to result"   # you're paid: no need to watch the rest
		state = 2
	var key := "%d|%s" % [state, t]
	if key == _go_key:
		return
	_go_key = key
	_go.text = t
	set_go(_go, true, state == 1)


static func _fmt(x: float) -> String:
	return ("%.2f" % x) if x < 10.0 else ("%.1f" % x if x < 100.0 else "%d" % int(x))


func _on_go() -> void:
	if _running:
		if bool(_round.get("paid", false)):
			_skip()
		else:
			_cash_out()
		return
	_bet.refresh()
	var bet := _bet.value
	if bet > Game.chips() + 0.001:
		Kit.toast("Not enough chips")
		Motion.shake(_go)
		offer_chips()
		return
	var crash := _cm.roll()
	var target: float = TARGETS[_target_i]
	_round = {"crash": crash, "stake": bet, "target": target, "paid": false}
	Game.ui["crash_round"] = _round   # saved with the stake, so it can't re-roll
	if not Game.casino_stake(bet):
		Game.ui.erase("crash_round")
		Kit.toast("Over the table limit")
		Motion.shake(_go)
		return
	Kit.sound("tap")
	status.clear_win()
	if target > 0.0 and crash >= target:
		# Known now: pay at once, then show the climb.
		_hidden_win = Game.casino_pay(bet * target)
		_round["got"] = _hidden_win
		_round["paid"] = true
		_round["paid_at"] = target
		Game.save_game()
	_t = 0.0
	_running = true
	hold_taps()   # Bet becomes Cash out under the finger: a double tap only bets
	_graph.start(crash)
	refresh()


func _cash_out() -> void:
	if bool(_round.get("paid", false)):
		return
	var m := CrashMath.at(_t)
	if m >= float(_round["crash"]):
		return   # too late: it already crashed
	var got := Game.casino_pay(float(_round["stake"]) * m)
	_round["got"] = got
	_round["paid"] = true
	_round["paid_at"] = m
	Game.save_game()
	hold_taps()   # Cash out becomes Skip: a double tap doesn't skip the rest
	_graph.cashed = m
	if is_inside_tree():
		win_fx(got, float(_round["stake"]))
		refresh()


func _skip() -> void:
	## After you've been paid: jump to the end of the round.
	if not _running:
		return
	var paid_at := float(_round.get("paid_at", 0.0))
	if paid_at > 0.0 and _graph.cashed <= 0.0:
		_graph.cashed = paid_at
		var won := _hidden_win
		_hidden_win = 0.0
		status.set_chips(Game.chips())
		win_fx(won, float(_round["stake"]))
	_t = CrashMath.time_to(float(_round["crash"]))
	_finish()


func _process(delta: float) -> void:
	if not _running:
		return
	_t += delta
	var m := CrashMath.at(_t)
	var crash := float(_round["crash"])
	var paid_at := float(_round.get("paid_at", 0.0))
	if paid_at > 0.0 and _graph.cashed <= 0.0 and m >= paid_at:
		_graph.cashed = paid_at   # the auto cash-out point goes past
		var won := _hidden_win
		_hidden_win = 0.0
		status.set_chips(Game.chips())
		win_fx(won, float(_round["stake"]))
	if m >= crash:
		_finish()
		return
	_graph.now = m
	_graph.queue_redraw()
	_update_go()


func _finish() -> void:
	var crash := float(_round["crash"])
	_running = false
	hold_taps(CRASH_HOLD_MS)   # a Cash out tap that came just too late is not a new bet
	_hidden_win = 0.0
	_graph.now = crash
	_graph.crashed = true
	_graph.queue_redraw()
	if not bool(_round.get("paid", false)):
		win_fx(0.0, float(_round["stake"]))
	if results != null:
		results.add_text("%s×" % _fmt(crash), crash >= 2.0)
	Game.ui.erase("crash_round")
	Game.save_game()
	Game.flush_changes()
	refresh()


class Graph extends Control:
	## The climbing curve and the big multiplier with a line under it. The
	## last crash points sit on its top edge (CasinoGame.pin_results).
	var now := 1.0
	var crash := 0.0
	var crashed := false
	var cashed := 0.0
	var history: Array = []

	func start(c: float) -> void:
		crash = c
		now = 1.0
		crashed = false
		cashed = 0.0
		queue_redraw()

	func _draw() -> void:
		var _face := CasinoGame.draw_frame(self, Rect2(Vector2.ZERO, size), 16.0, UI.SIDE.lerp(UI.PANEL, 0.7))
		var top := maxf(2.0, now * 1.15)
		var pad := Vector2(16, 56)   # the last crash points ride along the top
		var w := size.x - pad.x * 2.0
		var h := size.y - pad.y - 20.0
		# A fine time grid behind everything, like a flight display.
		var vx := pad.x
		while vx <= pad.x + w + 0.5:
			draw_line(Vector2(vx, pad.y), Vector2(vx, pad.y + h), Color(UI.TEXT, 0.035), 1.0)
			vx += w / 8.0
		draw_line(Vector2(pad.x, pad.y + h), Vector2(pad.x + w, pad.y + h), Color(UI.TEXT, 0.18), 1.0)   # the 1x floor
		# Grid lines at round multipliers.
		var f: Font = UI.SEMI
		for gm in [1.0, 2.0, 5.0, 10.0, 25.0, 100.0, 250.0, 1000.0]:
			if gm > top:
				break
			var gy: float = pad.y + h - h * (float(gm) - 1.0) / (top - 1.0)
			draw_line(Vector2(pad.x, gy), Vector2(pad.x + w, gy), Color(UI.TEXT, 0.08), 1.0)
			draw_string(f, Vector2(pad.x + w - 56, gy - 5), "%s×" % CrashPage._fmt(gm), HORIZONTAL_ALIGNMENT_RIGHT, 56, 13, UI.SUB)
		# The curve so far.
		var tt := CrashMath.time_to(now)
		var pts := PackedVector2Array()
		var steps := 40
		for i in steps + 1:
			var s := tt * float(i) / float(steps)
			var m := CrashMath.at(s)
			pts.append(Vector2(pad.x + w * (float(i) / float(steps)), pad.y + h - h * (m - 1.0) / (top - 1.0)))
		var col: Color = UI.RED if crashed else UI.GOLD
		if pts.size() > 1:
			# A soft fill under the curve, then a glow, then the line itself.
			var fill := pts.duplicate()
			fill.append(Vector2(pts[pts.size() - 1].x, pad.y + h))
			fill.append(Vector2(pts[0].x, pad.y + h))
			draw_colored_polygon(fill, Color(col, 0.08))
			draw_polyline(pts, Color(col, 0.12), 12.0, true)
			draw_polyline(pts, Color(col, 0.25), 6.0, true)
			draw_polyline(pts, col, 3.0, true)
			# The sun rides the tip of the curve: red, with a halo while it climbs.
			var tip := pts[pts.size() - 1]
			if not crashed:
				draw_circle(tip, 16.0, Color(UI.RED, 0.12))
				draw_circle(tip, 11.0, Color(UI.RED, 0.22))
			draw_circle(tip, 7.0, UI.RED if not crashed else UI.RED.darkened(0.3))
			draw_circle(tip + Vector2(-2, -2), 2.5, Color(UI.FLASH, 0.8))
			if crashed:   # a few sparks where it fell
				for k in 6:
					var a := TAU * float(k) / 6.0 + 0.3
					draw_line(tip + Vector2(cos(a), sin(a)) * 9.0, tip + Vector2(cos(a), sin(a)) * 15.0, Color(UI.RED, 0.7), 2.0, true)
		# Where you cashed out: a gold dot on the curve and a faint gold line
		# across, so your point and the crash point read apart.
		if cashed > 0.0 and cashed <= top:
			var cy: float = pad.y + h - h * (cashed - 1.0) / (top - 1.0)
			draw_line(Vector2(pad.x, cy), Vector2(pad.x + w, cy), Color(UI.GOLD, 0.35), 1.0)
			var ct := CrashMath.time_to(cashed) / maxf(tt, 0.0001)
			draw_circle(Vector2(pad.x + w * clampf(ct, 0.0, 1.0), cy), 6.0, UI.GOLD)
		# The big number: gold while it climbs, red when it crashes.
		# Once you've cashed out, the big number is YOUR multiplier: where it would
		# have gone stays small, so there's no big number to chase.
		var big := "%s×" % CrashPage._fmt(cashed if cashed > 0.0 else now)
		var bc: Color = UI.GOLD if cashed > 0.0 else (UI.RED if crashed else (UI.GOLD if crash > 0.0 else UI.TEXT))
		var by := pad.y + h * 0.45
		var lines: Array = []   # [text, colour] under the big number
		if crashed and cashed > 0.0:
			lines = [["You cashed out", UI.GOLD], ["It crashed at %s×" % CrashPage._fmt(now), UI.TEXT]]
		elif crashed:
			lines = [["Crashed", UI.SUB]]
		elif cashed > 0.0:
			lines = [["You cashed out", UI.GOLD]]
		elif crash > 0.0:
			lines = [["Climbing", UI.SUB]]
		else:
			lines = [["Cash out before it crashes", UI.SUB]]
		if crashed:
			# The round is over: the result sits on a clean card, clear of the
			# curve and the grid behind it.
			var bw := UI.DISPLAY.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
			for ln in lines:
				bw = maxf(bw, f.get_string_size(String(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
			var cw := minf(bw + 40.0, size.x - 24.0)
			var card := Rect2(Vector2((size.x - cw) * 0.5, by - 52.0), Vector2(cw, 68.0 + 22.0 * float(lines.size())))
			draw_colored_polygon(UI.rounded_rect_poly(Rect2(card.position + Vector2(0, 3), card.size), 16.0), Color(UI.INK, 0.4))
			draw_colored_polygon(UI.rounded_rect_poly(card, 16.0), UI.SIDE.lerp(UI.PANEL, 0.7))
			draw_polyline(UI.rounded_rect_poly(card, 16.0), Color(UI.TEXT, 0.1), 1.0, true)
			draw_string(UI.DISPLAY, Vector2(0, by), big, HORIZONTAL_ALIGNMENT_CENTER, size.x, 56, bc)
			for k in lines.size():
				draw_string(f, Vector2(0, by + 30.0 + 22.0 * float(k)), String(lines[k][0]), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, lines[k][1])
			return
		draw_string(UI.DISPLAY, Vector2(0, by), big, HORIZONTAL_ALIGNMENT_CENTER, size.x, 56, bc)
		var sub := String(lines[0][0])
		# Under the big number, on a soft backing so it reads cleanly even where
		# the curve passes behind it.
		var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24.0
		var sb := Rect2(Vector2((size.x - sw) * 0.5, by + 14.0), Vector2(sw, 26.0))
		draw_colored_polygon(UI.rounded_rect_poly(sb, 13.0), Color(UI.INK, 0.72))
		draw_string(f, Vector2(sb.position.x + 12.0, sb.position.y + 18.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.GOLD if cashed > 0.0 else UI.SUB)
