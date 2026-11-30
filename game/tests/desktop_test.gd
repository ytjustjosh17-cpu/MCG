extends SceneTree
## Desktop test: the Windows build's layout (Kit.desktop on), at every size in
## the "desktop" group of tests/devices.json (window pixels; "scale" is the
## Windows display scale, so 3840x2160 at 2 lays out as 1920x1080 units).
##   godot --headless --path game -s res://tests/desktop_test.gd -- --desktop [--only=desk-1440,desk-1920]
##
## At every desktop size, in a rich late game:
##   - every section opens from the sidebar; the phone tab bar, rail and the
##     floating back pill are gone; the status bar is there, on screen,
##   - nothing (text, buttons, scroll views) sits off the page area or the
##     window, no text is cut off, nothing clickable is under 28 units,
##   - pop-ups are centred cards, never attached to the bottom.
## Once (1440x900): every button and row in every section and the sidebar has
## a hover state (its paint changes when the mouse enters).
## Once (1920x1080): Esc goes back and closes a pop-up; number keys switch
## sections; the mouse wheel scrolls lists; a resize to the smallest window
## and back keeps the open page and its scroll; and "not a mobile port": the
## bulk of the page spans at least 60% of the window's width, so no single
## narrow column holds the whole page.
## The test proves each detector first on planted problems (these always fail
## the suite). The desktop shell is being built: until DESK_STRICT is true,
## the checks on the game's own desktop layout only warn.

const DESK_STRICT := false
const MIN_CLICK := 28.0        # desktop: a mouse, not a thumb (phones keep 48)
const MIN_WINDOW := Vector2(1024, 640)
const PORT_SPAN := 0.60        # the bulk of the page spans at least this share of the window width
const PORT_TRIM := 0.10        # the bulk: without the outermost 10% of edges on each side
const HOVER_CAP := 30          # buttons hovered per screen (time)

# ---- the shell's names (the desktop shell in main.gd; see docs/TESTING.md) ----
# The test finds the shell's parts by these names. Main exposes the property,
# or the node carries the name; the first match wins.
const SIDEBAR_PROPS := ["sidebar", "_sidebar"]
const SIDEBAR_NAMES := ["Sidebar", "DesktopSidebar"]
const SIDEBAR_BUTTONS := ["buttons", "_buttons", "_btns", "items", "_items"]   # its section buttons: an Array in order, or a Dictionary index -> button
const STATUS_PROPS := ["topbar", "status_bar", "_status_bar", "status", "_status"]
const STATUS_NAMES := ["TopBar", "StatusBar", "DesktopStatusBar", "DesktopStatus"]
const HOVER_PROPS := ["hover", "hovered", "_hover", "_hovered", "lit", "hot", "tint", "fill"]

var fails := 0
var warns := 0
var main
var g
var kit
var devices: Array = []
var only: Array = []
var checked := 0
var ran := 0
var hovered_total := 0
var hover_unknown := 0     # covered, or animating by themselves: not judged


func _initialize() -> void:
	create_timer(500.0).timeout.connect(func():
		print("FAIL  timed out")
		print("Failures: ", fails + 1)
		quit(1))
	_run.call_deferred()


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _soft(c: bool, what: String) -> void:
	## A check on the desktop layout: fails only once DESK_STRICT is on.
	if c:
		print("PASS  " + what)
	elif DESK_STRICT:
		_ok(false, what)
	else:
		warns += 1
		print("WARN  " + what)


func _settle(t := 0.02) -> void:
	for i in 4:
		await process_frame
	await create_timer(t).timeout
	await process_frame


func _view() -> Vector2:
	return root.get_visible_rect().size


func _set_size(d: Dictionary) -> void:
	## A w x h pixel window at the given Windows display scale: the desktop
	## shell's Kit.ui_scale (px per unit) when it has one, and the phone
	## layout's px-per-dp override as well.
	var k := float(d.get("scale", 1.0))
	if kit.get("ui_scale") != null:
		kit.set("ui_scale", k)
	kit.set_dp_scale(k / float(kit.UNIT_DP))
	root.size = Vector2i(int(d["w"]), int(d["h"]))
	await _settle(0.05)


# ---- real input ---------------------------------------------------------------
func _mouse_move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func _mouse_button(p: Vector2, idx: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = idx
	e.pressed = down
	e.position = p
	e.global_position = p
	if down and idx == MOUSE_BUTTON_LEFT:
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)


func _click(p: Vector2) -> void:
	_mouse_move(p)
	await process_frame
	_mouse_button(p, MOUSE_BUTTON_LEFT, true)
	await process_frame
	_mouse_button(p, MOUSE_BUTTON_LEFT, false)
	await _settle(0.12)


func _wheel(p: Vector2, down := true, times := 3) -> void:
	_mouse_move(p)
	await process_frame
	var idx := MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	for i in times:
		_mouse_button(p, idx, true)
		_mouse_button(p, idx, false)
		await process_frame
	await _settle(0.1)


func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		if k >= KEY_0 and k <= KEY_9:
			e.unicode = int(k)
		root.push_input(e, true)
		await process_frame
	await _settle(0.15)


# ---- the shell, found by name (never a script error if it isn't there) ---------
func _find(props: Array, names: Array) -> Control:
	for p in props:
		var v = main.get(p)
		if v is Control and is_instance_valid(v):
			return v
	for n in names:
		var c: Node = main.find_child(n, true, false)
		if c is Control:
			return c
	return null


func _sidebar() -> Control:
	return _find(SIDEBAR_PROPS, SIDEBAR_NAMES)


func _status_bar() -> Control:
	return _find(STATUS_PROPS, STATUS_NAMES)


func _sidebar_buttons(sb: Control) -> Array:
	if sb == null:
		return []
	for p in SIDEBAR_BUTTONS:
		var v = sb.get(p)
		if v is Dictionary and not (v as Dictionary).is_empty():
			var keys: Array = (v as Dictionary).keys()
			keys.sort()
			v = keys.map(func(k): return (v as Dictionary)[k])
		if v is Array and not (v as Array).is_empty():
			var out: Array = []
			for b in v:
				if b is BaseButton and is_instance_valid(b) and (b as Control).is_visible_in_tree():
					out.append(b)
			if not out.is_empty():
				return out
	var all: Array = []
	for b in sb.find_children("*", "BaseButton", true, false):
		if (b as Control).is_visible_in_tree() and not (b as BaseButton).disabled:
			all.append(b)
	return all


func _content() -> Control:
	var c = main.get("_content")
	return c if c is Control and is_instance_valid(c) else null


func _page_area() -> Rect2:
	## The page area, with the detail pane beside it when that is open.
	var c := _content()
	if c == null:
		return Rect2(Vector2.ZERO, _view())
	var r := c.get_global_rect()
	var pane = main.get("_pane")
	if pane is Control and (pane as Control).is_visible_in_tree():
		r = r.merge((pane as Control).get_global_rect())
	return r


func _stack_size() -> int:
	var st = main.get("_stack")
	return (st as Array).size() if st is Array else 0


func _current() -> int:
	var c = main.get("_current")
	return int(c) if c != null else -1


func _roots() -> Array:
	## What is on screen now: the top pop-up, or every page showing in the page area.
	var st = kit.get("_stack")
	if st is Array and not (st as Array).is_empty():
		return [(st as Array).back()["root"]]
	var out: Array = []
	var c := _content()
	var holders: Array = [c] if c != null else []
	var pane = main.get("_pane")
	if pane is Control and (pane as Control).visible:
		holders.append(pane)
	for h in holders:
		for ch in (h as Node).get_children():
			if ch is Control and (ch as Control).visible and (ch as Control).modulate.a > 0.5 and (ch as Control).size.x > 2.0:
				out.append(ch)
	return out


func _sig() -> String:
	## Which section and page are showing (to tell sections apart).
	var ids: Array = []
	for r in _roots():
		ids.append(str((r as Object).get_instance_id()))
	return "%d|%d|%s" % [_current(), _stack_size(), ",".join(ids)]


# ---- the audit (as devices_test, with the desktop click size) -------------------
func _visible_part(c: Control) -> Rect2:
	var r := c.get_global_rect()
	var p := c.get_parent()
	while p != null and p is CanvasItem:
		if p is ScrollContainer:
			r = r.intersection((p as ScrollContainer).get_global_rect())
			if r.size.x < 1.0 or r.size.y < 1.0:
				return Rect2()
		p = p.get_parent()
	return r


func _in_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


static func _name(c: Control) -> String:
	if c is Label:
		return (c as Label).text.left(30)
	if c is Button and (c as Button).text != "":
		return (c as Button).text.left(30)
	for k in c.find_children("*", "Label", true, false):
		if (k as Label).text != "":
			return "%s '%s'" % [c.get_class(), (k as Label).text.left(24)]
	return "%s %s" % [c.get_class(), c.name]


func _audit_nodes(where: String, roots: Array, area: Rect2) -> Array:
	var out: Array = []
	for rc in roots:
		if not is_instance_valid(rc):
			continue
		var list: Array = [rc]
		list.append_array((rc as Node).find_children("*", "Control", true, false))
		for n in list:
			var c := n as Control
			if not (c is BaseButton or c is Label or c is ScrollContainer):
				continue
			if not c.is_visible_in_tree() or c.size.x < 2.0 or c.size.y < 2.0:
				continue
			if c is Label and (c as Label).text.strip_edges() == "":
				continue
			var r := _visible_part(c)
			if r.size.x < 1.0:
				continue
			checked += 1
			if r.position.x < area.position.x - 1.0 or r.end.x > area.end.x + 1.0:
				out.append("%s: off the area '%s' (x %d to %d, area %d to %d)" % [where, _name(c), int(r.position.x), int(r.end.x), int(area.position.x), int(area.end.x)])
				continue
			if c is BaseButton and not _in_scroll(c) and (r.position.y < area.position.y - 1.0 or r.end.y > area.end.y + 1.0):
				out.append("%s: button off screen, no scroll to reach it '%s'" % [where, _name(c)])
				continue
			if c is BaseButton and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				var full := c.get_global_rect()
				if minf(full.size.x, full.size.y) < MIN_CLICK - 0.5:
					out.append("%s: click target %dx%d '%s'" % [where, int(full.size.x), int(full.size.y), _name(c)])
			if c is Label:
				var l := c as Label
				if l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.modulate.a < 0.05:
					continue
				var f: Font = l.get_theme_font("font")
				var w := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				if w > l.size.x + 1.5 and (l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
					out.append("%s: cut off '%s'" % [where, l.text.left(30)])
	return out


func _audit(where: String) -> Array:
	await _settle()
	var sheet_open: bool = kit.has_open()
	var area := Rect2(Vector2.ZERO, _view()) if sheet_open else _page_area()
	return _audit_nodes(where, _roots(), area)


# ---- pure judges (self-checked below) --------------------------------------------
static func _dialog_problems(r: Rect2, v: Vector2) -> Array:
	## A pop-up card on a computer: centred both ways, never a bottom sheet.
	var out: Array = []
	if absf(r.get_center().x - v.x * 0.5) > 12.0:
		out.append("not centred across (centre x %d of %d)" % [int(r.get_center().x), int(v.x)])
	if r.end.y >= v.y - 8.0:
		out.append("attached to the bottom (ends at %d of %d)" % [int(r.end.y), int(v.y)])
	elif r.size.y < v.y - 48.0 and absf(r.get_center().y - v.y * 0.5) > maxf(24.0, v.y * 0.08):
		out.append("not centred up and down (centre y %d of %d)" % [int(r.get_center().y), int(v.y)])
	return out


static func _port_problems(rects: Array, v: Vector2) -> Array:
	## "Not a mobile port": the bulk of the page (its text, buttons and drawn
	## art from the PORT_TRIM-th to the (1 - PORT_TRIM)-th left and right
	## edges, so one wide line can't stretch it) spans at least PORT_SPAN of
	## the window width. One phone column in the middle never does; two real
	## columns do, even when one is much longer than the other.
	if rects.is_empty():
		return ["nothing on the page to measure"]
	var starts: Array = []
	var ends: Array = []
	for r in rects:
		starts.append((r as Rect2).position.x)
		ends.append((r as Rect2).end.x)
	starts.sort()
	ends.sort()
	var n := rects.size()
	var lo: float = starts[floori(PORT_TRIM * float(n - 1))]
	var hi: float = ends[ceili((1.0 - PORT_TRIM) * float(n - 1))]
	var span := (hi - lo) / v.x
	if span < PORT_SPAN:
		return ["the page's bulk spans %d%% of the window width, x %d to %d (at least %d%%)" % [roundi(span * 100.0), int(lo), int(hi), roundi(PORT_SPAN * 100.0)]]
	return []


var _draw_cache := {}


func _draws(c: Control) -> bool:
	## Custom-drawn art (the tower, charts, the rebirth tree): a script with _draw.
	var sc: Script = c.get_script()
	if sc == null:
		return false
	if not _draw_cache.has(sc):
		var yes := false
		for m in sc.get_script_method_list():
			if String(m["name"]) == "_draw":
				yes = true
				break
		_draw_cache[sc] = yes
	return _draw_cache[sc]


func _page_rects() -> Array:
	## Text and buttons of the page (not the sidebar or status bar) on screen now.
	var out: Array = []
	var v := Rect2(Vector2.ZERO, _view())
	for rc in _roots():
		for n in (rc as Node).find_children("*", "Control", true, false):
			var c := n as Control
			if not (c is BaseButton or (c is Label and (c as Label).text.strip_edges() != "") or c is TextureRect or c is Range or _draws(c)):
				continue
			if not c.is_visible_in_tree() or c.size.x < 2.0 or c.size.y < 2.0:
				continue
			var r := _visible_part(c).intersection(v)
			if r.size.x >= 1.0 and r.size.y >= 1.0:
				out.append(r)
	return out


# ---- hover ---------------------------------------------------------------------
static func _box_sig(sb: StyleBox) -> String:
	if sb == null or sb is StyleBoxEmpty:
		return "empty"
	if sb is StyleBoxFlat:
		var f := sb as StyleBoxFlat
		if not f.draw_center and f.border_width_left + f.border_width_top + f.border_width_right + f.border_width_bottom == 0 and f.shadow_size == 0:
			return "empty"
		return "flat %s %s %s %d %d %d" % [f.bg_color if f.draw_center else Color(0, 0, 0, 0), f.border_color, f.shadow_color, f.border_width_left, f.border_width_top, f.shadow_size]
	if sb is StyleBoxTexture:
		return "tex %s %s" % [(sb as StyleBoxTexture).texture, (sb as StyleBoxTexture).modulate_color]
	if sb is StyleBoxLine:
		return "line %s %s" % [(sb as StyleBoxLine).color, (sb as StyleBoxLine).thickness]
	return "box %d" % sb.get_instance_id()


static func _native_hover(b: BaseButton) -> bool:
	## Godot paints this button differently while hovered (its own styles).
	if not b is Button:
		return false
	var bt := b as Button
	if not bt.flat and _box_sig(bt.get_theme_stylebox("hover")) != _box_sig(bt.get_theme_stylebox("normal")):
		return true
	if bt.text != "" and bt.get_theme_color("font_hover_color") != bt.get_theme_color("font_color"):
		return true
	if bt.icon != null and bt.get_theme_color("icon_hover_color") != bt.get_theme_color("icon_normal_color"):
		return true
	return false


static func _fingerprint(b: Control) -> String:
	## How the button and what it holds are painted (not their text).
	var parts: PackedStringArray = []
	var list: Array = [b]
	list.append_array(b.find_children("*", "CanvasItem", true, false))
	for i in mini(list.size(), 60):
		var n: CanvasItem = list[i]
		parts.append("%s %s %s %d" % [n.visible, n.modulate, n.self_modulate, n.get_child_count()])
		if n is Control:
			parts.append(str((n as Control).scale))
		if n is ColorRect:
			parts.append(str((n as ColorRect).color))
		elif n is Label:
			parts.append(str((n as Label).get_theme_color("font_color")))
		elif n is Panel or n is PanelContainer:
			parts.append(_box_sig((n as Control).get_theme_stylebox("panel")))
		if n is Button and not (n as Button).flat:
			parts.append(_box_sig((n as Button).get_theme_stylebox("normal")))
		for p in HOVER_PROPS:
			var v = n.get(p)
			if v != null and (v is bool or v is float or v is int or v is Color):
				parts.append("%s=%s" % [p, v])
	return "|".join(parts)


func _has_hover(b: BaseButton) -> int:
	## 1: the paint changes when the mouse moves onto it; 0: it doesn't;
	## -1: can't tell (it animates by itself, or something on top takes the mouse).
	_mouse_move(Vector2(-50, -50))
	await process_frame
	var before := _fingerprint(b)
	await create_timer(0.04).timeout
	if _fingerprint(b) != before:
		return -1
	_mouse_move(b.get_global_rect().get_center())
	await process_frame
	await process_frame
	if not b.is_hovered():
		return -1
	await create_timer(0.05).timeout
	var lit := _fingerprint(b) != before or _native_hover(b)
	_mouse_move(Vector2(-50, -50))
	await create_timer(0.03).timeout
	return 1 if lit else 0


func _hover_sweep(where: String, roots: Array) -> Array:
	## Buttons on screen without a hover state (names).
	var bad: Array = []
	var n := 0
	var v := Rect2(Vector2.ZERO, _view())
	for rc in roots:
		if not is_instance_valid(rc):
			continue
		var list: Array = []
		if rc is BaseButton:
			list.append(rc)
		list.append_array((rc as Node).find_children("*", "BaseButton", true, false))
		for b in list:
			if n >= HOVER_CAP:
				break
			var bb := b as BaseButton
			if not is_instance_valid(bb) or not bb.is_visible_in_tree() or bb.disabled or bb.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				continue
			var vis := _visible_part(bb).intersection(v)
			if vis.size.x < 8.0 or vis.size.y < 8.0 or not vis.has_point(bb.get_global_rect().get_center()):
				continue
			var h: int = await _has_hover(bb)
			if h < 0:
				hover_unknown += 1
				continue
			n += 1
			if h == 0:
				bad.append(_name(bb))
	hovered_total += n
	if n == 0:
		print("NOTE  %s: no buttons to hover" % where)
	return bad


# ---- dialogs ---------------------------------------------------------------------
func _top_card() -> Control:
	var st = kit.get("_stack")
	if not (st is Array) or (st as Array).is_empty():
		return null
	var it: Dictionary = (st as Array).back()
	for k in ["panel", "card"]:
		if it.get(k) is Control and is_instance_valid(it.get(k)):
			return it.get(k)
	var best: Control = null
	var v := _view()
	var rt = it.get("root")
	if not rt is Control:
		return null
	for ch in (rt as Control).get_children():
		if ch is Control and (ch as Control).visible:   # not the full-screen dim behind it
			var s := (ch as Control).size
			if s.x < v.x - 1.0 or s.y < v.y - 1.0:
				if best == null or s.x * s.y > best.size.x * best.size.y:
					best = ch
	return best


func _check_dialog(where: String) -> void:
	await _settle(0.3)
	var card := _top_card()
	if card == null:
		_soft(false, "%s: a pop-up card is open" % where)
		return
	var p := _dialog_problems(card.get_global_rect(), _view())
	_soft(p.is_empty(), "%s: the pop-up is a centred card %s" % [where, ", ".join(p)])


# ---- one size ----------------------------------------------------------------------
func _close_all() -> void:
	while kit.close_top():
		await _settle(0.05)
	while _stack_size() > 0:
		main.pop()
		await _settle(0.02)
	await _settle(0.04)


func _push(p: Control) -> void:
	main.set("_last_push_ms", -100000)   # pushes in a test come faster than a hand
	main.push(p)
	await _settle(0.05)


func _shell_checks(where: String) -> Array:
	var probs: Array = []
	var win := Rect2(Vector2.ZERO, _view())
	var sb := _sidebar()
	_soft(sb != null and sb.is_visible_in_tree(), "%s: a sidebar (%s or a node named %s)" % [where, "/".join(SIDEBAR_PROPS), "/".join(SIDEBAR_NAMES)])
	var st := _status_bar()
	var st_ok := st != null and st.is_visible_in_tree()
	if st_ok:
		var r := st.get_global_rect()
		st_ok = win.grow(1.0).encloses(r) and r.size.x >= win.size.x * 0.5 and (r.position.y <= 1.0 or r.end.y >= win.size.y - 1.0)
	_soft(st_ok, "%s: a status bar along the top or bottom edge (%s or a node named %s)" % [where, "/".join(STATUS_PROPS), "/".join(STATUS_NAMES)])
	var nav = main.get("_nav")
	var nav_on: bool = nav is Control and (nav as Control).is_visible_in_tree()
	_soft(not nav_on, "%s: no phone tab bar or rail" % where)
	var roots: Array = []
	if sb != null and sb.is_visible_in_tree():
		roots.append(sb)
	if st != null and st.is_visible_in_tree():
		roots.append(st)
	probs.append_array(_audit_nodes(where + " shell", roots, win))
	return probs


func _sections(where: String) -> Array:
	## Opens every section (from the sidebar when there is one) and audits it.
	var probs: Array = []
	var sb := _sidebar()
	var btns := _sidebar_buttons(sb)
	if btns.is_empty():
		for ti in NavBar.TABS.size():
			main.show_page(ti)
			probs.append_array(await _audit("%s tab %d" % [where, ti]))
		return probs
	var seen := {}
	var dead: Array = []
	for i in btns.size():
		var b: BaseButton = btns[i]
		if not is_instance_valid(b) or not b.is_visible_in_tree():
			continue
		await _close_all()
		var before := _sig()
		await _click(b.get_global_rect().get_center())
		var after := _sig()
		if after == before and i > 0:
			dead.append(_name(b))
		seen[_current()] = true
		probs.append_array(await _audit("%s section %d" % [where, i + 1]))
	var all_tabs := true
	for ti in NavBar.TABS.size():
		all_tabs = all_tabs and seen.has(ti)
	_soft(dead.is_empty() and all_tabs, "%s: each of the %d sidebar items opens a section, all five tabs among them %s" % [where, btns.size(), ", ".join(dead)])
	return probs


func _device(d: Dictionary) -> void:
	var where := "%s %dx%d@%s" % [d["name"], int(d["w"]), int(d["h"]), str(d.get("scale", 1))]
	var t0 := Time.get_ticks_msec()
	await _close_all()
	main.show_page(0)
	await _set_size(d)
	var v := _view()
	var want := Vector2(float(d["w"]), float(d["h"])) / float(d.get("scale", 1.0))
	_soft(absf(v.x - want.x) < 2.0 and absf(v.y - want.y) < 2.0, "%s: the window is %dx%d units (expected %dx%d)" % [where, int(v.x), int(v.y), int(want.x), int(want.y)])
	var probs: Array = []
	probs.append_array(_shell_checks(where))
	probs.append_array(await _sections(where))
	await _close_all()
	main.show_page(1)
	await _settle(0.05)
	var pill_seen := false
	for mk in [func(): return BusinessDetail.new("shop"), func(): return AssetDetail.new("coin", "SHIB"),
			func(): return load("res://scripts/settings_page.gd").new(), func(): return load("res://scripts/goals_page.gd").new(),
			func(): return load("res://scripts/casino_page.gd").new()]:
		var pg: Control = mk.call()
		var pname: String = main._screen_name(pg)   # before the push: a section page may take its place
		await _push(pg)
		probs.append_array(await _audit("%s %s" % [where, pname]))
		var bb = main.get("back_btn")
		if bb is Control and (bb as Control).is_visible_in_tree():
			pill_seen = true
		await _close_all()
	_soft(not pill_seen, "%s: no floating back pill on pushed pages" % where)
	TradeSheet.open("coin", "SHIB", "buy")
	probs.append_array(await _audit("%s trade sheet" % where))
	await _check_dialog("%s trade sheet" % where)
	await _close_all()
	kit.alert("Sell everything?", "A test question.", [{"text": "Sell", "style": "primary"}, {"text": "Keep", "style": "plain"}])
	await _check_dialog("%s alert" % where)
	await _close_all()
	for p in probs:
		print("  ", p)
	_soft(probs.is_empty(), "%s: nothing off screen, cut off or under %d units (%d problems, %.1f s)" % [where, int(MIN_CLICK), probs.size(), (Time.get_ticks_msec() - t0) / 1000.0])


# ---- once: hover, keys, wheel, resize, "not a mobile port" -----------------------------
func _dev(name: String) -> Dictionary:
	for d in devices:
		if d["name"] == name:
			return d
	return {}


func _hover_all() -> void:
	var d := _dev("desk-1440")
	await _close_all()
	await _set_size(d)
	var bad: Array = []
	var sb := _sidebar()
	if sb != null and sb.is_visible_in_tree():
		for x in await _hover_sweep("sidebar", [sb]):
			bad.append("sidebar '%s'" % x)
	for ti in NavBar.TABS.size():
		main.show_page(ti)
		await _settle(0.1)
		for x in await _hover_sweep("tab %d" % ti, _roots()):
			bad.append("tab %d '%s'" % [ti, x])
	main.show_page(1)
	await _push(BusinessDetail.new("shop"))
	for x in await _hover_sweep("company", _roots()):
		bad.append("company '%s'" % x)
	await _close_all()
	for x in bad.slice(0, 12):
		print("  no hover: ", x)
	_soft(bad.is_empty(), "1440x900: every button and row has a hover state (%d of %d without; %d not judged)" % [bad.size(), hovered_total, hover_unknown])


func _keys() -> void:
	await _close_all()
	await _set_size(_dev("desk-1920"))
	main.show_page(0)
	await _settle(0.1)
	# Esc: back from a pushed page.
	main.show_page(1)
	await _settle(0.1)
	await _push(BusinessDetail.new("shop"))
	var had := _stack_size()
	await _key(KEY_ESCAPE)
	_soft(had == 1 and _stack_size() == 0, "Esc goes back from a pushed page (%d pages open, then %d)" % [had, _stack_size()])
	# Esc: closes the pop-up only, then the page.
	await _push(BusinessDetail.new("shop"))
	TradeSheet.open("coin", "SHIB", "buy")
	await _settle(0.3)
	await _key(KEY_ESCAPE)
	_soft(not kit.has_open() and _stack_size() == 1, "Esc closes a pop-up and leaves the page under it open (pop-up %s, %d pages)" % [kit.has_open(), _stack_size()])
	await _close_all()
	# Number keys: 1 to 5 each show a different section; 1 is Earn.
	main.show_page(2)
	await _settle(0.2)
	var sigs: Array = []
	var cur: Array = []
	for k in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]:
		await _key(k)
		await _settle(0.3)   # past the tab debounce
		sigs.append(_sig())
		cur.append(_current())
	var distinct := {}
	for s in sigs:
		distinct[s] = true
	_soft(distinct.size() == 5 and cur[0] == 0, "number keys 1 to 5 switch sections, 1 is Earn (sections %s)" % str(cur))
	# Number keys while a pop-up is open must not switch the page under it.
	main.show_page(1)
	await _settle(0.3)
	TradeSheet.open("coin", "SHIB", "buy")
	await _settle(0.3)
	await _key(KEY_3)
	_soft(_current() == 1 and kit.has_open(), "a number key with a pop-up open changes nothing (section %d)" % _current())
	await _close_all()


func _wheel_check() -> void:
	await _close_all()
	await _set_size(_dev("desk-1024"))
	var sc: ScrollContainer = null
	for ti in [1, 2, 3, 4]:
		main.show_page(ti)
		await _settle(0.3)
		var s = main._pages[ti].get("scroll")
		if s is ScrollContainer and (s as ScrollContainer).is_visible_in_tree():
			var bar := (s as ScrollContainer).get_v_scroll_bar()
			if bar.max_value - bar.page > 120.0:
				sc = s
				break
	_soft(sc != null, "at 1024x640 a section is long enough to scroll")
	if sc == null:
		return
	sc.scroll_vertical = 0
	await _settle(0.1)
	var r := sc.get_global_rect()
	await _wheel(r.position + r.size * Vector2(0.5, 0.4), true, 4)
	await _settle(0.3)
	var down := sc.scroll_vertical
	await _wheel(r.position + r.size * Vector2(0.5, 0.4), false, 4)
	await _settle(0.3)
	_soft(down > 20 and sc.scroll_vertical < down, "the mouse wheel scrolls a list down and back up (%d, then %d)" % [down, sc.scroll_vertical])


func _resize() -> void:
	## 1920x1080 to the smallest window and back: the same page stays open at
	## the same scroll. Uses the first long page that still scrolls at 1920.
	await _close_all()
	await _set_size(_dev("desk-1920"))
	main.show_page(4)
	await _settle(0.2)
	var pg: Control = null
	var sc: ScrollContainer = null
	for path in ["achievements_page", "stats_page", "goals_page", "records_page", "settings_page"]:
		var p: Control = load("res://scripts/%s.gd" % path).new()
		await _push(p)
		await _settle(0.2)
		if not is_instance_valid(p):
			continue   # the desktop shows it as a section instead
		var s = p.get("scroll")
		if s is ScrollContainer:
			var bar := (s as ScrollContainer).get_v_scroll_bar()
			if bar.max_value - bar.page >= 150.0:
				pg = p
				sc = s
				break
		await _close_all()
	# Pages may fit a desktop window one day: then there is no scroll to keep.
	_soft(sc != null, "a pushed page scrolls at 1920x1080 (for the resize check)")
	if sc == null:
		await _close_all()
		return
	sc.scroll_vertical = 150
	await _settle()
	var at := float(sc.scroll_vertical)
	_soft(at > 100.0, "scrolled the page down (%d)" % int(at))
	for name in ["desk-1024", "desk-1920"]:
		var d := _dev(name)
		await _set_size(d)
		await _settle(0.2)
		var st = main.get("_stack")
		_soft(is_instance_valid(pg) and st is Array and not (st as Array).is_empty() and (st as Array).back() == pg, "after %s: the same page is open" % name)
	_soft(is_instance_valid(sc) and absf(sc.scroll_vertical - at) <= 80.0, "1920 to 1024 and back: scroll kept (%d vs %d)" % [sc.scroll_vertical if is_instance_valid(sc) else -1, int(at)])
	await _close_all()


func _not_a_port() -> void:
	await _close_all()
	# A typical game, not the rich one: owning every share and coin leaves
	# Invest's Market column empty, and the page is one column for that reason.
	var k := 0
	for st in Data.STOCKS:
		if k % 2 == 0:
			g.sell_asset("share", st[0], 1.0)
		k += 1
	k = 0
	for c in Data.COINS:
		if k % 2 == 0:
			g.sell_asset("coin", c[0], 1.0)
		k += 1
	g.recalc()
	await _set_size(_dev("desk-1920"))
	var v := _view()
	var bad: Array = []
	for ti in NavBar.TABS.size():
		main.show_page(ti)
		await _settle(0.3)
		var p := _port_problems(_page_rects(), v)
		if not p.is_empty():
			bad.append("%s: %s" % [NavBar.TABS[ti][1], "; ".join(p)])
	for x in bad:
		print("  ", x)
	_soft(bad.is_empty(), "1920x1080 is not a mobile port: every section uses the width (%d of %d look like a phone column)" % [bad.size(), NavBar.TABS.size()])


func _min_window() -> void:
	if DisplayServer.get_name() == "headless":
		print("NOTE  the smallest window size can't be read without a display (DisplayServer.window_set_min_size)")
		return
	var m := Vector2(root.min_size).max(Vector2(DisplayServer.window_get_min_size()))
	_soft(m.x >= MIN_WINDOW.x - 1.0 and m.y >= MIN_WINDOW.y - 1.0, "the window can't shrink below %dx%d (min size %dx%d)" % [int(MIN_WINDOW.x), int(MIN_WINDOW.y), int(m.x), int(m.y)])


# ---- self-checks: each detector catches what it claims to (always strict) ------------
func _self_checks() -> void:
	await _close_all()
	await _set_size(_dev("desk-1920"))
	main.show_page(0)
	await _settle()
	var v := _view()
	var page: Control = main._pages[0]
	var small := UI.flat_button()
	small.position = Vector2(100, 200)
	small.size = Vector2(20, 20)
	page.add_child(small)
	var off := Button.new()
	off.text = "Far away"
	off.position = Vector2(v.x + 40.0, 260)
	off.custom_minimum_size = Vector2(120, 40)
	page.add_child(off)
	var probs: Array = await _audit("probe")
	var joined := "\n".join(probs)
	_ok(joined.contains("click target 20x20"), "the audit catches a 20 unit button")
	_ok(joined.contains("off the area 'Far away'"), "the audit catches a button off the window")
	# Hover: a bare flat button has none; a styled one and a scripted one do.
	var bare := UI.flat_button()
	bare.position = Vector2(300, 300)
	bare.size = Vector2(120, 40)
	page.add_child(bare)
	var styled := Button.new()
	styled.text = "Styled"
	styled.position = Vector2(300, 360)
	styled.size = Vector2(120, 40)
	styled.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.05), 8))
	styled.add_theme_stylebox_override("hover", UI.box(Color(1, 1, 1, 0.12), 8))
	styled.add_theme_color_override("font_hover_color", styled.get_theme_color("font_color"))
	page.add_child(styled)
	var scripted := UI.flat_button()
	scripted.position = Vector2(300, 420)
	scripted.size = Vector2(120, 40)
	var glow := ColorRect.new()
	glow.color = Color(1, 1, 1, 0.0)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scripted.add_child(glow)
	scripted.mouse_entered.connect(func(): glow.color.a = 0.08)
	scripted.mouse_exited.connect(func(): glow.color.a = 0.0)
	page.add_child(scripted)
	await _settle()
	_ok((await _has_hover(bare)) == 0, "the hover check catches a button with no hover state")
	_ok((await _has_hover(styled)) == 1, "the hover check sees a hover style")
	_ok((await _has_hover(scripted)) == 1, "the hover check sees a hover drawn on mouse_entered")
	for n in [small, off, bare, styled, scripted]:
		n.queue_free()
	await _settle()
	# Pop-ups: centred passes, a bottom sheet and an off-centre card don't.
	_ok(_dialog_problems(Rect2(Vector2(700, 340), Vector2(520, 400)), v).is_empty(), "a centred card passes the pop-up check")
	_ok(not _dialog_problems(Rect2(Vector2(16, v.y - 420), Vector2(v.x - 32, 420)), v).is_empty(), "the pop-up check catches a sheet attached to the bottom")
	_ok(not _dialog_problems(Rect2(Vector2(80, 340), Vector2(520, 400)), v).is_empty(), "the pop-up check catches an off-centre card")
	# Not a mobile port: one 400 wide column fails; two wide columns pass.
	var phone: Array = []
	var desk: Array = []
	for i in 12:
		phone.append(Rect2(Vector2(760, 80 + i * 70), Vector2(400, 56)))
		desk.append(Rect2(Vector2(240, 80 + i * 70), Vector2(760, 56)))
		desk.append(Rect2(Vector2(1040, 80 + i * 70), Vector2(820, 56)))
	_ok(not _port_problems(phone, v).is_empty(), "the mobile-port check catches one 400 unit column at 1920")
	_ok(_port_problems(desk, v).is_empty(), "the mobile-port check passes two wide columns")
	var uneven: Array = []   # a short card on the left, a long list on the right (Invest)
	for i in 3:
		uneven.append(Rect2(Vector2(430, 120 + i * 60), Vector2(600, 48)))
	for i in 24:
		uneven.append(Rect2(Vector2(1060, 120 + i * 40), Vector2(620, 36)))
	_ok(_port_problems(uneven, v).is_empty(), "the mobile-port check passes a short column beside a long one")
	var lone := phone.duplicate()
	lone.append(Rect2(Vector2(240, 40), Vector2(1600, 24)))   # one full-width line over a phone column
	_ok(not _port_problems(lone, v).is_empty(), "one wide line over a phone column is still a phone column")


func _load_devices() -> void:
	var f := FileAccess.open("res://tests/devices.json", FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f != null else null
	var all: Array = data["devices"] if data is Dictionary else []
	devices = all.filter(func(d): return String(d.get("group", "")) == "desktop")
	var names := devices.map(func(d): return String(d["name"]))
	var need := ["desk-1024", "desk-1440", "desk-1920"]
	_ok(devices.size() >= 7 and need.all(func(n): return names.has(n)), "the desktop sizes load (%d: %s)" % [devices.size(), ", ".join(names)])


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	Engine.max_fps = 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.get_slice("=", 1).split(","))
	g = root.get_node("Game")
	kit = root.get_node("Kit")
	_ok(bool(kit.desktop), "Kit.desktop is on (run with -- --desktop)")
	if not bool(kit.desktop):
		print("Failures: ", fails)
		quit(1)
		return
	_load_devices()
	if devices.is_empty():
		print("Failures: ", fails)
		quit(1)
		return
	root.size = Vector2i(1440, 900)
	g.reset_game(true)
	g.ui["guide_done"] = true
	g.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _settle(0.8)
	# A rich, late game: long names and big numbers everywhere (like devices_test).
	g.cash = 4.56789e15
	for b in Data.BUSINESSES:
		g.open_business(b["id"], Data.business(b["id"])["names"][0])
		g.biz[b["id"]]["units"] = g.capacity(b["id"]) - 3
		g.biz[b["id"]]["stage"] = 6
	g.hire_manager("shop")
	for s in Data.STOCKS:
		g.buy_asset("share", s[0], 3.3e11)
	for c in Data.COINS:
		g.buy_asset("coin", c[0], 3.3e11)
	for i in Data.PROPERTIES.size():
		g.buy_property(i)
	for nid in ["u_casino", "u_tables", "u_frontier", "u_isles", "u_relics"]:
		g.grant_node(nid)
	g.cash = 4.56789e15
	g.buy_chips(9.87654e12)
	g.deposit(1.23456e13)
	g.buy_miner()
	g.counters["rivals"] = float(Data.RIVALS.size())
	g.streak_unseen = []
	g.away_unseen = false
	g.recalc()
	await _close_all()
	_min_window()
	await _self_checks()
	for d in devices:
		if not only.is_empty() and not only.has(d["name"]):
			continue
		await _device(d)
		ran += 1
	# Once, whatever --only says (about 20 s).
	await _hover_all()
	await _keys()
	await _wheel_check()
	await _resize()
	await _not_a_port()
	_ok(checked > 150 * maxi(1, ran), "the audit looked at enough text and buttons (%d on %d sizes)" % [checked, ran])
	if kit.get("ui_scale") != null:
		kit.set("ui_scale", 1.0)
	kit.set_dp_scale(0.0)
	print("Warnings: %d (desktop layout; they fail once DESK_STRICT is on)" % warns)
	print("Time: %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	print("Failures: ", fails)
	quit(1 if fails > 0 else 0)
