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
const DESK_MAX := Vector2(1500, 1100)   # a computer: the arcade screen fills the stage

var _cm := CrashMath.new()
var _cab: Cabinet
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
	# The screen sits in its bezel (drawn once); only the curve redraws.
	_cab = Cabinet.new()
	_cab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.add_child(_cab)
	_graph = Graph.new()
	_cab.add_child(_graph)
	_cab.fit()
	pin_results(_graph)   # the last crash points ride the screen's top edge
	_bet = BetBar.new()
	_bet.key = game_id()
	dock.add_child(_bet)
	# Auto cash-out target: - and + step through the choices.
	_auto_row = HBoxContainer.new()
	_auto_row.add_theme_constant_override("separation", 8)
	dock.add_child(_auto_row)
	var al := UI.label("Auto", 15, UI.TEXT)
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


func desk_board_max() -> Vector2:
	return DESK_MAX


func rail_info_content() -> Control:
	return note("")   # a computer: the rules sit behind Rules; the rail keeps numbers


func go_word() -> String:
	return "bet, cash out"


func game_id() -> String:
	return "crash"


func details_text(_extra := "") -> String:
	return super("The crash point is set when you bet.")


func info_content() -> Control:
	return how_to(["Cash out before it crashes.", "Win your bet × the number.", "Auto: cashes out at your number."])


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
	_pays_l.text = "Win %s at %s×" % [Game.money_short(Game.casino_net(_bet.value * at)), _fmt(at)]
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
		t = "Skip"   # you're paid: no need to watch the rest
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


class Cabinet extends Control:
	## The arcade screen's housing, drawn once (and again on a resize): a
	## walnut case and a brass bezel on a computer, a thin brass rim on a
	## phone, round a dark screen with faint scan lines and a fine grid. The
	## curve (Graph) is its child, inset to the glass.

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		resized.connect(fit)

	func inset() -> float:
		## From the edge to the glass.
		if not Kit.desktop:
			return 5.0
		return clampf(minf(size.x, size.y) * 0.03, 14.0, 26.0)

	func fit() -> void:
		var k := inset()
		for c in get_children():
			if c is Control:
				(c as Control).set_anchors_preset(Control.PRESET_FULL_RECT)
				(c as Control).offset_left = k
				(c as Control).offset_top = k
				(c as Control).offset_right = -k
				(c as Control).offset_bottom = -k
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if size.x < 60.0 or size.y < 60.0:
			return   # not laid out yet (a first frame)
		var k := inset()
		var rad := 18.0 if Kit.desktop else 16.0
		if Kit.desktop:
			# The case: dark walnut with a lit top edge, then a brass bezel.
			draw_colored_polygon(UI.rounded_rect_poly(Rect2(r.position + Vector2(0, 6), r.size), rad), Color(UI.INK, 0.6))
			draw_colored_polygon(UI.rounded_rect_poly(r, rad), UI.WALNUT_DARK)
			CasinoDecor.wood_rail(self, r, rad, k * 0.55)
			CasinoDecor.brass_rect(self, r.grow(-k * 0.55), maxf(6.0, rad - k * 0.55), maxf(3.0, k * 0.22))
		else:
			draw_colored_polygon(UI.rounded_rect_poly(r, rad), UI.SIDE)
			CasinoDecor.brass_rect(self, r, rad, 3.0)
		var glass := r.grow(-k)
		var gr := maxf(4.0, rad - k * 0.7)
		draw_colored_polygon(UI.rounded_rect_poly(glass.grow(1.0), gr + 1.0), UI.INK)
		draw_colored_polygon(UI.rounded_rect_poly(glass, gr), UI.VIGNETTE)
		# A soft teal bloom in the middle of the tube, darker in the corners.
		var poly := UI.rounded_rect_poly(glass, gr)
		var uv := PackedVector2Array()
		for p in poly:
			uv.append((p - glass.position) / glass.size)
		draw_colored_polygon(poly, Color(UI.NEON_TEAL, 0.07), uv, CasinoDecor.radial_texture(1.2))
		# Scan lines and a fine grid, like an old display.
		var y := glass.position.y + 2.0
		var step := 3.0 if Kit.desktop else 4.0
		while y < glass.end.y - 2.0:
			draw_line(Vector2(glass.position.x + 3.0, y), Vector2(glass.end.x - 3.0, y), Color(UI.INK, 0.35), 1.0)
			y += step
		var cell := maxf(28.0, glass.size.x / 16.0)
		var gx := glass.position.x + cell
		while gx < glass.end.x - 4.0:
			draw_line(Vector2(gx, glass.position.y + 4.0), Vector2(gx, glass.end.y - 4.0), Color(UI.NEON_TEAL, 0.05), 1.0)
			gx += cell
		var gy := glass.end.y - cell
		while gy > glass.position.y + 4.0:
			draw_line(Vector2(glass.position.x + 4.0, gy), Vector2(glass.end.x - 4.0, gy), Color(UI.NEON_TEAL, 0.035), 1.0)
			gy -= cell
		# The glass: a faint sheen across the top left, a dark lip under the bezel.
		var sheen := Color(UI.TEXT, 0.035)
		var clear := Color(UI.TEXT, 0.0)
		draw_polygon(PackedVector2Array([glass.position + Vector2(gr, 2), glass.position + Vector2(glass.size.x * 0.42, 2),
			glass.position + Vector2(glass.size.x * 0.18, glass.size.y * 0.5), glass.position + Vector2(2, glass.size.y * 0.5)]),
			PackedColorArray([sheen, clear, clear, Color(UI.TEXT, 0.01)]))
		draw_polyline(CasinoDecor.closed(UI.rounded_rect_poly(glass, gr)), Color(UI.INK, 0.8), 2.0, true)


class Graph extends Control:
	## The climbing curve (a neon tube) and the big multiplier, on the
	## cabinet's glass. The last crash points sit on its top edge
	## (CasinoGame.pin_results). A cash-out flashes the screen gold.
	var now := 1.0
	var crash := 0.0
	var crashed := false
	var cashed := 0.0:
		set(v):
			var was := cashed
			cashed = v
			if was <= 0.0 and v > 0.0:
				_flash_now()
	var flash := 0.0:
		set(v):
			flash = v
			queue_redraw()
	var history: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true   # the flash and the glow stay on the glass

	func start(c: float) -> void:
		crash = c
		now = 1.0
		crashed = false
		cashed = 0.0
		flash = 0.0
		queue_redraw()

	func _flash_now() -> void:
		## The cash-out: a gold flash over the glass that fades (none with
		## Reduce Motion, and none while the page is closing).
		if Motion.reduced() or not is_inside_tree() or is_queued_for_deletion():
			return
		flash = 1.0
		var t := create_tween()
		t.tween_property(self, "flash", 0.0, Motion.d(0.7)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		if size.x < 40.0 or size.y < 40.0:
			return   # not laid out yet (a first frame)
		var desk := Kit.desktop
		var top := maxf(2.0, now * 1.15)
		var pad := Vector2(22, 60) if desk else Vector2(12, 52)   # the last crash points ride along the top
		var w := size.x - pad.x * 2.0
		var h := size.y - pad.y - (26.0 if desk else 16.0)
		var f: Font = UI.SEMI
		var fs := 14 if desk else 13
		draw_line(Vector2(pad.x, pad.y + h), Vector2(pad.x + w, pad.y + h), Color(UI.NEON_TEAL, 0.25), 1.0)   # the 1x floor
		# Grid lines at round multipliers.
		for gm in [1.0, 2.0, 5.0, 10.0, 25.0, 100.0, 250.0, 1000.0]:
			if gm > top:
				break
			var gy: float = pad.y + h - h * (float(gm) - 1.0) / (top - 1.0)
			if gm > 1.0:
				draw_line(Vector2(pad.x, gy), Vector2(pad.x + w, gy), Color(UI.NEON_TEAL, 0.09), 1.0)
			draw_string(f, Vector2(pad.x + w - 60, gy - 6), "%s×" % CrashPage._fmt(gm), HORIZONTAL_ALIGNMENT_RIGHT, 60, fs, Color(UI.NEON_TEAL, 0.55))
		# The curve so far: a neon tube, teal while it climbs, red once it
		# crashes, gold once you're paid.
		var tt := CrashMath.time_to(now)
		var pts := PackedVector2Array()
		var steps := 48
		for i in steps + 1:
			var s := tt * float(i) / float(steps)
			var m := CrashMath.at(s)
			pts.append(Vector2(pad.x + w * (float(i) / float(steps)), pad.y + h - h * (m - 1.0) / (top - 1.0)))
		var col: Color = UI.NEON if crashed and cashed <= 0.0 else (UI.BRASS_HI if cashed > 0.0 else UI.NEON_TEAL)
		var tube := 4.0 if desk else 3.0
		if pts.size() > 1:
			var fill := pts.duplicate()
			fill.append(Vector2(pts[pts.size() - 1].x, pad.y + h))
			fill.append(Vector2(pts[0].x, pad.y + h))
			draw_colored_polygon(fill, Color(col, 0.07))
			CasinoDecor.neon_line(self, pts, col, tube, 0.55 if crashed else 1.0)
			# The sun rides the tip of the curve: red, with a halo while it climbs.
			var tip := pts[pts.size() - 1]
			var sr := 9.0 if desk else 7.0
			if not crashed:
				draw_circle(tip, sr * 2.6, Color(UI.RED, 0.1))
				draw_circle(tip, sr * 1.6, Color(UI.RED, 0.22))
			draw_circle(tip, sr, UI.RED if not crashed else UI.RED.darkened(0.3))
			draw_circle(tip + Vector2(-sr * 0.3, -sr * 0.3), sr * 0.35, Color(UI.FLASH, 0.85))
			if crashed:   # a few sparks where it fell
				for k in 8:
					var a := TAU * float(k) / 8.0 + 0.3
					draw_line(tip + Vector2(cos(a), sin(a)) * sr * 1.3, tip + Vector2(cos(a), sin(a)) * sr * 2.3, Color(UI.NEON, 0.7), 2.0, true)
		# Where you cashed out: a gold dot on the curve and a faint gold line
		# across, so your point and the crash point read apart.
		var cash_p := Vector2.INF
		if cashed > 0.0 and cashed <= top:
			var cy: float = pad.y + h - h * (cashed - 1.0) / (top - 1.0)
			draw_line(Vector2(pad.x, cy), Vector2(pad.x + w, cy), Color(UI.BRASS_HI, 0.35), 1.0)
			var ct := CrashMath.time_to(cashed) / maxf(tt, 0.0001)
			cash_p = Vector2(pad.x + w * clampf(ct, 0.0, 1.0), cy)
			draw_circle(cash_p, 10.0, Color(UI.BRASS_HI, 0.25))
			draw_circle(cash_p, 6.0, UI.BRASS_HI)
		# The big number, in neon: teal while it climbs, red when it crashes,
		# gold once you've cashed out (then it is YOUR number: where it would
		# have gone stays small, so there's no big number to chase).
		var big := "%s×" % CrashPage._fmt(cashed if cashed > 0.0 else now)
		var bc: Color = UI.BRASS_HI if cashed > 0.0 else (UI.NEON if crashed else UI.NEON_TEAL)
		var bfs := int(clampf(h * 0.2, 72.0, 170.0)) if desk else 56
		var by := pad.y + h * 0.42 + bfs * 0.3
		var line := ""
		var lc: Color = UI.SUB
		if crashed and cashed > 0.0:
			line = "Crashed at %s×" % CrashPage._fmt(now)
		elif crashed:
			line = "Crashed"
			lc = UI.NEON_CORE
		elif cashed > 0.0:
			line = "Cashed out"
			lc = UI.BRASS_HI
		elif crash <= 0.0:
			line = "Cash out in time"
		var idle := crash <= 0.0
		CasinoDecor.neon_text(self, UI.DISPLAY, Vector2(0, by), big, bfs, bc, 0.45 if idle else 1.0, size.x)
		if line != "":
			var lfs := 18 if desk else 15
			var sw := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x + 28.0
			var sb := Rect2(Vector2((size.x - sw) * 0.5, by + (18.0 if desk else 12.0)), Vector2(sw, lfs + 14.0))
			draw_colored_polygon(UI.rounded_rect_poly(sb, sb.size.y * 0.5), Color(UI.VIGNETTE, 0.8))
			draw_string(f, Vector2(sb.position.x, sb.position.y + sb.size.y * 0.5 + lfs * 0.36), line, HORIZONTAL_ALIGNMENT_CENTER, sw, lfs, lc)
		# The cash-out flash: the glass lights gold and a ring leaves your point.
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(UI.BRASS_HI, 0.22 * flash))
			if cash_p != Vector2.INF:
				var rr := (1.0 - flash) * minf(size.x, size.y) * 0.35 + 10.0
				draw_arc(cash_p, rr, 0.0, TAU, 48, Color(UI.BRASS_GLINT, 0.8 * flash), 3.0, true)
