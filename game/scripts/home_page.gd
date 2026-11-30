class_name HomePage
extends Page
## Inside your home (1.2): a room drawn for each home on the ladder, from a
## rented room to the island palace, with the window showing the real time of
## day. Items you own are on show: paintings on the wall, a watch on the side
## table, a car in the garage, models and relics on the shelf.

var _room: Room
var _sub: Label
var _shown: Label
var _shown_head: Control
var _shown_card: Control
var _grid: GridContainer
var _shown_key := "-"
var _two: TwoColMove


func _init() -> void:
	super(String(Data.HOMES[Game.home][0]), true)
	wide = true   # wide screens: the room on the left, what's on show on the right


func build() -> void:
	if Kit.desktop:
		_d_build()
		return
	_sub = UI.label("", 13, UI.SUB)
	body.add_child(_sub)
	var c := card()
	_room = Room.new()
	_room.custom_minimum_size = Vector2(0, 400)
	c.add_child(_room)
	# What's on show: one set per row, name and how many you have.
	section("On show")
	_shown_head = body.get_child(body.get_child_count() - 1)
	var sc := card()
	_shown_card = sc.get_parent()
	var pad := padded(sc, 16, 0)
	_grid = GridContainer.new()
	_grid.columns = 1
	_grid.add_theme_constant_override("v_separation", 0)
	pad.add_child(_grid)
	_shown = UI.label("Items you buy appear here.", 15, UI.SUB)
	_shown.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_shown)
	_two = TwoColMove.new(body, [_sub, c.get_parent()], [_shown_head, _shown_card, _shown], 0.56)
	Kit.layout_changed.connect(func(_l: bool): refresh())
	_two.apply.call_deferred(Kit.wide)


func refresh() -> void:
	if _desk:
		_d_refresh()
		return
	if _room == null:
		return
	var h: Array = Data.HOMES[Game.home]
	_sub.text = "%s · home %d of %d" % [h[1], Game.home + 1, Data.HOMES.size()]
	if Game.home > 0:
		_sub.text = "%s · +%d%% income" % [h[1], int(round(Data.HOME_BONUS * 100.0 * float(Game.home)))]
	var parts: Array = []
	for col in Game.collections():
		var n := Game.collection_count(String(col["id"]))
		if n > 0:
			parts.append([String(col["id"]), String(col["name"]), n])
	_shown.visible = parts.is_empty()
	# Nothing on show yet: the room takes the space instead of a big gap.
	_room.custom_minimum_size.y = 400.0 if not parts.is_empty() else 540.0
	if Kit.wide:
		# Wide, the room has its own column: as tall as fits under the title
		# (220 on a phone held sideways, up to 540 on a tall screen).
		_room.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 170.0, 220.0, 540.0)
	_shown_head.visible = not parts.is_empty()
	_shown_card.visible = not parts.is_empty()
	var key := str(parts)
	if key != _shown_key:
		_shown_key = key
		for ch in _grid.get_children():
			ch.queue_free()
		for pt in parts:
			var cell := HBoxContainer.new()
			cell.custom_minimum_size = Vector2(0, 44)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_theme_constant_override("separation", 8)
			var art := ItemArt.new(pt[0], maxi(0, HomePage.best_item(pt[0])), 28.0)
			art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cell.add_child(art)
			var nm := UI.label(pt[1], 15)
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			nm.clip_text = true
			nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			cell.add_child(nm)
			var cnt := UI.label("%d of %d" % [pt[2], Game.collection(String(pt[0]))["items"].size()], 15, UI.SUB)
			cnt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cell.add_child(cnt)
			_grid.add_child(cell)
	_room.set_home(Game.home)


static func best_item(col: String) -> int:
	## The most valuable item you own in a collection, or -1.
	var c := Game.collection(col)
	if c.is_empty():
		return -1
	for i in range(c["items"].size() - 1, -1, -1):
		if Game.item_owned(col, i):
			return i
	return -1


class Room extends Control:
	## The drawn room; owned items sit on top as small ItemArt pictures.
	var tier := -1
	var corner := UI.BG   # what shows past the rounded corners (the page behind)
	var _sig := ""
	var _shelf := false   # draw the display shelf only when something stands on it

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		resized.connect(_place_items)

	func set_home(t: int) -> void:
		var sig := "%d|%s" % [t, SkyTime.key()]
		for col in ["art", "watches", "cars", "jets", "yachts", "islands", "relics"]:
			sig += "|%d" % HomePage.best_item(col)
		if sig == _sig:
			return
		_sig = sig
		tier = t
		_place_items()
		queue_redraw()

	const SHELF_X := 0.35   # the display shelf: left edge and width, as shares of the room
	const SHELF_W := 0.3
	const SHELF_Y := 0.6   # a low sideboard standing on the floor, below the window's middle

	func _floor_y() -> float:
		return size.y * 0.86

	func _place_items() -> void:
		for ch in get_children():
			ch.queue_free()
		if size.x < 50.0 or tier < 0:
			return
		var w := size.x
		var fy := _floor_y()
		# A painting on the wall, left of the window.
		var art := HomePage.best_item("art")
		if art >= 0:
			# Smaller in a short (sideways) room, so it never touches the mantel below.
			var asz := clampf(size.y * 0.46 - 44.0 - size.y * 0.08, 36.0, 64.0) if tier >= 6 else 64.0
			_add(ItemArt.new("art", art, asz), Vector2(w * 0.06, minf(size.y * 0.16, size.y * 0.08 if tier >= 6 else size.y * 0.16)))
		# A watch on the side table (on the mantel once there is a fireplace).
		var watch := HomePage.best_item("watches")
		if watch >= 0:
			var wp := Vector2(w * 0.09, fy - 48.0)
			if tier >= 6:
				wp = Vector2(w * 0.05 + w * 0.11 - 15.0, size.y * 0.46 - 36.0)   # on the mantel
			_add(ItemArt.new("watches", watch, 30.0), wp)
		# A car in the garage bay on the right (from the town house up).
		var car := HomePage.best_item("cars")
		if car >= 0:
			_add(ItemArt.new("cars", car, 78.0), Vector2(w * 0.76, fy - 64.0))   # wheels on the floor, not past it
		# Models and relics on the display shelf.
		var x := w * SHELF_X + 6.0
		_shelf = false
		for col in ["jets", "yachts", "islands", "relics"]:
			var i := HomePage.best_item(col)
			if i >= 0:
				_shelf = true
				_add(ItemArt.new(col, i, 26.0), Vector2(x, size.y * SHELF_Y - 29.0))
				x += 30.0

	func _add(c: Control, pos: Vector2) -> void:
		c.position = pos
		add_child(c)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 50.0 or tier < 0:
			return
		var fy := _floor_y()
		var rich := float(tier) / float(Data.HOMES.size() - 1)   # 0 rented room .. 1 palace
		# Wall and floor.
		draw_rect(Rect2(Vector2.ZERO, size), UI.WINDOW if tier < 4 else UI.PANEL, true)
		draw_rect(Rect2(0, fy, w, h - fy), UI.SIDE, true)
		# Floor: boards in small homes, wide tiles in big ones; a skirting board.
		if tier < 4:
			var by := fy + 6.0
			while by < h:
				draw_rect(Rect2(0, by, w, 1.0), Color(UI.INK, 0.35), true)
				by += 7.0
		else:
			var tx2 := 0.0
			while tx2 < w:
				draw_line(Vector2(tx2, fy), Vector2(tx2 - 18.0, h), Color(UI.INK, 0.3), 1.0)
				tx2 += 34.0
		draw_rect(Rect2(0, fy - 5.0, w, 5.0), Color(UI.INK, 0.45), true)
		draw_rect(Rect2(0, fy, w, 3.0), UI.INK, true)
		# The window: a small sash at first, a glass wall in the penthouse,
		# arches in the villa and the palace.
		var win := Rect2(w * 0.38, h * 0.1, w * (0.2 + 0.3 * rich), fy - h * 0.18)
		if tier <= 1:
			win = Rect2(w * 0.5, h * 0.12, w * 0.22, h * 0.26)
		_view(win)
		if tier in [5, 8]:
			# Arches over each bay.
			var bays := 3
			var bw := win.size.x / float(bays)
			for b in bays:
				var c := Vector2(win.position.x + bw * (b + 0.5), win.position.y + bw * 0.5)
				draw_rect(Rect2(win.position.x + bw * b, win.position.y, bw, bw * 0.5), UI.PANEL, true)
				draw_circle(c, bw * 0.46, UI.SKY)
				draw_rect(Rect2(win.position.x + bw * b - 2.0, win.position.y, 4.0, win.size.y), UI.INK, true)
		else:
			var panes := 1 if tier <= 1 else (2 if tier <= 3 else 4)
			for p in range(1, panes):
				var px := win.position.x + win.size.x * float(p) / float(panes)
				draw_rect(Rect2(px - 1.5, win.position.y, 3.0, win.size.y), UI.INK, true)
			draw_rect(Rect2(win.position.x, win.position.y + win.size.y * 0.55, win.size.x, 2.0), UI.INK, true)
		draw_rect(win, UI.INK, false, 4.0)
		draw_rect(Rect2(win.position.x - 6.0, win.end.y, win.size.x + 12.0, 4.0), UI.INK, true)   # the sill
		# Daylight through the window falls across the floor (gone at night).
		var day := 1.0 - SkyTime.night()
		if day > 0.05:
			var lp := PackedVector2Array([Vector2(win.position.x, fy), Vector2(win.end.x, fy), Vector2(win.end.x + win.size.x * 0.35, h), Vector2(win.position.x + win.size.x * 0.2, h)])
			draw_colored_polygon(lp, Color(UI.FLASH, 0.07 * day))
		# A display shelf for models and relics: a back panel and two posts,
		# so the pieces stand on furniture, not in the window.
		if _shelf:
			# A sideboard: the pieces stand on its top, and it stands on the floor.
			var top_y := h * SHELF_Y
			var board := Rect2(w * SHELF_X, top_y, w * SHELF_W, fy - top_y)
			draw_rect(board, UI.TRACK, true)
			draw_rect(Rect2(board.position.x - 4.0, top_y - 4.0, board.size.x + 8.0, 5.0), UI.INK, true)   # the top
			draw_rect(Rect2(board.position.x - 4.0, top_y - 4.0, board.size.x + 8.0, 1.5), Color(UI.TEXT, 0.12), true)
			for d in 3:   # three doors
				var dx := board.position.x + board.size.x * float(d) / 3.0
				draw_rect(Rect2(dx + 3.0, top_y + 6.0, board.size.x / 3.0 - 6.0, board.size.y - 10.0), UI.RAISED, true)
		# Furniture, richer as you move up.
		if tier == 0:
			draw_rect(Rect2(w * 0.08, fy - 16.0, w * 0.34, 16.0), UI.TRACK, true)   # a mattress on the floor
			draw_line(Vector2(w * 0.3, 0), Vector2(w * 0.3, h * 0.2), UI.INK, 1.5)
			draw_circle(Vector2(w * 0.3, h * 0.2 + 5.0), 6.0, UI.FLASH)   # a bare bulb
		else:
			# Side table with the watch, then a sofa (longer in bigger homes).
			draw_rect(Rect2(w * 0.07, fy - 18.0, w * 0.12, 18.0), UI.INK, true)
			var sw := w * (0.28 + 0.12 * rich)
			var sx := w * 0.24
			draw_rect(Rect2(sx, fy - 30.0, sw, 26.0), UI.RAISED, true)
			draw_rect(Rect2(sx, fy - 46.0, sw, 18.0), UI.TRACK, true)
			draw_rect(Rect2(sx - 6.0, fy - 36.0, 8.0, 32.0), UI.TRACK, true)
			draw_rect(Rect2(sx + sw - 2.0, fy - 36.0, 8.0, 32.0), UI.TRACK, true)
			# Cushions with a little light on top, a seam, and short legs.
			for q in 2:
				var cx2 := sx + 6.0 + q * (sw - 12.0) * 0.5
				draw_rect(Rect2(cx2, fy - 44.0, (sw - 18.0) * 0.5, 14.0), UI.RAISED, true)
				draw_rect(Rect2(cx2, fy - 44.0, (sw - 18.0) * 0.5, 2.0), Color(UI.TEXT, 0.12), true)
			draw_rect(Rect2(sx + sw * 0.5 - 0.5, fy - 30.0, 1.0, 26.0), Color(UI.INK, 0.35), true)
			for lx in [sx - 4.0, sx + sw + 2.0]:
				draw_rect(Rect2(lx, fy - 4.0, 3.0, 4.0), UI.INK, true)
			draw_rect(Rect2(w * 0.07, fy - 18.0, w * 0.12, 2.0), Color(UI.TEXT, 0.12), true)   # the side table catches the light
			# A rug in front.
			draw_rect(Rect2(sx + sw * 0.1, fy + 10.0, sw * 0.8, 10.0), UI.HAZE.lerp(UI.TRACK, rich), true)   # red stays for the sun
		if tier >= 2:
			# A lamp, and a plant.
			draw_rect(Rect2(w * 0.68, fy - 60.0, 2.0, 60.0), UI.INK, true)
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.68 - 10.0, fy - 60.0), Vector2(w * 0.68 + 12.0, fy - 60.0), Vector2(w * 0.68 + 6.0, fy - 74.0), Vector2(w * 0.68 - 4.0, fy - 74.0)]), Color(UI.GOLD, 0.85) if SkyTime.night() > 0.5 else UI.SUB)   # warm, not pink
			draw_rect(Rect2(w * 0.02, fy - 12.0, 14.0, 12.0), UI.INK, true)
			for k in 3:
				draw_circle(Vector2(w * 0.02 + 7.0 + (k - 1) * 6.0, fy - 20.0 - k * 4.0), 7.0, UI.HAZE)
		if tier >= 3:
			# The garage bay on the right, door open, for the car.
			draw_rect(Rect2(w * 0.73, h * 0.3, w * 0.27, fy - h * 0.3), UI.INK, true)
			for k in 4:
				draw_rect(Rect2(w * 0.73, h * 0.3 + k * 6.0, w * 0.27, 2.0), UI.SIDE, true)
		if tier >= 4:
			# A chandelier.
			var cx := w * 0.55
			draw_line(Vector2(cx, 0), Vector2(cx, h * 0.06), UI.INK, 1.5)
			for k in 5:
				draw_circle(Vector2(cx + (k - 2) * 9.0, h * 0.07 + absf(k - 2) * 2.0), 3.0, Color(UI.GOLD, 0.8))   # warm bulbs, not pink
		if tier >= 6:
			# A fireplace with a low fire.
			var fx := w * 0.05
			draw_rect(Rect2(fx, h * 0.46, w * 0.22, fy - h * 0.46), UI.TRACK, true)
			draw_rect(Rect2(fx + w * 0.04, h * 0.56, w * 0.14, fy - h * 0.56), UI.INK, true)
			draw_rect(Rect2(fx - 6.0, h * 0.46 - 6.0, w * 0.22 + 12.0, 6.0), UI.INK, true)   # the mantel shelf
			draw_rect(Rect2(fx - 6.0, h * 0.46 - 6.0, w * 0.22 + 12.0, 1.5), Color(UI.TEXT, 0.12), true)
			for k3 in 4:   # the fire's warm glow on the hearth
				draw_circle(Vector2(fx + w * 0.11, fy - 8.0), 26.0 - k3 * 6.0, Color(UI.RED, 0.06))
			draw_colored_polygon(PackedVector2Array([Vector2(fx + w * 0.07, fy), Vector2(fx + w * 0.11, fy - 22.0), Vector2(fx + w * 0.15, fy)]), UI.RED)
		if tier >= 7:
			# Gold trim along the ceiling.
			draw_rect(Rect2(0, 0, w, 4.0), UI.GOLD, true)
		# Evening: the room dims, and the lamps glow.
		var n2 := SkyTime.night()
		if n2 > 0.05:
			draw_rect(Rect2(Vector2.ZERO, size), Color(UI.INK, 0.28 * n2), true)
			var glow := Vector2(w * 0.68, fy - 66.0) if tier >= 2 else Vector2(w * 0.3, h * 0.2 + 5.0)
			for k2 in 5:
				draw_circle(glow, 70.0 - k2 * 12.0, Color(UI.GOLD, 0.025 * n2))
		# Round the corners like every other card.
		for piece in Geometry2D.clip_polygons(UI.rect_poly(Rect2(Vector2.ZERO, size)), UI.rounded_rect_poly(Rect2(Vector2.ZERO, size), 16.0)):
			if not Geometry2D.is_polygon_clockwise(piece):
				draw_colored_polygon(piece, corner)

	func _view(r: Rect2) -> void:
		## What you see through the window: sky, the sun at its real height,
		## the city or the sea, and night drawn over it.
		draw_rect(r, UI.SKY, true)
		var sun := SkyTime.sun_center(r.size.x, r.size.y, Vector2(r.size.x * 0.7, r.size.y * 0.28))
		var sr := minf(r.size.x, r.size.y) * 0.22
		# Only a sun up in the sky: one sunk behind the far buildings read as
		# a stray red block behind the furniture.
		if sun.y + sr > 0.0 and sun.y < r.size.y * 0.5:
			for piece in Geometry2D.intersect_polygons(UI.circle_poly(r.position + sun, sr, 48), UI.rect_poly(r)):
				draw_colored_polygon(piece, SkyTime.sun_colour())   # never past the window frame
		var sea := tier in [5, 8]
		var base := r.position.y + r.size.y
		if sea:
			draw_rect(Rect2(r.position.x, base - r.size.y * 0.3, r.size.x, r.size.y * 0.3), UI.FAR, true)
		elif tier == 7:
			# Above the clouds.
			for k in 3:
				draw_rect(Rect2(r.position.x, base - r.size.y * (0.12 + 0.06 * k), r.size.x, r.size.y * 0.06), Color(UI.TEXT, 0.12), true)
		else:
			var rng := RandomNumberGenerator.new()
			rng.seed = 90 + tier
			var x := r.position.x
			while x < r.end.x:
				var bw := r.size.x * rng.randf_range(0.08, 0.18)
				var bh := r.size.y * rng.randf_range(0.15, 0.45 if tier >= 4 else 0.6)
				draw_rect(Rect2(x, base - bh, minf(bw, r.end.x - x), bh), UI.FAR, true)
				x += bw + 2.0
		var n := SkyTime.night()
		if n > 0.0:
			draw_rect(r, Color(UI.INK, 0.4 * n), true)
		if SkyTime.weather() == "rain":
			for k in 9:
				var lx := r.position.x + r.size.x * (0.08 + 0.1 * k)
				draw_line(Vector2(lx, r.position.y + 6.0 + (k % 3) * 9.0), Vector2(lx - 2.0, r.position.y + 16.0 + (k % 3) * 9.0), Color(UI.SUB, 0.4), 1.0)


# ---- desktop (Kit.desktop) ----------------------------------------------------
# Three figures (where, which home, its bonus), then the room with what's on
# show beside it (one line per set: picture, name, how many), or under it
# when the inspector is too narrow for both.

const SIDE_AT := 480.0     # own width from which the list stands beside the room
var _desk := false
var _d_where: DeskPanel.Stat
var _d_home: DeskPanel.Stat
var _d_bonus: DeskPanel.Stat
var _d_split: HBoxContainer
var _d_list: DeskPanel
var _d_rows: VBoxContainer
var _d_empty: Label


func _d_build() -> void:
	_desk = true
	var sp := DeskPanel.new()
	body.add_child(sp)
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 16)
	sp.body.add_child(g)
	_d_where = DeskPanel.Stat.new("Where")
	_d_home = DeskPanel.Stat.new("Home", "Move up a home in Items")
	_d_bonus = DeskPanel.Stat.new("Income bonus", "Every home up the ladder adds to all income")
	for st in [_d_where, _d_home, _d_bonus]:
		if g.get_child_count() > 0:
			g.add_child(DeskUI.hairline(true))
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(st)
	_d_split = HBoxContainer.new()
	_d_split.add_theme_constant_override("separation", 12)
	body.add_child(_d_split)
	_room = Room.new()
	_room.corner = UI.DESK_INSPECTOR   # it stands in the inspector
	_room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room.size_flags_stretch_ratio = 1.5
	_d_split.add_child(_room)
	_d_list = DeskPanel.new("On show", true)
	_d_list.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_d_split.add_child(_d_list)
	_d_rows = VBoxContainer.new()
	_d_rows.add_theme_constant_override("separation", 0)
	_d_list.body.add_child(_d_rows)
	_d_empty = UI.label("Items you buy stand here: paintings on the wall, a watch on the table, a car in the garage.", Kit.fs_secondary(), BusinessPage.dsub())
	_d_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var em := MarginContainer.new()
	em.add_theme_constant_override("margin_left", DeskPanel.PAD)
	em.add_theme_constant_override("margin_right", DeskPanel.PAD)
	em.add_child(_d_empty)
	_d_list.body.add_child(em)
	_d_split.resized.connect(_d_fit, CONNECT_DEFERRED)   # never move children mid-sort


func _d_fit() -> void:
	## Side by side when wide enough, else the list under the room.
	var side := body.size.x >= SIDE_AT
	if side and _d_list.get_parent() != _d_split:
		body.remove_child(_d_list)
		_d_split.add_child(_d_list)
	elif not side and _d_list.get_parent() == _d_split:
		_d_split.remove_child(_d_list)
		body.add_child(_d_list)
	_d_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_d_list.size_flags_stretch_ratio = 1.0
	_d_room_h()


func _d_room_h() -> void:
	## Beside the list the room takes the height the window gives it; above
	## the list it stays low enough for the list to show too.
	var side := _d_list.get_parent() == _d_split
	var want := clampf(get_viewport_rect().size.y - 300.0, 300.0, 460.0) if side else 320.0
	if absf(_room.custom_minimum_size.y - want) > 0.5:
		_room.custom_minimum_size.y = want


func _d_refresh() -> void:
	var h: Array = Data.HOMES[Game.home]
	_d_where.set_value(String(h[1]))
	_d_home.set_value("%d of %d" % [Game.home + 1, Data.HOMES.size()])
	var pct := int(round(Data.HOME_BONUS * 100.0 * float(Game.home)))
	_d_bonus.set_value(("+%d%%" % pct) if pct > 0 else "None yet", UI.TEXT if pct > 0 else BusinessPage.dsub())
	_d_room_h()
	var parts: Array = []
	for col in Game.collections():
		var n := Game.collection_count(String(col["id"]))
		if n > 0:
			parts.append([String(col["id"]), String(col["name"]), n])
	_d_empty.get_parent().visible = parts.is_empty()
	var key := str(parts)
	if key != _shown_key:
		_shown_key = key
		for ch in _d_rows.get_children():
			ch.queue_free()
		for i in parts.size():
			var pt: Array = parts[i]
			if i > 0:
				_d_rows.add_child(DeskUI.hairline())
			var m := MarginContainer.new()
			m.add_theme_constant_override("margin_left", DeskPanel.PAD)
			m.add_theme_constant_override("margin_right", DeskPanel.PAD)
			m.mouse_filter = Control.MOUSE_FILTER_PASS
			var c := Game.collection(String(pt[0]))
			var best := HomePage.best_item(String(pt[0]))
			m.tooltip_text = "Best on show: %s" % String(c["items"][best][0]) if best >= 0 else ""
			_d_rows.add_child(m)
			var cell := HBoxContainer.new()
			cell.custom_minimum_size.y = Kit.row_h()
			cell.add_theme_constant_override("separation", 10)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			m.add_child(cell)
			var art := ItemArt.new(pt[0], maxi(0, best), 24.0)
			art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cell.add_child(art)
			var nm := UI.label(pt[1], Kit.fs_body())
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			nm.clip_text = true
			nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			cell.add_child(nm)
			var cnt := UI.label("%d of %d" % [pt[2], c["items"].size()], Kit.fs_secondary(), BusinessPage.dsub())
			cnt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cell.add_child(cnt)
	_room.set_home(Game.home)
