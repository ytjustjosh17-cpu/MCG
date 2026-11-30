class_name StartBusinessPage
extends Page
## Pick a kind of company to open. Names are picked for you (no keyboard needed).

var _cash: Label
var _grid: GridContainer        # can open now
var _grid_lock: GridContainer   # not yet
var _can_head: Label
var _lock_head: Label
var _owned_row: Row
var _owned_list: Label
var _owned_open := false
var _tiles := {}
var _name_index := {}


func _init() -> void:
	super("New company", true)


func build() -> void:
	# Cash is in the pill at the top; this line only shows when nothing is left.
	_cash = UI.label("You own every kind of company.", 15, UI.SUB)
	body.add_child(_cash)
	body.resized.connect(_fit_cols)
	# Two groups with a heading each: what you can open now, then the rest.
	_can_head = UI.label("Can open", 17, UI.TEXT, true)
	body.add_child(_can_head)
	_grid = _new_grid()
	_lock_head = UI.label("Not yet", 17, UI.TEXT, true)
	body.add_child(_lock_head)
	_grid_lock = _new_grid()
	for b in Game.businesses():
		var id: String = b["id"]
		var t := Button.new()
		t.focus_mode = Control.FOCUS_NONE
		t.custom_minimum_size = Vector2(0, 132)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sc := Art.Scene.new(b["kind"], 8.0)
		sc.seed_id = String(b["id"])
		sc.muted = true
		sc.position = Vector2(8, 8)
		t.add_child(sc)
		# Not affordable yet: a lock on the picture (the art itself stays clear).
		var lk := PanelContainer.new()
		lk.add_theme_stylebox_override("panel", UI.box(Color(UI.INK, 0.7), 12, 6, 6))
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lk.add_child(Icon.new("lock", UI.TEXT, 16.0))
		t.add_child(lk)
		var n := UI.label(b["name"], 17, UI.TEXT, true)
		var c := UI.label(Game.money_short(float(b["cost"])), 13, UI.SUB)
		t.add_child(n)
		t.add_child(c)
		t.resized.connect(func():
			sc.size = Vector2(t.size.x - 16, 62)
			lk.position = Vector2(t.size.x - 44, 14)
			n.position = Vector2(12, 78)
			c.position = Vector2(12, 102))
		t.pressed.connect(func(): _pick(id))
		Kit.press_fx(t)
		_grid_lock.add_child(t)
		_tiles[id] = [t, n, c, sc, lk]
		_name_index[id] = 0
	# Owned kinds fold into one line, so the grid only shows what's left to open.
	var oc := card()
	_owned_row = Row.new("check", "", false)
	_owned_row.pressed.connect(func():
		Kit.tick()
		_owned_open = not _owned_open
		refresh())
	oc.add_child(_owned_row)
	var om := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		om.add_theme_constant_override("margin_" + side, 16)
	oc.add_child(om)
	_owned_list = UI.label("", 13, UI.SUB)
	_owned_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	om.add_child(_owned_list)


func refresh() -> void:
	if _cash == null:
		return
	# Affordable first, then the rest by price, owned ones last.
	var order: Array = Game.businesses().duplicate()
	order.sort_custom(func(a, b):
		var ka := _rank(a)
		var kb := _rank(b)
		return ka < kb if ka != kb else float(a["cost"]) < float(b["cost"]))
	var n_can := 0
	var n_lock := 0
	for i in range(order.size()):
		var tid: String = order[i]["id"]
		var tile: Button = _tiles[tid][0]
		var want: GridContainer = _grid if Game.cash >= float(order[i]["cost"]) else _grid_lock
		if tile.get_parent() != want:
			tile.get_parent().remove_child(tile)
			want.add_child(tile)
		want.move_child(tile, -1)
		if not Game.owns(tid):
			if want == _grid:
				n_can += 1
			else:
				n_lock += 1
	_can_head.visible = n_can > 0
	_grid.visible = n_can > 0
	_lock_head.visible = n_lock > 0
	_grid_lock.visible = n_lock > 0
	var owned_names: Array = []
	for b in Game.businesses():
		if Game.owns(b["id"]):
			owned_names.append(String(b["name"]))
	_cash.visible = owned_names.size() == Game.businesses().size()
	_owned_row.get_parent().get_parent().visible = not owned_names.is_empty()
	_owned_row.set_texts("Owned · %d" % owned_names.size(), "", "Hide" if _owned_open else "Show")
	_owned_list.text = ", ".join(owned_names)
	_owned_list.get_parent().visible = _owned_open
	for b in Game.businesses():
		var id: String = b["id"]
		var parts: Array = _tiles[id]
		var t: Button = parts[0]
		var owned := Game.owns(id)
		t.visible = not owned
		var can := Game.cash >= float(b["cost"])
		var look := "%s|%s" % [can, owned]
		if t.get_meta("look", "") != look:
			t.set_meta("look", look)
			var bg := UI.box(UI.RAISED if can and not owned else UI.PANEL, 16)
			for st in ["normal", "hover", "pressed", "focus"]:
				t.add_theme_stylebox_override(st, bg)
		(parts[1] as Label).add_theme_color_override("font_color", UI.TEXT)
		(parts[4] as Control).visible = not can and not owned
		if owned:
			(parts[2] as Label).text = "Owned"
		elif can:
			(parts[2] as Label).text = Game.money_short(float(b["cost"]))
		else:
			# How far: what's still missing (the time to afford it is in the sheet).
			(parts[2] as Label).text = "%s · %s to go" % [Game.money_short(float(b["cost"])), Game.money_short(float(b["cost"]) - Game.cash)]


func _pick(id: String) -> void:
	var b := Data.business(id)
	if Game.owns(id):
		Kit.toast("Already owned")
		return
	if Game.cash < float(b["cost"]):
		var wait := Game.eta(float(b["cost"]))
		Kit.toast("Need %s more" % Game.money_short(float(b["cost"]) - Game.cash) + ("" if wait == "" else " · " + wait))
		return
	var names: Array = b["names"]
	var nm: String = names[int(_name_index[id]) % names.size()]
	var per_h := open_income(id)   # the number it really pays once open
	Kit.sheet(
		"Open %s?" % nm,
		"1 unit · %s /h\nEarns while you're away" % Game.money_short(per_h),
		[
			{"text": "Open · " + Game.money_short(float(b["cost"])), "style": "primary", "call": func(): _open(id, nm)},
			{"text": "New name", "style": "secondary", "call": func():
				_name_index[id] = int(_name_index[id]) + 1
				_pick(id)},
		])


static func open_income(id: String) -> float:
	## What a new company pays an hour the moment it opens: the game's own
	## number. Without Game.open_income_preview(), it opens the company for a
	## moment on the game's numbers (the same entry open_business makes),
	## reads its income and puts everything back.
	if Game.has_method("open_income_preview"):
		return float(Game.call("open_income_preview", id))
	if Game.biz.has(id):
		return Game.biz_income(id)
	var b := Data.business(id)
	if b.is_empty():
		return 0.0
	Game.biz[id] = {"name": "", "stage": 1, "units": 1, "exp_until": 0.0, "invested": float(b["cost"]), "cond": Data.SERVICE_AT}
	var v := Game.biz_income(id)
	Game.biz.erase(id)
	return v


func _open(id: String, nm: String) -> void:
	if Game.open_business(id, nm):
		Kit.tick(30)
		Kit.toast("Opened", true)
		pop_page.emit()
	else:
		Kit.toast("Need %s more" % Game.money_short(float(Data.business(id)["cost"]) - Game.cash))


func _rank(b: Dictionary) -> int:
	if Game.owns(b["id"]):
		return 2
	return 0 if Game.cash >= float(b["cost"]) else 1


func _new_grid() -> GridContainer:
	var gr := GridContainer.new()
	gr.columns = 2
	gr.add_theme_constant_override("h_separation", 8)
	gr.add_theme_constant_override("v_separation", 8)
	body.add_child(gr)
	return gr


const TILE_MIN := 170.0   # a tile's narrowest: picture, name and price still fit


func _fit_cols() -> void:
	## As many tiles across as the column fits: two on a phone, three or four
	## on a wider column. Follows the width, so turning, folding or resizing
	## the window reflows it.
	var n := clampi(int((body.size.x + 8.0) / (TILE_MIN + 8.0)), 2, 4)
	for gr in [_grid, _grid_lock]:
		if gr != null and gr.columns != n:
			gr.columns = n
