class_name CompanyBadge
extends Control
## A small medal for how far a company has grown: bronze from stage 4,
## silver from stage 7, gold at stage 10. Nothing below stage 4. Drawn, so it
## stays sharp at any size; colours come from the UI tokens.

const STAGES := [4, 7, 10]   # stage each tier starts at
const NAMES := ["Bronze", "Silver", "Gold"]

var tier := -1


func _init(side := 20.0) -> void:
	custom_minimum_size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func tier_for(stage: int) -> int:
	## -1 (none), 0 bronze, 1 silver, 2 gold.
	var t := -1
	for i in range(STAGES.size()):
		if stage >= int(STAGES[i]):
			t = i
	return t


static func tier_color(t: int) -> Color:
	match t:
		0:
			return UI.GOLD.lerp(UI.DOWN, 0.7).darkened(0.3)   # bronze: browner than gold
		1:
			return UI.TEXT                                       # silver
		2:
			return UI.GOLD
	return UI.DIM


func set_stage(stage: int) -> void:
	var t := tier_for(stage)
	visible = t >= 0
	if t != tier:
		tier = t
		tooltip_text = (NAMES[t] + " company") if t >= 0 else ""
		queue_redraw()


func _draw() -> void:
	if tier < 0:
		return
	var w := minf(size.x, size.y)
	var c := size * 0.5
	var r := w * 0.5
	var col := tier_color(tier)
	# Dark disc so it reads on any picture, a coloured ring, then a star.
	draw_circle(c, r, UI.INK)
	draw_arc(c, r - 1.6, 0.0, TAU, 32, col, 2.0, true)
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI / 2.0 + TAU * float(k) / 10.0
		var rr := r * (0.56 if k % 2 == 0 else 0.24)
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)
	if tier == 2:
		draw_arc(c, r * 0.78, -PI * 0.9, -PI * 0.55, 8, Color(UI.TEXT, 0.6), 1.2, true)   # a glint on gold
