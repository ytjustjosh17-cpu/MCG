class_name Mark
extends Control
## A bare tick drawn as two strokes: no disc, no tile. Used for "done" on the
## celebration card and for the chosen line in a pick list.

var color := UI.TEXT
var weight := 2.5


func _init(side := 20.0, c: Color = UI.TEXT, w := 2.5) -> void:
	color = c
	weight = w
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	var pts := PackedVector2Array([o + Vector2(0.14, 0.54) * s, o + Vector2(0.40, 0.78) * s, o + Vector2(0.88, 0.24) * s])
	draw_polyline(pts, color, weight, true)
