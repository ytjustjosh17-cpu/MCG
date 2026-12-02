class_name SettingsPage
extends Page
## Settings, pushed from Profile: feel, pop-ups, updates, help, backup and reset.

const VOLUMES := [[0.0, "Off"], [0.25, "Low"], [0.5, "Medium"], [1.0, "High"]]

var _vib: Switch
var _tap_vib: Switch
var _sw_rows: Array = []   # [switch, row, title]: each switch row says On or Off in words
var _motion: Switch
var _news: Switch
var _awake: Switch
var _rotate: Switch
var _sound_row: Row
var _text_row: Row
var _sci: Switch
var _upd_row: Row
var _auto_upd: Switch      # desktop: Update automatically (window.cfg)
var _report_row: Row
var _checking := false
var _storage := ""
var _about_l := {}           # desktop: the About panel's values
var _desk := false          # the desktop layout (Kit.desktop)
var _smart: SmartSpendForm  # what Spend smart may buy and how much


func _init() -> void:
	super("Settings", true)
	compact_title_land = true   # landscape: a smaller title, so the rows start sooner


func build() -> void:
	if Kit.desktop:
		_build_desk()
		return
	# On/off settings use switches; rows with a chevron open a choice.
	section("Play")
	var st := card()
	_sound_row = _row(st, "sound", true)
	_sound_row.pressed.connect(_on_sound)
	separator(st, 50)
	# How it feels, together: buzz for buys and errors, a separate (lighter,
	# off unless chosen) buzz for tower taps, and Less motion.
	_vib = _switch_row(st, "vibrate", "Buzz", Game.vibrate, func(on: bool):
		Game.vibrate = on)
	separator(st, 50)
	_tap_vib = _switch_row(st, "vibrate", "Tap buzz", Kit.tap_buzz_on(), func(on: bool):
		Game.ui["tap_buzz"] = on
		if on:
			Kit.tap_buzz())
	separator(st, 50)
	_motion = _switch_row(st, "sparkle", "Less motion", Game.reduce_motion, func(on: bool):
		Game.reduce_motion = on)
	separator(st, 50)
	# Two choices is a switch, not a sheet.
	_sci = _switch_row(st, "hash", "Scientific numbers", Game.sci, func(on: bool):
		Game.sci = on
		Game.ui["sci"] = on
		Game.flush_changes())
	separator(st, 50)
	# Deals never pop up (they wait on Business); only news can.
	_news = _switch_row(st, "news", "News pop-ups", not bool(Game.ui.get("news_quiet", false)), func(on: bool):
		Game.ui["news_quiet"] = not on)
	separator(st, 50)
	_awake = _switch_row(st, "clock", "Keep screen on", bool(Game.ui.get("keep_awake", false)), func(on: bool):
		Game.ui["keep_awake"] = on
		DisplayServer.screen_set_keep_on(on))
	separator(st, 50)
	_rotate = _switch_row(st, "update", "Auto-rotate", bool(Game.ui.get("rotate", true)), func(on: bool):
		Game.ui["rotate"] = on
		Kit.apply_rotation_setting())
	separator(st, 50)
	# Bigger text makes everything bigger, the same on every screen.
	_text_row = _row(st, "list", true)
	_text_row.pressed.connect(_on_text_size)

	# What the Spend button on Earn may buy, and how much each press spends.
	section("Smart spend")
	_smart = SmartSpendForm.new(Game.smart_spend, true, true)
	card().add_child(_smart)

	section("Game")
	var hc := card()
	_upd_row = _row(hc, "update", true)
	_upd_row.pressed.connect(_check_updates)
	separator(hc, 50)
	_report_row = _row(hc, "bug", true)
	_report_row.pressed.connect(_on_report)
	separator(hc, 50)
	var bk := _row(hc, "copy", true)
	bk.set_texts("Backup")
	bk.pressed.connect(_on_backup_menu)
	separator(hc, 50)
	var gd := _row(hc, "info", true)
	gd.set_texts("Replay guide")
	gd.pressed.connect(func():
		Kit.tick()
		Guide.replay()
		# Back to Earn, where the guide starts.
		var m: Node = self
		while m != null and m.get("_pages") == null:
			m = m.get_parent()
		if m != null:
			m.show_page(0)
			Guide.maybe_start(m))
	_storage = GameLog.bytes(GameLog.storage_used())
	Updater.state_changed.connect(_on_update_state)
	Updater.check_finished.connect(_on_check_finished)

	# Reset: a quiet row of its own, with a confirm. Never next to the rest.
	_reset_row(card())


func _reset_row(rc: Control) -> void:
	var reset := _row(rc, "trash", false)
	reset.set_texts("Reset game")
	reset.title_l.add_theme_color_override("font_color", UI.DOWN)
	(reset.lead as Icon).set_style(UI.DOWN)
	reset.pressed.connect(_on_reset)


func _row(parent: Control, icon: String, chevron: bool) -> Row:
	var r := Row.new(icon, "", chevron)
	if _desk:
		# A computer: every row the same height, switch or chevron, so the
		# panels keep one rhythm.
		r.set_meta("fixed_h", true)
		r.custom_minimum_size.y = Kit.row_h(true)
	parent.add_child(r)
	return r


const SWITCH_WORD_MIN := 300.0   # a switch row narrower than this drops its "On"/"Off" word


func _switch_row(parent: Control, icon: String, title: String, start: bool, apply: Callable) -> Switch:
	## A row with a switch at the end; a tap anywhere on the row (switch
	## included) flips it.
	var r := _row(parent, icon, false)
	r.set_texts(title, "", _on_off(start))
	var sw := Switch.new(start)   # built in its real state: no slide on open
	if _desk:
		sw.custom_minimum_size = Vector2(56, Kit.ctrl_h())   # the 31 px track, not a 48 px finger target
	_sw_rows.append([sw, r, title])
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r._h.add_child(sw)
	# On a very narrow screen (a fold's cover) the switch alone shows On or
	# Off and the title may wrap; phones keep the word on one line.
	r.resized.connect(func():
		var show := r.size.x >= SWITCH_WORD_MIN
		if r.value_l.visible != show:
			r.value_l.visible = show
			# and a long title may take two lines
			r.title_l.autowrap_mode = TextServer.AUTOWRAP_OFF if show else TextServer.AUTOWRAP_WORD_SMART
			r.title_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if show else TextServer.OVERRUN_NO_TRIMMING)
	# The row takes the tap (Kit lets button presses pass to parents, so a
	# live switch inside a live row would flip twice).
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.pressed.connect(func():
		sw.set_on(not sw.on)
		r.set_texts(title, "", _on_off(sw.on))
		Kit.haptic("selection")
		apply.call(sw.on)
		Game.save_game())
	return sw


func refresh() -> void:
	if _desk:
		_refresh_desk()
		return
	if _vib == null:
		return
	if _smart != null:
		_smart.sync(Game.smart_spend)
	_sound_row.set_texts("Sound", "", _vol_label())
	_text_row.set_texts("Text size", "", _text_label())
	_sync(_sci, Game.sci)
	_sync(_vib, Game.vibrate)
	_sync(_tap_vib, Kit.tap_buzz_on())
	_sync(_motion, Game.reduce_motion)
	_sync(_news, not bool(Game.ui.get("news_quiet", false)))
	_sync(_awake, bool(Game.ui.get("keep_awake", false)))
	_sync(_rotate, bool(Game.ui.get("rotate", true)))
	_upd_row.set_texts("Updates", "", "Update ready" if Updater.has_update() else "Up to date")
	_report_row.set_texts("Report a problem")
	for e in _sw_rows:
		var v := _on_off((e[0] as Switch).on)
		if (e[1] as Row).value_l.text != v:
			(e[1] as Row).set_texts(String(e[2]), "", v)


static func _on_off(on: bool) -> String:
	return "On" if on else "Off"


static func _sync(sw: Switch, v: bool) -> void:
	if sw.on != v:
		sw.set_on(v)


static func _vol_label() -> String:
	var v := float(Game.ui.get("vol", 0.5))
	var best: Array = VOLUMES[0]
	for o in VOLUMES:
		if absf(float(o[0]) - v) < absf(float(best[0]) - v):
			best = o
	return best[1]


func _on_sound() -> void:
	if _desk:
		return   # a computer has a slider for each volume, no sheet
	Kit.tick()
	var cur := 0
	for i in range(VOLUMES.size()):
		if VOLUMES[i][1] == _vol_label():
			cur = i
	_seg_sheet("Sound", VOLUMES, cur, func(v):
		Game.ui["vol"] = float(v)
		Kit.sound("buy"))


static func _text_label() -> String:
	var v := Kit.text_scale()
	var best: Array = Kit.TEXT_SIZES[1]
	for o in Kit.TEXT_SIZES:
		if absf(float(o[0]) - v) < absf(float(best[0]) - v):
			best = o
	return best[1]


func _on_text_size() -> void:
	Kit.tick()
	var cur := 1
	for i in range(Kit.TEXT_SIZES.size()):
		if Kit.TEXT_SIZES[i][1] == _text_label():
			cur = i
	_seg_sheet("Text size", Kit.TEXT_SIZES, cur, func(v):
		Game.ui["text_size"] = float(v)
		Kit.relayout())


func _seg_sheet(title: String, options: Array, cur: int, apply: Callable) -> void:
	## A short choice (2 to 4 options) as one segmented control; it applies
	## at once, so the sheet only needs Done.
	var labels: Array = []
	for o in options:
		labels.append(String(o[1]))
	var seg := Segmented.new(labels)
	seg.select(cur)
	seg.changed.connect(func(i: int):
		apply.call(options[i][0])
		Game.save_game()
		refresh())
	Kit.sheet(title, "", [{"text": "Done", "style": "primary"}], true, seg)


func _on_update_state() -> void:
	if is_inside_tree():
		refresh()


func _on_check_finished(found: bool) -> void:
	if _checking and not found:
		Kit.toast("Up to date")
	_checking = false
	if is_inside_tree():
		refresh()


func _check_updates() -> void:
	Kit.tick()
	if not OS.has_feature("android") and not OS.has_feature("desktop"):
		Kit.toast("Updates are checked on your phone")
		return
	_checking = true
	Kit.toast("Checking…")
	Updater.check(true)


func _on_report() -> void:
	Kit.tick()
	GameLog.copy_report()
	_storage = GameLog.bytes(GameLog.storage_used())
	Kit.sheet("Report a problem", "Copied a %s log. Paste it to Claude and say what went wrong." % _storage, [
		{"text": "Done", "style": "primary"},
	])
	refresh()


func _on_backup_menu() -> void:
	Kit.tick()
	Kit.pick("Backup", [["copy", "Copy code", Icon.new("copy", UI.TEXT, 22.0)], ["paste", "Paste code", Icon.new("download", UI.TEXT, 22.0)]], "", func(v):
		if v == "copy":
			_on_backup()
		else:
			_on_restore(), "Your game as one code. Pasting one replaces this game.")


func _on_backup() -> void:
	Game.save_game()
	DisplayServer.clipboard_set(Game.backup_code())
	Kit.haptic("success")
	Kit.sheet("Backup", "Copied. Keep it in Notes.", [
		{"text": "Done", "style": "primary"},
	])


func _on_restore() -> void:
	var code := DisplayServer.clipboard_get().strip_edges()
	if not code.begins_with(Game.BACKUP_PREFIX):
		Kit.haptic("error")
		Kit.sheet("No code found", "Copy your code first. It starts with SOL1.", [
			{"text": "OK", "style": "primary"},
		])
		return
	Kit.alert("Restore?", "Replaces your progress.", [
		{"text": "Cancel", "style": "secondary"},
		{"text": "Restore", "style": "primary", "call": func():
			if Game.restore_code(code):
				Kit.haptic("success")
				Kit.toast("Progress restored", true)
			else:
				Kit.haptic("error")
				Kit.toast(Game.restore_error if Game.restore_error != "" else "That code didn't work")},
	])


func _on_reset() -> void:
	Kit.alert("Reset?", "Deletes all progress. Can't undo.", [
		{"text": "Keep", "style": "primary"},
		{"text": "Reset", "style": "secondary", "call": func():
			Game.reset_game()
			Kit.toast("Fresh start")},
	])


# ---- desktop (Kit.desktop) -----------------------------------------------------
# Two columns: Display (sizes with a preview) and Graphics on the left;
# Sound, Game data, Keys and About on the right. Phone-only rows (buzz, keep
# screen on, auto-rotate) don't show on a computer. Sizes and Graphics are
# kept on this computer (user://window.cfg), never in the save.

const KEYS := [
	["1 to 9", "Earn, Business, Goals, Shares, Property, Crypto, Bank, Items, Achievements"],
	["Ctrl+,", "Settings"],
	["Esc", "Back, or close a window"],
	["Mouse back", "Back"],
	["Enter", "The window's main button"],
	["Tab", "Move between a window's buttons"],
	["F11", "Full screen"],
]
const MODE_NAMES := {"windowed": "Windowed", "borderless": "Borderless full screen", "fullscreen": "Full screen"}

var _auto_sw: Switch
var _scale_sl: DeskSlider
var _scale_v: Label
var _text_sl: DeskSlider
var _text_v: Label
var _prev_fig: Label
var _prev_line: Label
var _prev_cap: Label
var _fps_row: Row
var _mode_row: Row
var _fx_row: Row
var _vsync_sw: Switch
var _showfps_sw: Switch
var _screen_row: Row
var _res_row: Row
var _vol_sl := {}   # Game.ui key -> [DeskSlider, its value label]
## Settings > Sound on a computer: [Game.ui key, name, node name, the sound
## played to try it]. The master is the phone's one volume.
const VOL_SLIDERS := [["vol", "Master volume", "VolMaster", "buy"], ["vol_fx", "Effects", "VolEffects", "buy"],
	["vol_ui", "Interface clicks", "VolInterface", "tap"]]


func _build_desk() -> void:
	_desk = true
	var cols := TwoCol.new(1.0, 1.0, 16)
	body.add_child(cols)
	var disp := DeskPanel.new("Display", true)
	disp.name = "Display"
	disp.body.add_theme_constant_override("separation", 0)   # rows 44 apart, one rhythm
	cols.left.add_child(disp)
	# Which screen (only with two or more), then the resolution.
	_screen_row = _row(disp.body, "copy", true)   # two screens
	_screen_row.name = "Monitor"
	_screen_row.pressed.connect(_on_screen)
	_res_row = _row(disp.body, "corners-out", true)
	_res_row.name = "Resolution"
	_res_row.pressed.connect(_on_resolution)
	_auto_sw = _switch_row(disp.body, "magnifying-glass-plus", "Automatic interface size", _scale_pref() <= 0.0, func(on: bool):
		Kit.set_ui_scale(0.0 if on else snappedf(DeskWindow.auto_scale(), 0.05))
		refresh())
	_scale_v = UI.label("", Kit.fs_body(), UI.sub())
	_scale_sl = _slider_row(disp.body, "Interface size", _scale_v, DeskWindow.SCALE_MIN, DeskWindow.SCALE_MAX, Kit.ui_scale)
	_scale_sl.name = "InterfaceSize"
	_scale_sl.moved.connect(func(_v: float): _preview())
	_scale_sl.committed.connect(func(v: float):
		Kit.set_ui_scale(v)
		refresh())
	_text_v = UI.label("", Kit.fs_body(), UI.sub())
	_text_sl = _slider_row(disp.body, "Text size", _text_v, DeskWindow.TEXT_MIN, DeskWindow.TEXT_MAX, Kit.text_scale())
	_text_sl.name = "TextSize"
	_text_sl.moved.connect(func(_v: float): _preview())
	_text_sl.committed.connect(func(v: float):
		Kit.set_text_scale(v)
		refresh())
	_build_preview(disp.body)
	_motion = _switch_row(disp.body, "sparkle", "Less motion", Game.reduce_motion, func(on: bool):
		Game.reduce_motion = on)
	_sci = _switch_row(disp.body, "hash", "Scientific numbers", Game.sci, func(on: bool):
		Game.sci = on
		Game.ui["sci"] = on
		Game.flush_changes())
	# News only ever comes as a small note in the corner, never a window
	# that stops play: say so in its name.
	_news = _switch_row(disp.body, "news", "News toasts", not bool(Game.ui.get("news_quiet", false)), func(on: bool):
		Game.ui["news_quiet"] = not on)

	var gfx := DeskPanel.new("Graphics", true)
	gfx.name = "Graphics"
	gfx.body.add_theme_constant_override("separation", 0)
	cols.left.add_child(gfx)
	_fps_row = _row(gfx.body, "gauge", true)
	_fps_row.name = "FrameRate"
	_fps_row.pressed.connect(_on_fps)
	_vsync_sw = _switch_row(gfx.body, "cpu", "VSync", _win_bool("vsync", true), func(on: bool):
		if Kit.window != null:
			Kit.window.set_vsync(on))
	_mode_row = _row(gfx.body, "corners-out", true)
	_mode_row.name = "WindowMode"
	_mode_row.pressed.connect(_on_mode)
	_showfps_sw = _switch_row(gfx.body, "stats", "Show FPS", _win_bool("show_fps", false), func(on: bool):
		if Kit.window != null:
			Kit.window.set_show_fps(on))
	_fx_row = _row(gfx.body, "fire", true)
	_fx_row.name = "Effects"
	_fx_row.pressed.connect(_on_fx)
	Kit.graphics_changed.connect(func():
		if is_inside_tree():
			refresh())

	# Smart spend: what the Spend smart button on Earn may buy.
	var ssp := DeskPanel.new("Smart spend", true)
	ssp.name = "SmartSpend"
	ssp.body.add_theme_constant_override("separation", 0)
	cols.left.add_child(ssp)
	_smart = SmartSpendForm.new(Game.smart_spend, true, true)
	ssp.body.add_child(_smart)

	# Sound: the master and the two kinds of sound (the game has no music).
	var snd := DeskPanel.new("Sound", true)
	snd.name = "Sound"
	snd.body.add_theme_constant_override("separation", 0)   # rows 44 apart, one rhythm
	cols.right.add_child(snd)
	_vol_sl = {}
	for v in VOL_SLIDERS:
		var key := String(v[0])
		var vl := UI.label("", Kit.fs_body(), UI.sub())
		var sl := _slider_row(snd.body, String(v[1]), vl, 0.0, 1.0, _vol(key))
		sl.name = String(v[2])
		sl.moved.connect(func(x: float): vl.text = _vol_pct(x))
		sl.committed.connect(func(x: float):
			Game.ui[key] = x
			Game.save_game()
			Kit.sound(String(v[3]))
			refresh())
		_vol_sl[key] = [sl, vl]

	var data := DeskPanel.new("Game data", true)
	data.body.add_theme_constant_override("separation", 0)   # rows 44 apart, one rhythm
	cols.right.add_child(data)
	_upd_row = _row(data.body, "update", true)
	_upd_row.pressed.connect(_check_updates)
	# On: a new version downloads by itself and goes in when Sol closes.
	_auto_upd = _switch_row(data.body, "download", "Update automatically", _win_bool("auto_update", true), func(on: bool):
		if Kit.window != null:
			Kit.window.set_auto_update(on))
	_auto_upd.name = "AutoUpdate"
	_report_row = _row(data.body, "bug", true)
	_report_row.pressed.connect(_on_report)
	var bk := _row(data.body, "copy", true)
	bk.set_texts("Backup")
	bk.pressed.connect(_on_backup_menu)
	var gd := _row(data.body, "info", true)
	gd.set_texts("Replay guide")
	gd.pressed.connect(func():
		Kit.tick()
		Guide.replay()
		var m: Node = self
		while m != null and m.get("_pages") == null:
			m = m.get_parent()
		if m != null:
			m.show_page(0)
			Guide.maybe_start(m))
	_storage = GameLog.bytes(GameLog.storage_used())
	Updater.state_changed.connect(_on_update_state)
	Updater.check_finished.connect(_on_check_finished)

	var keys := DeskPanel.new("Keys")
	cols.right.add_child(keys)
	var list: Array = KEYS.duplicate()
	if Game.has_method("key_tap"):
		list.insert(5, ["Space", "Tap the tower on Earn"])
	keys.body.add_child(_pairs(list))

	# About this copy: the version, where the save lives and how much room
	# the game takes.
	var about := DeskPanel.new("About")
	cols.right.add_child(about)
	_about_l = {}
	var ag := _pairs([["Version", "v" + Updater.current_version()], ["Your save", "In the Sol folder. Backup gives a code for another device."], ["Space used", ""]])
	about.body.add_child(ag)
	_about_l["ver"] = ag.get_child(1)
	_about_l["room"] = ag.get_child(5)
	var rp := DeskPanel.new("", true)
	cols.right.add_child(rp)
	_reset_row(rp.body)


static func _pairs(list: Array) -> GridContainer:
	## A name and its words, two columns (Keys, About).
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 10)
	for k in list:
		var kl := UI.label(String(k[0]), Kit.fs_body(), UI.TEXT, true)
		kl.custom_minimum_size.x = 96
		grid.add_child(kl)
		var al := UI.label(String(k[1]), Kit.fs_body(), UI.sub())
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(al)
	return grid


func _slider_row(parent: Control, title: String, value_l: Label, lo: float, hi: float, start: float) -> DeskSlider:
	## A size slider: its name and value on one line, the slider under it.
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 16)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 6)
	parent.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	m.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var t := UI.label(title, Kit.fs_body(), UI.TEXT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	top.add_child(value_l)
	var sl := DeskSlider.new(lo, hi, 0.05, start)
	col.add_child(sl)
	return sl


func _build_preview(parent: Control) -> void:
	## A small sample that follows the sliders while you drag; the whole
	## game changes size when you let go.
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 16)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 10)
	parent.add_child(m)
	var card := PanelContainer.new()
	card.name = "SizePreview"
	var sb := UI.box(UI.BG, 8, 14, 10)
	sb.set_border_width_all(1)
	sb.border_color = UI.DESK_LINE
	card.add_theme_stylebox_override("panel", sb)
	card.clip_contents = true
	card.custom_minimum_size.y = 96
	m.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	_prev_cap = UI.label("Cash", Kit.fs_caption(), UI.sub())
	col.add_child(_prev_cap)
	_prev_fig = UI.display(Game.CUR + "12,345", 24)
	col.add_child(_prev_fig)
	_prev_line = UI.label("Preview: the game at this size", Kit.fs_body(), UI.sub())
	col.add_child(_prev_line)
	var reset := DeskUI.button("Reset", "secondary", "Auto size, 100% text")
	reset.name = "ResetSizes"
	reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset.pressed.connect(_reset_sizes)
	row.add_child(reset)


func _preview() -> void:
	## The sample at the sizes on the sliders, measured against now.
	if _prev_fig == null:
		return
	var now := maxf(0.01, Kit.ui_scale * Kit.text_scale())
	var k := (_scale_sl.value * _text_sl.value) / now
	_prev_cap.add_theme_font_size_override("font_size", maxi(12, roundi(Kit.fs_caption() * k)))
	_prev_fig.add_theme_font_size_override("font_size", maxi(12, roundi(24 * k)))
	_prev_line.add_theme_font_size_override("font_size", maxi(12, roundi(Kit.fs_body() * k)))
	_scale_v.text = _pct(_scale_sl.value)
	_text_v.text = _pct(_text_sl.value)


func _reset_sizes() -> void:
	Kit.tick()
	Kit.set_text_scale(1.0)
	Kit.set_ui_scale(0.0)
	refresh()


static func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


static func _scale_pref() -> float:
	return Kit.window.scale_pref() if Kit.window != null else 1.0


static func _win_bool(key: String, fallback: bool) -> bool:
	if Kit.window == null:
		return fallback
	return bool(Kit.window.call(key))


static func _is_full() -> bool:
	return Kit.window != null and Kit.window.is_fullscreen()


static func _scale_label() -> String:
	var v := _scale_pref()
	if v <= 0.0:
		return "Automatic (%d%%)" % roundi(DeskWindow.auto_scale() * 100.0)
	return _pct(v)


static func fps_label(v: int) -> String:
	## A frame rate limit in words ("Screen (144 Hz)", "120", "Unlimited").
	if v == DeskWindow.FPS_SCREEN:
		return "Screen (%d Hz)" % (Kit.window.screen_hz() if Kit.window != null else 60)
	return "Unlimited" if v <= 0 else str(v)


func _refresh_desk() -> void:
	if _upd_row == null:
		return
	if _smart != null:
		_smart.sync(Game.smart_spend)
	for key in _vol_sl:
		var pair: Array = _vol_sl[key]
		if not (pair[0] as DeskSlider).dragging():
			(pair[0] as DeskSlider).set_value(_vol(String(key)))
			(pair[1] as Label).text = _vol_pct(_vol(String(key)))
	if _scale_sl != null and not _scale_sl.dragging():
		_scale_sl.set_value(Kit.ui_scale)
		_text_sl.set_value(Kit.text_scale())
		_preview()
		_scale_v.text = _scale_label()
	_sync(_auto_sw, _scale_pref() <= 0.0)
	if Kit.window != null:
		_fps_row.set_texts("Frame rate limit", "", fps_label(Kit.window.fps_pref()))
		_mode_row.set_texts("Window", "", String(MODE_NAMES.get(Kit.window.window_mode(), "Windowed")))
		_fx_row.set_texts("Effects", "", String(DeskWindow.FX_NAMES[Kit.window.fx()]))
		_sync(_vsync_sw, Kit.window.vsync())
		_sync(_showfps_sw, Kit.window.show_fps())
		_sync(_auto_upd, Kit.window.auto_update())
		var scr: Array = Kit.window.screen_sizes()
		_screen_row.visible = scr.size() > 1
		var si: int = Kit.window.screen_now()
		if si < scr.size():
			_screen_row.set_texts("Monitor", "", "Screen %d" % (si + 1))
		_res_row.set_texts("Resolution", "", res_label())
	_sync(_motion, Game.reduce_motion)
	_sync(_sci, Game.sci)
	_sync(_news, not bool(Game.ui.get("news_quiet", false)))
	_upd_row.set_texts("Updates", "", "Update ready" if Updater.has_update() else "Up to date")
	_report_row.set_texts("Report a problem")
	if _about_l.has("room"):
		(_about_l["room"] as Label).text = _storage
	for e in _sw_rows:
		var v := _on_off((e[0] as Switch).on)
		if (e[1] as Row).value_l.text != v:
			(e[1] as Row).set_texts(String(e[2]), "", v)


func _on_fps() -> void:
	Kit.tick()
	var opts: Array = [[DeskWindow.FPS_SCREEN, fps_label(DeskWindow.FPS_SCREEN)]]
	for v in DeskWindow.FPS_CHOICES:
		opts.append([int(v), fps_label(int(v))])
	var cur: int = Kit.window.fps_pref() if Kit.window != null else DeskWindow.FPS_SCREEN
	Kit.pick("Frame rate limit", opts, cur, func(v):
		if Kit.window != null:
			Kit.window.set_fps(int(v))
		refresh(), "Screen matches your monitor. Lower when Sol is in the background.")


func _on_mode() -> void:
	Kit.tick()
	var opts: Array = []
	for m in DeskWindow.MODES:
		opts.append([String(m), String(MODE_NAMES[m])])
	var cur: String = Kit.window.window_mode() if Kit.window != null else "windowed"
	Kit.pick("Window", opts, cur, func(v):
		if Kit.window != null:
			Kit.window.set_window_mode(String(v))
		refresh(), "F11 toggles full screen.")


func _on_fx() -> void:
	Kit.tick()
	var opts: Array = [[0, "Low"], [1, "Normal"], [2, "High"]]
	var cur: int = Kit.window.fx() if Kit.window != null else 2
	Kit.pick("Effects", opts, cur, func(v):
		if Kit.window != null:
			Kit.window.set_fx(int(v))
		refresh(), "How much moves and glows. Low is lightest.")


class DeskSlider:
	extends Control
	## A smooth slider for a computer: a thin track, a filled part and a round
	## knob, all anti-aliased. `moved` fires while you drag (for a preview),
	## `committed` once when you let go (to apply).
	signal moved(v: float)
	signal committed(v: float)
	var lo := 0.0
	var hi := 1.0
	var step := 0.05
	var value := 0.0
	var _drag := false
	var _hover := false
	var _track := StyleBoxFlat.new()
	var _fill := StyleBoxFlat.new()
	const KNOB := 8.0

	func _init(a: float, b: float, st: float, v: float) -> void:
		lo = a
		hi = b
		step = st
		value = clampf(snappedf(v, st), a, b)
		custom_minimum_size = Vector2(160, 28)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for sb in [_track, _fill]:
			(sb as StyleBoxFlat).set_corner_radius_all(2)
			(sb as StyleBoxFlat).corner_detail = 8
			(sb as StyleBoxFlat).anti_aliasing = true
		_track.bg_color = UI.track()
		_fill.bg_color = UI.TEXT
		mouse_entered.connect(func():
			_hover = true
			queue_redraw())
		mouse_exited.connect(func():
			_hover = false
			queue_redraw())

	func dragging() -> bool:
		return _drag

	func set_value(v: float) -> void:
		var nv := clampf(snappedf(v, step), lo, hi)
		if absf(nv - value) > 0.0001:
			value = nv
			queue_redraw()

	func _x_of(v: float) -> float:
		return lerpf(KNOB + 1.0, size.x - KNOB - 1.0, (v - lo) / maxf(0.0001, hi - lo))

	func _from_x(x: float) -> void:
		var t := clampf((x - KNOB - 1.0) / maxf(1.0, size.x - 2.0 * KNOB - 2.0), 0.0, 1.0)
		var nv := clampf(snappedf(lerpf(lo, hi, t), step), lo, hi)
		if absf(nv - value) > 0.0001:
			value = nv
			queue_redraw()
			moved.emit(value)

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag = true
				_from_x(mb.position.x)
				queue_redraw()
			elif _drag:
				_drag = false
				queue_redraw()
				committed.emit(value)
			accept_event()
			return
		var mm := e as InputEventMouseMotion
		if mm != null and _drag:
			_from_x(mm.position.x)
			accept_event()

	func _draw() -> void:
		var cy := size.y * 0.5
		var x0 := KNOB + 1.0
		var x1 := size.x - KNOB - 1.0
		var kx := _x_of(value)
		draw_style_box(_track, Rect2(x0, cy - 2.0, x1 - x0, 4.0))
		if kx > x0:
			draw_style_box(_fill, Rect2(x0, cy - 2.0, kx - x0, 4.0))
		var r := KNOB + (1.0 if _hover or _drag else 0.0)
		draw_circle(Vector2(kx, cy), r, UI.TEXT, true, -1.0, true)
		draw_circle(Vector2(kx, cy), r - 3.0, UI.PANEL if _drag else UI.TEXT, true, -1.0, true)


static func _vol(key: String) -> float:
	## A volume from the save: the master starts at 50%, the other two at 100%.
	return clampf(float(Game.ui.get(key, 0.5 if key == "vol" else 1.0)), 0.0, 1.0)


static func _vol_pct(v: float) -> String:
	return "Off" if v <= 0.001 else _pct(v)


static func res_label() -> String:
	## Settings > Display > Resolution: the window's size, or "Desktop" with
	## the screen's own size in full screen (Sol never changes a screen's mode).
	if Kit.window == null:
		return "Desktop"
	if Kit.window.window_mode() != "windowed":
		var scr: Array = Kit.window.screen_sizes()
		var si: int = Kit.window.screen_now()
		if si < scr.size():
			return "Desktop · %d x %d" % [scr[si].x, scr[si].y]
		return "Desktop"
	var ws: Vector2i = Kit.window.window_size()
	return "%d x %d" % [ws.x, ws.y]


func _on_screen() -> void:
	Kit.tick()
	if Kit.window == null:
		return
	var opts: Array = []
	var scr: Array = Kit.window.screen_sizes()
	for i in scr.size():
		opts.append([i, DeskWindow.screen_name(i, scr[i])])
	Kit.pick("Monitor", opts, Kit.window.screen_now(), func(v):
		Kit.window.set_screen(int(v))
		refresh(), "The screen Sol plays on.")


func _on_resolution() -> void:
	Kit.tick()
	if Kit.window == null:
		return
	if Kit.window.window_mode() != "windowed":
		Kit.pick("Resolution", [["desktop", res_label()]], "desktop", func(_v): pass,
			"Full screen uses your screen's own size. To pick a size, choose Windowed.")
		return
	var opts: Array = []
	for v in Kit.window.window_sizes():
		opts.append([v, "%d x %d" % [v.x, v.y]])
	Kit.pick("Resolution", opts, Kit.window.window_size(), func(v):
		Kit.window.set_window_size(v)
		refresh(), "The window's size.")
