class_name Plain
extends RefCounted
## Quiet ways to show a price or a second action, so a screen keeps one
## filled shape (its main action) and everything else reads as text.


static func price(r: Row, text: String, color: Color = UI.TEXT) -> void:
	## A row's value as plain right-aligned text: semibold, no fill. The whole
	## row stays the tap target. TEXT when you can pay, SUB when you can't.
	var l := r.value_l
	l.text = text
	var key := "bold|%s" % color.to_html()
	if l.get_meta("look", "") != key:
		l.set_meta("look", key)
		l.remove_theme_stylebox_override("normal")
		l.add_theme_color_override("font_color", color)
		l.add_theme_font_override("font", UI.SEMI)
		l.add_theme_font_size_override("font_size", 15)


static func outline(b: Button, radius := 24) -> void:
	## A second action as a 1 px outline with no fill, beside a filled main one.
	var looks := {
		"normal": Color(0, 0, 0, 0),
		"hover": Color(0, 0, 0, 0),
		"pressed": Color(UI.TEXT, 0.06),
		"disabled": Color(0, 0, 0, 0),
	}
	for k in looks.keys():
		var s := UI.box(looks[k], radius, 16)
		s.border_color = UI.DIM
		s.set_border_width_all(1)
		b.add_theme_stylebox_override(k, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(k, UI.TEXT)
