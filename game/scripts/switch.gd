class_name Switch
extends Button
## An on/off switch (51 x 31 track, 48 px tall tap area) for settings that
## are simply on or off. Emits `toggled_on(on)`.
## Drawn anti-aliased (a StyleBoxFlat pill and a smooth disc), so its edges
## stay clean at every UI scale on a computer and every phone density.

signal toggled_on(on: bool)
var on := false
var _t := 0.0   # knob position 0..1, animated
var _track := StyleBoxFlat.new()


func _init(start := false) -> void:
	on = start
	_t = 1.0 if on else 0.0
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(64, 48)
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	_track.set_corner_radius_all(16)
	_track.corner_detail = 16
	_track.anti_aliasing = true
	_track.anti_aliasing_size = 0.75
	pressed.connect(func():
		set_on(not on)
		Kit.haptic("selection")
		toggled_on.emit(on))


func set_on(v: bool) -> void:
	on = v
	var tw := create_tween()
	tw.tween_method(func(x: float):
		_t = x
		queue_redraw(), _t, 1.0 if on else 0.0, Motion.d(0.18))


func _draw() -> void:
	var tr := Rect2(Vector2(size.x - 51.0, (size.y - 31.0) * 0.5), Vector2(51, 31))
	_track.bg_color = UI.TRACK.lerp(UI.TEXT, _t)
	draw_style_box(_track, tr)
	var cx := lerpf(tr.position.x + 15.5, tr.end.x - 15.5, _t)
	draw_circle(Vector2(cx, tr.get_center().y), 13.0, UI.INK if _t > 0.5 else UI.SUB, true, -1.0, true)


func is_smooth() -> bool:
	## For desktop_test: the track and the knob are drawn anti-aliased.
	return _track.anti_aliasing and _track.corner_detail >= 12
