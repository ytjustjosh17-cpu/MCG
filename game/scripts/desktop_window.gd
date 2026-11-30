class_name DeskWindow
extends Node
## The PC window (Kit.desktop only): a sensible first size, a minimum size,
## size, place and maximised remembered on this computer, F11 for full
## screen, and the UI scale (from the screen's DPI and size, or Settings >
## Display).
## Kept in user://window.cfg, never in the save: it belongs to the computer,
## not the game.
## Tests and renders (`--desktop` without the export feature) leave the
## window alone and never read or write the file.

const CFG := "user://window.cfg"
const MIN_UNITS := Vector2(1024, 640)    # the smallest window, in units at the UI scale
const FIRST_MAX := Vector2(1600, 1000)   # a first start never opens bigger than this (units)
const SCALES := [0.0, 1.0, 1.25, 1.5, 1.75, 2.0]   # Settings > Display > UI scale (0 = automatic)

var managed := false      # this run owns the real window (not a test or a render)
var _cfg := ConfigFile.new()
var _last := {}
var _poll := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Only the real PC build (export feature "desktop") or `--manage-window`
	# after `--` touches the window; `--desktop` renders and tests don't.
	var own := OS.has_feature("desktop") or OS.get_cmdline_user_args().has("--manage-window")
	managed = own and DisplayServer.get_name() != "headless"
	if managed:
		_cfg.load(CFG)
		_place_window.call_deferred()


func scale_pref() -> float:
	## The chosen UI scale: 0 = automatic. `--ui-scale=1.5` after `--` wins
	## (renders use it, so pictures don't depend on the machine).
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--ui-scale="):
			return clampf(String(a).get_slice("=", 1).to_float(), 0.0, 3.0)
	if not managed:
		return 1.0
	return float(_cfg.get_value("display", "ui_scale", 0.0))


func scale_now() -> float:
	## Pixels per unit before Text size.
	var v := scale_pref()
	return v if v > 0.0 else auto_scale()


static func auto_scale() -> float:
	## From the screen (never the window, so a resize never rescales): the
	## larger of its DPI scale and its size scale. Windows reports 96 dpi at
	## 100%, 144 at 150%, 192 at 200%; macOS gives its own scale. A big screen
	## at 100% (2560 x 1440, 3840 x 2160) grows the UI too, so the page fills
	## it instead of stopping two thirds across.
	var scr := DisplayServer.window_get_current_screen()
	var dpi_k := 1.0
	if OS.has_feature("macos"):
		dpi_k = DisplayServer.screen_get_scale(scr)
	else:
		var dpi := DisplayServer.screen_get_dpi(scr)
		if dpi >= 72:
			dpi_k = float(dpi) / 96.0
	return scale_for_screen(dpi_k, Vector2(DisplayServer.screen_get_size(scr)))


static func scale_for_screen(dpi_k: float, screen: Vector2) -> float:
	## The automatic UI scale for a screen of `screen` pixels whose DPI gives
	## `dpi_k`: the DPI scale rounded to a quarter, or the screen's size over
	## 1920 x 1080 floored to a quarter, whichever is larger; 1.0 to 2.5.
	## 1920 x 1080 and 1366 x 768 give 1.0, 2560 x 1440 1.25, 3840 x 2160 2.0.
	var size_k := 1.0
	if screen.x > 0.0 and screen.y > 0.0:
		size_k = floorf(minf(screen.x / 1920.0, screen.y / 1080.0) * 4.0 + 0.001) / 4.0
	return clampf(maxf(snappedf(dpi_k, 0.25), size_k), 1.0, 2.5)


func set_ui_scale(v: float) -> void:
	_cfg.set_value("display", "ui_scale", v)
	_save()
	if managed:
		_apply_min_size.call_deferred()


func is_fullscreen() -> bool:
	var m := DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if is_fullscreen():
		var back := DisplayServer.WINDOW_MODE_MAXIMIZED if bool(_cfg.get_value("window", "maximised", false)) else DisplayServer.WINDOW_MODE_WINDOWED
		DisplayServer.window_set_mode(back)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_cfg.set_value("window", "fullscreen", is_fullscreen())
	_save()


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and (k.keycode == KEY_F11 or (k.keycode == KEY_ENTER and k.alt_pressed)):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()


func _usable() -> Rect2i:
	return DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())


func _apply_min_size() -> void:
	var area := _usable()
	var k := scale_now()
	var want := Vector2i((MIN_UNITS * k).round())
	DisplayServer.window_set_min_size(Vector2i(mini(want.x, area.size.x), mini(want.y, area.size.y)))


func _place_window() -> void:
	DisplayServer.window_set_title("Sol")
	_apply_min_size()
	var area := _usable()
	var sz: Vector2i = _cfg.get_value("window", "size", Vector2i.ZERO)
	var pos: Vector2i = _cfg.get_value("window", "position", Vector2i(-99999, -99999))
	if sz.x < 200 or sz.y < 200:
		# First start: 80% of the screen, no bigger than FIRST_MAX units, centred.
		var k := scale_now()
		var most := Vector2i((FIRST_MAX * k).round())
		sz = Vector2i(mini(int(area.size.x * 0.8), most.x), mini(int(area.size.y * 0.8), most.y))
		pos = area.position + (area.size - sz) / 2
	sz = Vector2i(mini(sz.x, area.size.x), mini(sz.y, area.size.y))
	# A saved place on a screen that is gone (a laptop off its monitor): centre it.
	var on_screen := false
	for i in DisplayServer.get_screen_count():
		if DisplayServer.screen_get_usable_rect(i).grow(-40).has_point(pos + Vector2i(80, 20)):
			on_screen = true
	if not on_screen:
		pos = area.position + (area.size - sz) / 2
	DisplayServer.window_set_size(sz)
	DisplayServer.window_set_position(pos)
	if bool(_cfg.get_value("window", "fullscreen", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif bool(_cfg.get_value("window", "maximised", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	_last = _state()


func _state() -> Dictionary:
	var m := DisplayServer.window_get_mode()
	return {"mode": m, "size": DisplayServer.window_get_size(), "pos": DisplayServer.window_get_position()}


func _process(delta: float) -> void:
	## Twice a second: remember a moved, resized or maximised window.
	if not managed:
		return
	_poll += delta
	if _poll < 0.5:
		return
	_poll = 0.0
	var st := _state()
	if st == _last:
		return
	_last = st
	_remember(st)


func _remember(st: Dictionary) -> void:
	var m: int = st["mode"]
	var full := m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	_cfg.set_value("window", "fullscreen", full)
	if not full:
		_cfg.set_value("window", "maximised", m == DisplayServer.WINDOW_MODE_MAXIMIZED)
	if m == DisplayServer.WINDOW_MODE_WINDOWED:
		_cfg.set_value("window", "size", st["size"])
		_cfg.set_value("window", "position", st["pos"])
	_save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and managed:
		_remember(_state())


func _save() -> void:
	if managed:
		_cfg.save(CFG)
