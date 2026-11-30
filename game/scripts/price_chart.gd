class_name PriceChart
extends Control
## Pale line of a price history with one lit point at the end.
## `range_name` is "1H", "1D" or "1W". Press and drag to read a price.

signal scrub(price: float, index: int, count: int)

var sym := ""
var range_name := "1H"
var interactive := false
var line_col := UI.TEXT
var avg_price := 0.0   # your average buy price; 0 = none owned, no line
var show_range := false   # faint high and low prices at the right
var _touch := -1.0
var _start := Vector2(-1, -1)
var _pts := PackedVector2Array()
var _vals: Array = []


func _init(s := "", r := "1H", touch := false) -> void:
	sym = s
	range_name = r
	interactive = touch
	mouse_filter = Control.MOUSE_FILTER_PASS if touch else Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	if touch and Kit.desktop:
		# A computer: the mouse reads a price just by moving over the chart.
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		mouse_exited.connect(func():
			if _touch >= 0.0:
				_touch = -1.0
				scrub.emit(-1.0, -1, 0)
				queue_redraw())


func set_range(r: String) -> void:
	range_name = r
	_touch = -1.0
	_start = Vector2(-1, -1)
	queue_redraw()


func values() -> Array:
	var h: Array = Game.series(sym, range_name).filter(func(v): return float(v) > 0.0)   # a missing (0) sample would draw a spike from the floor
	if range_name == "1H" and h.size() > 61:
		h = h.slice(h.size() - 61)
	if Game.price(sym) > 0.0:
		h.append(Game.price(sym))
	return h


func _gui_input(e: InputEvent) -> void:
	## Press and drag sideways to read old prices. A mostly-up/down drag is
	## left to the page so it still scrolls (10 px before deciding).
	if not interactive:
		return
	if Kit.desktop:
		if e is InputEventMouseMotion:
			_touch = clampf(e.position.x, 0.0, size.x)
			_emit_scrub()
			queue_redraw()
		return
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_LEFT:
			return
		if e.pressed:
			_start = e.position
			_touch = -1.0
		else:
			_start = Vector2(-1, -1)
			if _touch >= 0.0:
				_touch = -1.0
				scrub.emit(-1.0, -1, 0)
				queue_redraw()
	elif (e is InputEventScreenDrag or e is InputEventMouseMotion) and _start.x >= 0.0:
		if _touch < 0.0:
			var d: Vector2 = e.position - _start
			if d.length() < 10.0:
				return
			if absf(d.x) < absf(d.y):
				_start = Vector2(-1, -1)  # vertical: let the page scroll
				return
			Kit.haptic("selection")
		_touch = clampf(e.position.x, 0.0, size.x)
		accept_event()
		_emit_scrub()
		queue_redraw()


func _emit_scrub() -> void:
	var h := values()
	if h.size() < 2 or size.x < 20.0:
		return
	var i := clampi(int(round(_touch / (size.x - 12.0) * float(h.size() - 1))), 0, h.size() - 1)
	scrub.emit(float(h[i]), i, h.size())


func _draw() -> void:
	_vals = values()
	var h := _vals
	if h.size() < 2 or size.x < 20.0 or size.y < 20.0:
		return
	var lo: float = h.min()
	var hi: float = h.max()
	if hi - lo <= hi * 1e-6:
		hi = lo * 1.001 + 1e-9
	_pts = PackedVector2Array()
	var w := size.x - 12.0
	var pad := 20.0 if show_range else 8.0   # room for the high and low text
	for i in range(h.size()):
		var y := size.y - pad - (float(h[i]) - lo) / (hi - lo) * (size.y - pad * 2.0)
		_pts.append(Vector2(w * i / float(h.size() - 1), y))
	var pts := _pts
	if Kit.desktop and interactive:
		# Faint guides at a quarter, half and three quarters of the range.
		for k in [0.25, 0.5, 0.75]:
			var gy: float = pad + (size.y - pad * 2.0) * float(k)
			draw_line(Vector2(0, gy), Vector2(size.x, gy), Color(UI.DESK_LINE, 0.8), 1.0)
	var area := PackedVector2Array(pts)
	area.append(Vector2(pts[pts.size() - 1].x, size.y))
	area.append(Vector2(0, size.y))
	var cols := PackedColorArray()
	for p in area:
		cols.append(Color(line_col, 0.18 * (1.0 - clampf(p.y / size.y, 0.0, 1.0))))
	draw_polygon(area, cols)
	draw_polyline(pts, line_col, 2.0, true)
	var font: Font = UI.REG
	var fs := 13   # the smallest text size anywhere in the game
	if avg_price > 0.0 and avg_price >= lo and avg_price <= hi:
		var ay := size.y - pad - (avg_price - lo) / (hi - lo) * (size.y - pad * 2.0)
		# The one reference line: your average buy, labelled with its price.
		draw_dashed_line(Vector2(0, ay), Vector2(size.x, ay), Color(UI.SUB, 0.7), 1.0, 2.0)
		var at := "avg " + AssetDetail.price_text(avg_price)
		var aw := font.get_string_size(at, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_rect(Rect2(0, ay - 9.0, aw + 8.0, 18.0), UI.BG)
		draw_string(font, Vector2(4.0, ay + 5.0), at, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.SUB)
	if show_range:
		var faint := Plain.sub_col() if Kit.desktop else Color(UI.SUB, 0.75)   # the high and low: quieter than the avg line (a computer: readable at a distance)
		var tw := 120.0
		var x0 := size.x - 24.0 - tw
		draw_string(font, Vector2(x0, float(fs) + 1.0), AssetDetail.price_text(hi), HORIZONTAL_ALIGNMENT_RIGHT, tw, fs, faint)
		draw_string(font, Vector2(x0, size.y - 2.0), AssetDetail.price_text(lo), HORIZONTAL_ALIGNMENT_RIGHT, tw, fs, faint)
	if _touch >= 0.0:
		var i := clampi(int(round(_touch / w * float(h.size() - 1))), 0, h.size() - 1)
		var p := pts[i]
		draw_line(Vector2(p.x, 0), Vector2(p.x, size.y), UI.SUB, 1.0)
		draw_circle(p, 5.0, line_col)
		if Kit.desktop:
			_draw_tag(p, float(h[i]), h.size() - 1 - i, font, fs)
	else:
		# The latest price: a dot coloured by the move over this range (up or
		# down), with a dark ring. The line itself stays one neutral colour.
		draw_circle(pts[pts.size() - 1], 6.0, UI.BG)
		draw_circle(pts[pts.size() - 1], 4.0, UI.change_color(float(h[h.size() - 1]) - float(h[0])))


const STEP_MIN := {"1H": 1, "1D": 15, "1W": 60}   # minutes between points


func _draw_tag(p: Vector2, v: float, steps: int, font: Font, fs: int) -> void:
	## Desktop hover: the price and how long ago, in a small card by the line.
	draw_dashed_line(Vector2(0, p.y), Vector2(size.x, p.y), Color(UI.SUB, 0.5), 1.0, 3.0)
	var t := AssetDetail.price_text(v) + "  ·  " + ("now" if steps == 0 else Plain.dur(float(steps * int(STEP_MIN.get(range_name, 1)) * 60)) + " ago")
	var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16.0
	var x := p.x + 10.0 if p.x + 10.0 + tw < size.x else p.x - 10.0 - tw
	var y := clampf(p.y - 32.0, 0.0, size.y - 24.0)
	var r := Rect2(x, y, tw, 24.0)
	draw_rect(r, UI.PANEL)
	draw_rect(r, UI.DESK_LINE, false, 1.0)
	draw_string(font, Vector2(x + 8.0, y + 16.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.TEXT)


static func change_pct(s: String, back := 60) -> float:
	return Game.change_pct(s, back)


class Spark extends Control:
	## A computer's market tables: a share's or coin's last 7 days as one thin
	## line (the hourly history the game already keeps, Game.series "1W"), a
	## dot at the end coloured by the week's move. No fill, no text: the row
	## carries the numbers. Redraws only when the price or the history moves.
	var sym := ""
	var _sig := ""

	func _init(s: String) -> void:
		sym = s
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(72, 22)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		resized.connect(queue_redraw)

	static func week(s: String) -> Array:
		var h: Array = Game.series(s, "1W").filter(func(v): return float(v) > 0.0)
		if Game.price(s) > 0.0:
			h.append(Game.price(s))
		return h

	static func week_change(s: String) -> float:
		## The move over those 7 days, in %, for sorting the column.
		var h := week(s)
		if h.size() < 2:
			return 0.0
		return (float(h[h.size() - 1]) / maxf(float(h[0]), 1e-12) - 1.0) * 100.0

	func poke() -> void:
		var sig := "%d:%s" % [Game.series(sym, "1W").size(), str(Game.price(sym))]
		if sig != _sig:
			_sig = sig
			queue_redraw()

	func _draw() -> void:
		var h := week(sym)
		if h.size() < 2 or size.x < 24.0:
			return
		var lo: float = h.min()
		var hi: float = h.max()
		if hi - lo <= hi * 1e-6:
			hi = lo * 1.001 + 1e-12
		var w := size.x - 8.0   # room for the end dot
		var pts := PackedVector2Array()
		for i in h.size():
			var y := size.y - 3.0 - (float(h[i]) - lo) / (hi - lo) * (size.y - 6.0)
			pts.append(Vector2(w * i / float(h.size() - 1), y))
		draw_polyline(pts, UI.sub(), 1.5, true)
		draw_circle(pts[pts.size() - 1], 2.5, UI.change_color(float(h[h.size() - 1]) - float(h[0])))
