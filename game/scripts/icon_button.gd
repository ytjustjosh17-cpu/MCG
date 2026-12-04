class_name IconButton
extends Button
## A bare icon button: just the glyph, no disc behind it. Readiness is a short
## bar under the glyph that fills as the action gets closer (red only on the
## one action worth taking now), and an optional red dot says something waits.
## Given a title it becomes a wide tile: the glyph on the left, the title
## (13 px) and a value (15 px semibold) to its right. The whole tile taps.

const GLYPH := 24.0      # icon size, the same everywhere
const BAR_W := 24.0      # the readiness bar is as wide as the glyph
const BAR_H := 3.0

var ring := -1.0          # 0..1 fills the readiness bar, -1 hides it
var ring_color := UI.TEXT # RED only for the one action worth taking now
var dot := false
var diameter := 64.0      # the glyph's square hit area on the left of a tile
var _icon: Icon
var _title: Label
var _value: Label


func _init(kind := "bolt", d := 64.0, title := "") -> void:
	diameter = d
	focus_mode = Control.FOCUS_NONE
	flat = true
	for st in ["normal", "hover", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	# Pressed: a soft wash over the whole hit area (the glyph has no disc).
	add_theme_stylebox_override("pressed", UI.box(Color(UI.RAISED, 0.6), 14))
	custom_minimum_size = Vector2(d, d)
	size = custom_minimum_size
	_icon = Icon.new(kind, UI.TEXT, GLYPH)
	add_child(_icon)
	if title != "":
		_title = UI.label(title, UI.FS_CAPTION, UI.SUB)
		_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_title)
		_value = UI.label("", UI.FS_SECONDARY, UI.TEXT, true)
		_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_value)
	resized.connect(_layout)
	_layout()
	Kit.press_fx(self)


func _glyph_center() -> Vector2:
	var cx := diameter / 2.0 if _title else size.x / 2.0
	# Lift the glyph a little when a bar shows, so the pair sits centred.
	return Vector2(cx, size.y / 2.0 - (3.0 if ring >= 0.0 else 0.0))


func _layout() -> void:
	var c := _glyph_center()
	_icon.position = c - _icon.size / 2.0
	if _title:
		var x := diameter + 6.0
		var cy := size.y / 2.0
		_title.position = Vector2(x, cy - 20.0)
		_title.size = Vector2(size.x - x, 18)
		_value.position = Vector2(x, cy - 2.0)
		_value.size = Vector2(size.x - x, 20)
	pivot_offset = Vector2(c.x, size.y / 2.0)


var _last_state: Array = []


func set_state(c: Color, r := -1.0, d := false, value := "", rc: Color = UI.TEXT) -> void:
	# Called several times a second: only redraw and restyle when something
	# changed (a bar moving by under a tenth of a percent doesn't count).
	var key := [c, snappedf(r, 0.001), d, value, rc]
	if key == _last_state:
		return
	var restyle: bool = _last_state.is_empty() or _last_state[0] != c
	var moved: bool = _last_state.is_empty() or (float(_last_state[1]) >= 0.0) != (r >= 0.0)
	_last_state = key
	ring = r
	ring_color = rc
	dot = d
	if restyle:
		_icon.set_style(c, rc == UI.RED and r >= 1.0)   # the ready action's glyph goes solid
	elif _icon.filled != (rc == UI.RED and r >= 1.0):
		_icon.set_style(c, rc == UI.RED and r >= 1.0)
	if moved:
		_layout()
	if _value:
		if _value.text != value:
			_value.text = value
		if restyle:
			_value.add_theme_color_override("font_color", UI.TEXT if c != UI.SUB else UI.SUB)
	queue_redraw()


func set_title(t: String) -> void:
	## Tiles only: the 13 px line above the value.
	if _title and _title.text != t:
		_title.text = t


func _draw() -> void:
	var c := _glyph_center()
	if ring >= 0.0:
		var y := c.y + GLYPH / 2.0 + 5.0
		var x := c.x - BAR_W / 2.0
		draw_rect(Rect2(x, y, BAR_W, BAR_H), UI.TRACK)
		if ring > 0.0:
			draw_rect(Rect2(x, y, BAR_W * clampf(ring, 0.0, 1.0), BAR_H), ring_color)
	if dot:
		draw_circle(c + Vector2(GLYPH * 0.5 + 2.0, -GLYPH * 0.5 + 1.0), 4.0, UI.RED)
