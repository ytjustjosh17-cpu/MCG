class_name TwoCol
extends BoxContainer
## Two columns side by side when the page area is wide (Kit.wide), one under
## the other when it is not. Pages put content into `left` and `right`; a
## turn, fold or resize only flips the direction, so nothing is rebuilt and
## nothing loses its state.

var left: VBoxContainer
var right: VBoxContainer


func _init(left_ratio := 1.0, right_ratio := 1.0, gap := 12) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", gap)
	left = VBoxContainer.new()
	right = VBoxContainer.new()
	for c in [left, right]:
		c.add_theme_constant_override("separation", gap)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		add_child(c)
	left.size_flags_stretch_ratio = left_ratio
	right.size_flags_stretch_ratio = right_ratio
	_flip(false)


func _ready() -> void:
	Kit.layout_changed.connect(_flip)


func _flip(_land: bool) -> void:
	var side := Kit.wide
	vertical = not side
	# One column: both halves stretch to the full width.
	add_theme_constant_override("separation", 20 if side else int(left.get_theme_constant("separation")))
