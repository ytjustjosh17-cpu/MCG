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
	UI.paint_outline(b, UI.TEXT, radius)


const TWO_COL_MIN := 660.0   # page content a two-column page needs (about 320 a column)


static func two_cols(min_content := TWO_COL_MIN) -> bool:
	## Two columns for a page whose cards need room: the page area is wide
	## (Kit.wide) and its content, less the side margins, fits both. A 600
	## unit area already counts as wide, but rows with long prices need more.
	return Kit.wide and Kit.page_width() - 2.0 * Kit.margin() >= min_content

