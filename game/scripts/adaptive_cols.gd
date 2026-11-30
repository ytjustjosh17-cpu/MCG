class_name AdaptiveCols
extends GridContainer
## Cards or rows laid out in as many columns as the screen fits (Kit.cols),
## up to `max_cols`. Re-flows by itself when the phone turns, folds or the
## window resizes, so a page never asks what device it is on.
##   var g := AdaptiveCols.new(2)   # one column on phones, two when wide
##   g.add_child(card_a); g.add_child(card_b)

var max_cols := 2


func _init(most := 2) -> void:
	max_cols = most
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("h_separation", int(Kit.gap()))
	add_theme_constant_override("v_separation", int(Kit.gap()))
	_reflow(false)
	# Children added at any time fill their cell, not only those there at a reflow.
	child_entered_tree.connect(func(n: Node):
		if n is Control and n.get_parent() == self:
			(n as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL)


func _ready() -> void:
	Kit.layout_changed.connect(_reflow)


func _reflow(_land: bool) -> void:
	columns = clampi(Kit.cols, 1, max_cols)
	add_theme_constant_override("h_separation", int(Kit.gap()))
	add_theme_constant_override("v_separation", int(Kit.gap()))
	for c in get_children():
		if c is Control:
			(c as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
