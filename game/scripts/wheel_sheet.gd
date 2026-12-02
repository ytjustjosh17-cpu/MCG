class_name WheelSheet
extends BoxContainer
## The free daily wheel: eight segments from Data.WHEEL. The prize is worked
## out and paid by Game.spin_wheel() first; the wheel then spins to it.

var _view: WheelView
var _btn: Button
var _prize: Label


static func open() -> void:
	Kit.sheet("Daily wheel", "", [{"text": "Close", "style": "plain"}], true, WheelSheet.new())


var _right: VBoxContainer
var _cap: Label


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_view = WheelView.new()
	add_child(_view)
	# Prize and button together, so a short screen can put them beside the wheel.
	_right = VBoxContainer.new()
	_right.add_theme_constant_override("separation", 12)
	_right.alignment = BoxContainer.ALIGNMENT_CENTER
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_right)
	_prize = UI.display("", 32)
	_prize.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prize.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right.add_child(_prize)
	# What the slices mean, in plain words (5 m and 3 h read as jargon).
	var cap := UI.label("Win that much income.\n5m = 5 minutes. Dot = chips.", 13, UI.SUB)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap = cap
	_right.add_child(cap)
	_btn = UI.pill("", UI.TEXT, UI.INK, 17, 24)
	_btn.custom_minimum_size = Vector2(0, 52)
	if Kit.desktop:
		# A computer: a desktop-sized button; Space or Enter spins.
		_btn.custom_minimum_size = Vector2(0, Kit.primary_h())
		_btn.add_theme_font_size_override("font_size", Kit.fs_body())
		_btn.tooltip_text = "Space or Enter"
	_btn.pressed.connect(_spin)
	Kit.press_fx(_btn)
	_right.add_child(_btn)
	_layout()
	Kit.layout_changed.connect(func(_l: bool): _layout())
	get_viewport().size_changed.connect(_layout)   # a window resize within one size class
	_show()


func _layout() -> void:
	## Tall screens: wheel, prize, button down the card (about 560 high with
	## the sheet's title and Close). Shorter ones (a phone or a small tablet on
	## its side): the wheel on the left, prize and button beside it. Height
	## decides, not width: a tablet held upright keeps the tall card.
	var short := Kit.screen().y < 620.0
	vertical = not short
	_view.custom_minimum_size = Vector2(190, 190) if short else Vector2(0, 260)
	if Kit.desktop and Kit.screen().y >= 900.0:
		_view.custom_minimum_size = Vector2(0, 360)   # a computer: a bigger wheel on a tall window
	# Beside the wheel the caption takes the room there (a fixed 240 ran off the card).
	_cap.custom_minimum_size.x = 0.0 if short else 240.0


func _show() -> void:
	var ready := Game.wheel_ready()
	_btn.text = "Spin · free" if ready else "Next spin tomorrow"
	Page.set_enabled(_btn, ready)
	if Kit.desktop and ready:
		UI.paint(_btn, UI.TEXT, UI.INK, 8)
	elif Kit.desktop:
		UI.paint_off(_btn, 8)
	if _prize.text == "":
		_prize.text = "One free spin a day" if ready else "Come back tomorrow"
		_prize.add_theme_font_size_override("font_size", 17)   # a quiet line, not a second title


func _input(e: InputEvent) -> void:
	## A computer: Space or Enter spins while this is the top pop-up (Enter
	## would otherwise go to its Close).
	if not Kit.desktop or not is_visible_in_tree():
		return
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo or not k.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		return
	if not Game.wheel_ready() or _btn.text == "Spinning...":
		return
	get_viewport().set_input_as_handled()
	_spin()


func _spin() -> void:
	var res := Game.spin_wheel()   # paid and saved before the wheel turns
	if res.is_empty():
		Motion.shake(_btn)
		return
	Kit.haptic("medium")
	Kit.sound("tap")
	Page.set_enabled(_btn, false)
	if Kit.desktop:
		UI.paint_off(_btn, 8)
	_btn.text = "Spinning..."
	var seg := int(res["index"])
	var n := Data.WHEEL.size()
	# Land with the chosen segment under the pointer at the top.
	var target := TAU * 5.0 - (TAU * (float(seg) + 0.5) / float(n))
	Kit.sound("wheel_spin")
	var t := create_tween()
	t.tween_property(_view, "angle", target, Motion.d(3.2)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		_view.win(seg)
		var what := "chips" if String(res["kind"]) == "chips" else "cash"
		_prize.add_theme_font_size_override("font_size", 32)
		_prize.text = "+%s %s" % [Game.money_short(float(res["amount"])), what]
		Kit.haptic("success")
		Kit.sound("fanfare")
		_show())


class WheelView extends Control:
	## A carnival wheel: a brass rim of chase bulbs, slices in cream and
	## felt green with the top prize in gold, brass pegs between the slices
	## and a brass pointer that clicks against them. A win flashes the bulbs
	## and lights the slice. Reduce Motion: the bulbs stay lit and still.
	const KICK_MS := 140.0   # how long the pointer takes to fall back after a peg
	var angle := 0.0:
		set(v):
			angle = v
			var idx := int(floor(v / (TAU / float(Data.WHEEL.size()))))
			if idx != _peg_i:
				_peg_i = idx
				var ms := Time.get_ticks_msec()
				if ms - _tick_ms >= 40:   # never a buzz of ticks at full speed
					Kit.sound("ball_tick")
				_tick_ms = ms
			queue_redraw()
	var _peg_i := 0
	var _tick_ms := -100000
	var _phase := 0
	var _flash_left := 0.0
	var _win_seg := -1
	var _timer: Timer

	func _ready() -> void:
		_timer = Timer.new()
		_timer.wait_time = 1.0 / 12.0
		_timer.timeout.connect(_tick)
		add_child(_timer)
		visibility_changed.connect(_run)
		_run()

	func _run() -> void:
		if _timer == null:
			return
		if is_visible_in_tree() and (not Motion.reduced() or _flash_left > 0.0):
			_timer.start()
		else:
			_timer.stop()
		queue_redraw()

	func _tick() -> void:
		if _flash_left > 0.0:
			_flash_left -= _timer.wait_time
			if _flash_left <= 0.0:
				_run()
		_phase += 1
		queue_redraw()

	func win(seg: int) -> void:
		## The prize slice lights up and the bulbs flash for a moment.
		_win_seg = seg
		_flash_left = 1.8
		_run()

	func _slice_col(i: int) -> Array:
		## [face, label] for slice i: the top prize gold, the rest cream and
		## felt green in turn, like a fairground wheel.
		var seg: Array = Data.WHEEL[i]
		if float(seg[1]) >= 180.0:
			return [UI.BRASS_HI, UI.INK]
		return [UI.IVORY, UI.INK] if i % 2 == 0 else [UI.FELT, UI.IVORY]

	func _draw() -> void:
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.41   # leaves room for the bulb rim and the pointer
		var n := Data.WHEEL.size()
		var f: Font = UI.SEMI
		var flashing := _flash_left > 0.0
		var blink := flashing and (_phase / 2) % 2 == 0
		# The rim: a brass ring set with bulbs that chase round.
		draw_circle(c + Vector2(0, 5), rad + 14.0, Color(UI.INK, 0.5))
		CasinoDecor.brass_ring(self, c, rad, rad + 14.0)
		draw_circle(c, rad + 1.0, UI.WALNUT_DARK)
		var bulbs := n * 3
		var br := clampf(rad * 0.022, 2.2, 3.6)
		for k in bulbs:
			var ba := TAU * float(k) / float(bulbs) - PI / 2.0
			var bp := c + Vector2(cos(ba), sin(ba)) * (rad + 7.0)
			var lit := Motion.reduced() or (k + _phase) % 3 == 0
			if flashing:
				lit = blink
			if lit:
				draw_circle(bp, br * 2.4, Color(UI.BULB_ON, 0.2))
				draw_circle(bp, br, UI.BULB_ON)
				draw_circle(bp + Vector2(-br * 0.3, -br * 0.3), br * 0.4, Color(UI.BRASS_GLINT, 0.9))
			else:
				draw_circle(bp, br, UI.BULB_OFF)
		for i in n:
			var a0 := angle + TAU * float(i) / float(n) - PI / 2.0
			var a1 := angle + TAU * float(i + 1) / float(n) - PI / 2.0
			var pts := PackedVector2Array([c])
			for k in 13:
				var a := lerpf(a0, a1, float(k) / 12.0)
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			var seg: Array = Data.WHEEL[i]
			var chips := String(seg[0]) == "chips"
			var cols := _slice_col(i)
			var col: Color = cols[0]
			draw_colored_polygon(pts, col)
			# Shade towards the hub and a light edge along the outer rim: a bevel.
			var inner := PackedVector2Array([c])
			for k in 13:
				var a := lerpf(a0, a1, float(k) / 12.0)
				inner.append(c + Vector2(cos(a), sin(a)) * rad * 0.45)
			draw_colored_polygon(inner, Color(UI.INK, 0.14))
			if i == _win_seg and flashing:
				draw_colored_polygon(pts, Color(UI.BULB_ON, 0.45 if blink else 0.2))
			draw_line(c, c + Vector2(cos(a0), sin(a0)) * rad, UI.BRASS_LO, 2.0, true)
			# Label: minutes of income, and a dot for chip prizes.
			var mid := (a0 + a1) * 0.5
			var small := rad < 110.0
			var lp := c + Vector2(cos(mid), sin(mid)) * rad * (0.7 if small else 0.66)
			var mins := int(seg[1])
			# "20m", no space: two side by side touched on the small sideways wheel.
			var txt := ("%dh" % (mins / 60)) if mins >= 60 else ("%dm" % mins)
			var fs := 15 if rad >= 110.0 else 13   # the small sideways wheel: labels mustn't touch
			if Kit.desktop and rad >= 150.0:
				fs = 18
			var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var shift := -6.0 if chips else 0.0
			draw_string(f, lp + Vector2(-30 + shift, fs * 0.33), txt, HORIZONTAL_ALIGNMENT_CENTER, 60.0, fs, cols[1])
			if chips:
				draw_circle(lp + Vector2(shift + tw * 0.5 + 8.0, 0.0), 4.0, UI.BRASS if col != UI.FELT else UI.BRASS_HI)
		# Brass pegs on the rim between the slices: the pointer clicks on them.
		for i in n:
			var a := angle + TAU * float(i) / float(n) - PI / 2.0
			var pp := c + Vector2(cos(a), sin(a)) * (rad - 4.0)
			draw_circle(pp + Vector2(0.8, 1.2), 3.4, Color(UI.INK, 0.5))
			draw_circle(pp, 3.2, UI.BRASS)
			draw_circle(pp + Vector2(-1, -1), 1.2, UI.BRASS_GLINT)
		# A soft sheen across the top left of the face.
		draw_arc(c, rad * 0.8, PI * 1.08, PI * 1.45, 24, Color(UI.TEXT, 0.07), rad * 0.3, true)
		# The hub: a brass boss in a ring.
		CasinoDecor.brass_ring(self, c, rad * 0.12, rad * 0.2)
		CasinoGame.draw_ball(self, c, rad * 0.13, UI.BRASS_HI)
		# The pointer at the top: a brass flap on a pin that a peg knocks
		# aside and that falls back.
		var since := float(Time.get_ticks_msec() - _tick_ms)
		var kick := 0.0
		if since < KICK_MS and not Motion.reduced():
			kick = -0.32 * (1.0 - since / KICK_MS)
		var pin := c + Vector2(0, -rad - 16.0)
		draw_set_transform(pin, kick)
		var tri := PackedVector2Array([Vector2(-12, 0), Vector2(12, 0), Vector2(0, 30)])
		var sh := PackedVector2Array()
		for q in tri:
			sh.append(q + Vector2(2, 3))
		draw_colored_polygon(sh, Color(UI.INK, 0.5))
		draw_polygon(tri, PackedColorArray([UI.BRASS_HI, UI.BRASS_LO, UI.BRASS]))
		draw_line(Vector2(-12, 0), Vector2(0, 30), Color(UI.BRASS_GLINT, 0.6), 1.2, true)
		draw_set_transform(Vector2.ZERO, 0.0)
		CasinoGame.draw_ball(self, pin, 6.5, UI.BRASS_HI)
		if since < KICK_MS:
			queue_redraw.call_deferred()   # let the flap fall back
