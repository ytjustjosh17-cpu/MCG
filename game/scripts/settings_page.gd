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
var _report_row: Row
var _checking := false
var _storage := ""
var _about_l := {}           # desktop: the About panel's values
var _desk := false          # the desktop layout (Kit.desktop)
var _full_sw: Switch
var _scale_row: Row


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
	Kit.sheet("Report a problem", "Copied (a %s log). Open Claude, paste it, say what went wrong." % _storage, [
		{"text": "Done", "style": "primary"},
	])
	refresh()


func _on_backup_menu() -> void:
	Kit.tick()
	Kit.pick("Backup", [["copy", "Copy code", Icon.new("copy", UI.TEXT, 22.0)], ["paste", "Paste code", Icon.new("download", UI.TEXT, 22.0)]], "", func(v):
		if v == "copy":
			_on_backup()
		else:
			_on_restore(), "Your whole game in one code. Pasting a code replaces this game.")


func _on_backup() -> void:
	Game.save_game()
	DisplayServer.clipboard_set(Game.backup_code())
	Kit.haptic("success")
	Kit.sheet("Backup", "Copied. Paste it into Notes to keep it safe.", [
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
# Four panels in two columns: Display, Sound, Keys, and Game data. Phone-only
# rows (buzz, keep screen on, auto-rotate) don't show on a computer.

const KEYS := [
	["1 to 7", "Earn, Business, Invest, Items, Profile, Goals, Casino"],
	["Ctrl+,", "Settings"],
	["Esc", "Back, or close a window"],
	["Mouse back", "Back"],
	["Enter", "The window's main button"],
	["Tab", "Move between a window's buttons"],
	["F11", "Full screen"],
]


func _build_desk() -> void:
	_desk = true
	var cols := TwoCol.new(1.0, 1.0, 16)
	body.add_child(cols)
	var disp := DeskPanel.new("Display", true)
	disp.body.add_theme_constant_override("separation", 0)   # rows 44 apart, one rhythm
	cols.left.add_child(disp)
	_full_sw = _switch_row(disp.body, "corners-out", "Full screen  (F11)", _is_full(), func(on: bool):
		if on != _is_full() and Kit.window != null:
			Kit.window.toggle_fullscreen())
	_scale_row = _row(disp.body, "magnifying-glass-plus", true)
	_scale_row.pressed.connect(_on_ui_scale)
	_text_row = _row(disp.body, "text-aa", true)
	_text_row.pressed.connect(_on_text_size_desk)
	_motion = _switch_row(disp.body, "sparkle", "Less motion", Game.reduce_motion, func(on: bool):
		Game.reduce_motion = on)
	_sci = _switch_row(disp.body, "hash", "Scientific numbers", Game.sci, func(on: bool):
		Game.sci = on
		Game.ui["sci"] = on
		Game.flush_changes())
	_news = _switch_row(disp.body, "news", "News pop-ups", not bool(Game.ui.get("news_quiet", false)), func(on: bool):
		Game.ui["news_quiet"] = not on)

	var snd := DeskPanel.new("Sound", true)
	snd.body.add_theme_constant_override("separation", 0)   # rows 44 apart, one rhythm
	cols.left.add_child(snd)
	_sound_row = _row(snd.body, "sound", true)
	_sound_row.pressed.connect(_on_sound_desk)

	# About this copy: the version, where the save lives and how much room
	# the game takes, so the left column ends level with the right.
	var about := DeskPanel.new("About")
	cols.left.add_child(about)
	var ag := GridContainer.new()
	ag.columns = 2
	ag.add_theme_constant_override("h_separation", 24)
	ag.add_theme_constant_override("v_separation", 10)
	about.body.add_child(ag)
	_about_l = {}
	for k in [["ver", "Version"], ["save", "Your save"], ["room", "Space used"]]:
		var kl := UI.label(String(k[1]), Kit.fs_body(), UI.TEXT, true)
		kl.custom_minimum_size.x = 96
		ag.add_child(kl)
		var vl := UI.label("", Kit.fs_body(), UI.sub())
		vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ag.add_child(vl)
		_about_l[k[0]] = vl
	_about_l["ver"].text = "v" + Updater.current_version()
	_about_l["save"].text = "On this computer, in the Sol folder. Backup gives a code that moves it to another device."

	var keys := DeskPanel.new("Keys")
	cols.right.add_child(keys)
	var list: Array = KEYS.duplicate()
	if Game.has_method("key_tap"):
		list.insert(5, ["Space", "Tap the tower on Earn"])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 10)
	keys.body.add_child(grid)
	for k in list:
		var kl := UI.label(String(k[0]), Kit.fs_body(), UI.TEXT, true)
		kl.custom_minimum_size.x = 96
		grid.add_child(kl)
		var al := UI.label(String(k[1]), Kit.fs_body(), UI.sub())
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(al)

	var data := DeskPanel.new("Game data", true)
	data.body.add_theme_constant_override("separation", 0)   # rows 44 apart, one rhythm
	cols.right.add_child(data)
	_upd_row = _row(data.body, "update", true)
	_upd_row.pressed.connect(_check_updates)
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
	var rp := DeskPanel.new("", true)
	cols.right.add_child(rp)
	_reset_row(rp.body)


static func _is_full() -> bool:
	return Kit.window != null and Kit.window.is_fullscreen()


static func _scale_label() -> String:
	var v := Kit.window.scale_pref() if Kit.window != null else 1.0
	if v <= 0.0:
		return "Automatic (%d%%)" % roundi(DeskWindow.auto_scale() * 100.0)
	return "%d%%" % roundi(v * 100.0)


func _refresh_desk() -> void:
	if _sound_row == null:
		return
	_sound_row.set_texts("Volume", "", _vol_label())
	_text_row.set_texts("Text size", "", _text_label())
	_scale_row.set_texts("Interface size", "", _scale_label())
	_sync(_full_sw, _is_full())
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


func _on_ui_scale() -> void:
	## Interface size: how big everything is drawn (Windows display scaling
	## is read automatically; this overrides it on this computer).
	Kit.tick()
	var opts: Array = []
	for v in DeskWindow.SCALES:
		var t := "Automatic (%d%%)" % roundi(DeskWindow.auto_scale() * 100.0) if float(v) <= 0.0 else "%d%%" % roundi(float(v) * 100.0)
		opts.append([float(v), t])
	var cur := Kit.window.scale_pref() if Kit.window != null else 1.0
	Kit.pick("Interface size", opts, cur, func(v):
		Kit.set_ui_scale(float(v))
		refresh(), "Kept on this computer. Text size makes words bigger on top of this.")


func _on_text_size_desk() -> void:
	Kit.tick()
	var opts: Array = []
	for o in Kit.TEXT_SIZES:
		opts.append([float(o[0]), String(o[1])])
	Kit.pick("Text size", opts, float(Game.ui.get("text_size", 1.0)), func(v):
		Game.ui["text_size"] = float(v)
		Game.save_game()
		Kit.relayout()
		refresh())


func _on_sound_desk() -> void:
	Kit.tick()
	var opts: Array = []
	for o in VOLUMES:
		opts.append([float(o[0]), String(o[1])])
	var cur := 0.5
	for o in VOLUMES:
		if String(o[1]) == _vol_label():
			cur = float(o[0])
	Kit.pick("Sound", opts, cur, func(v):
		Game.ui["vol"] = float(v)
		Game.save_game()
		Kit.sound("buy")
		refresh())
