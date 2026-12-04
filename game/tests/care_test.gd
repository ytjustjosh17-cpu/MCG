extends SceneTree
## Upkeep test: the small things around the game. Run it twice, like CI:
##   godot --headless --path game -s res://tests/care_test.gd               (phone)
##   godot --headless --path game -s res://tests/care_test.gd -- --desktop  (PC)
## - The log: start-up time, a "last seen alive" time in the running flag,
##   what an unexpected end says, and user folder names taken out of paths
##   (problem reports are shared; the example user is Sam).
## - Settings: a backup file over 5 MB is refused before it is read; Reset
##   starts the first-time guide again; Licences opens its page.
## - Rivals (phone): a real tap on "Show N richer" rebuilds the list after
##   the tap, not during it (the tap's input walked up from a freed row:
##   "!is_inside_tree" errors, which check_all fails on).
## - A celebration a dialog sends away (it shows again later) leaves no
##   timer behind to fire on its freed card ("Lambda capture was freed",
##   which check_all fails on), and comes back once the dialog closes.
## - Words and sounds: "1 round" (not "1 rounds"); buying a unit plays the
##   buy sound, not just the tap.

var fails := 0
var g
var kit
var main
var desk := false
var sounds: Array = []


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func():
		print("FAIL  timed out")
		print("Failures: ", fails + 1)
		quit(1))
	_run.call_deferred()


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _toast_text() -> String:
	## The toast showing and any waiting behind it.
	var t = kit._toast
	return (String(t.get_meta("text", "")) if t != null and is_instance_valid(t) else "") + " " + str(kit._toast_q)


func _run() -> void:
	g = root.get_node("Game")
	kit = root.get_node("Kit")
	desk = kit.desktop
	print("NOTE  Kit.desktop = %s" % desk)
	root.size = Vector2i(1440, 900) if desk else Vector2i(390, 844)
	await process_frame
	await process_frame
	await _log_checks()
	g.reset_game(true)
	g.ui["guide_done"] = true
	g.ui["seen_new"] = Data.RELEASE
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(1.0)
	g.away_unseen = false
	while kit.close_top():
		await _wait(0.3)
	_words()
	await _celebration_aside()
	await _buy_sound()
	await _settings_checks()
	if not desk:
		await _rivals_toggle()
	print("Failures: ", fails)
	quit(1 if fails > 0 else 0)


func _log_checks() -> void:
	var gl = root.get_node("GameLog")
	var lines: Array = gl._lines
	_ok(lines.any(func(l): return String(l).contains("Ready in ") and String(l).contains(" ms")), "the log says how long start-up took")
	# Folder names out of paths, on every system.
	var cases := {
		"Saved to C:\\Users\\Sam\\Downloads\\Sol backup.txt": "Saved to C:\\Users\\<user>\\Downloads\\Sol backup.txt",
		"at C:/Users/Sam Smith/AppData/Roaming/Sol/logs/godot.log": "at C:/Users/<user>/AppData/Roaming/Sol/logs/godot.log",
		"d:\\users\\sam\\x": "d:\\users\\<user>\\x",
		"/home/sam/.local/share/Sol/save.json": "/home/<user>/.local/share/Sol/save.json",
		"/Users/sam/Library/Application Support/Sol": "/Users/<user>/Library/Application Support/Sol",
		"Sam has 3 companies and £5M": "Sam has 3 companies and £5M",
	}
	for k in cases:
		var got: String = gl.scrub_paths(k)
		_ok(got == cases[k], "scrubbed: '%s' -> '%s'" % [k, got])
	_ok(gl.scrub_paths(gl.scrub_paths("C:\\Users\\Sam\\x")) == "C:\\Users\\<user>\\x", "scrubbing twice changes nothing more")
	gl.info("test", "Backup written to C:\\Users\\Sam\\Downloads\\Sol backup.txt")
	var rep: String = gl.report()
	_ok(not rep.contains("\\Sam\\") and rep.contains("C:\\Users\\<user>\\Downloads"), "the problem report carries no user folder name")
	# What an unexpected end says.
	var now := 1_800_000_000.0
	var plain: String = gl.unexpected_text(0.0, now)
	_ok(plain.begins_with("The last session ended unexpectedly") and not plain.contains("alive"), "unexpected end with no heartbeat: the plain line")
	var t: String = gl.unexpected_text(now - 125.0 * 60.0, now)
	_ok(t.contains("last seen alive") and t.contains("125 min before this start"), "unexpected end says when it was last seen alive: %s" % t)
	# The heartbeat rewrites the running flag every 5 minutes.
	var f := FileAccess.open(gl.FLAG, FileAccess.WRITE)
	f.store_string("1000")
	f.close()
	gl._alive_timer = gl.ALIVE_EVERY_S - 0.001
	await process_frame
	await process_frame
	var v := float(FileAccess.get_file_as_string(gl.FLAG).strip_edges())
	_ok(absf(v - Time.get_unix_time_from_system()) < 10.0, "the running flag holds a fresh 'last seen alive' time (%d)" % int(v))
	_ok(gl._read_alive() > 1000.0, "the next start reads it back")


func _words() -> void:
	_ok(CasinoStatsPage.rounds_text(1) == "1 round", "casino stats: 1 round")
	_ok(CasinoStatsPage.rounds_text(2) == "2 rounds" and CasinoStatsPage.rounds_text(0) == "0 rounds", "casino stats: 0 and 2 rounds")
	_ok(CasinoStatsPage.rounds_text(1204) == "%s rounds" % g.group(1204), "casino stats: big numbers grouped")


func _buy_sound() -> void:
	var spy = load("res://tests/care_spy.gd").new()
	spy.log_to = sounds
	var old = kit.sfx
	kit.sfx = spy
	var id := String(g.businesses()[0]["id"])
	g.cash = 1.0e9
	g.open_business(id, String(g.businesses()[0]["names"][0]))
	g.cash = 1.0e9
	var u0 := int(g.biz[id]["units"])
	sounds.clear()
	if desk:
		main.show_page(1)
		await _wait(0.5)
		main._pages[1]._d_buy_unit(id)
	else:
		var d := BusinessDetail.new(id)
		main.push(d)
		await _wait(0.6)
		d._on_buy()
	_ok(int(g.biz[id]["units"]) > u0, "a unit was bought")
	_ok(sounds.has("buy") or sounds.has("fanfare"), "buying a unit plays the buy sound (%s)" % str(sounds))
	if not desk:
		main.pop()
	else:
		main.show_page(0)
	await _wait(0.5)
	kit.sfx = old
	spy.free()


func _settings_page() -> Control:
	if desk:
		main.show_page(main.SEC_SETTINGS)
		await _wait(0.6)
		return main._pages[main.SEC_SETTINGS]
	var sp := SettingsPage.new()
	main.push(sp)
	await _wait(0.6)
	return sp


func _close_settings() -> void:
	while kit.close_top():
		await _wait(0.3)
	if desk:
		main.show_page(0)
	else:
		while not main._stack.is_empty():
			main.pop()
			await _wait(0.5)
	await _wait(0.4)


func _settings_checks() -> void:
	var sp = await _settings_page()
	# A file over 5 MB is not a backup: refused before it is read.
	var big := "user://care_big_backup.txt"
	var f := FileAccess.open(big, FileAccess.WRITE)
	var blob := PackedByteArray()
	blob.resize(SettingsPage.BACKUP_MAX_BYTES + 1024)
	blob.fill(65)
	f.store_buffer(blob)
	f.close()
	sp.load_backup_from(big)
	await _wait(0.2)
	_ok(not kit.has_open() and _toast_text().contains("too big"), "a backup file over 5 MB is refused (%s)" % _toast_text())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(big))
	# Licences: its own page.
	var lic: Control = sp.find_child("Licences", true, false)
	_ok(lic != null, "Settings has a Licences row")
	if lic != null:
		(lic as BaseButton).pressed.emit()
		await _wait(0.6)
		_ok(not main._stack.is_empty() and main._stack.back() is LicencesPage, "Licences opens its page")
		main.pop()
		await _wait(0.6)
	await _close_settings()
	# Reset: the guide starts again on the fresh game.
	g.ui["guide_done"] = true
	sp = await _settings_page()
	sp._on_reset()
	await _wait(0.5)
	var reset_b: BaseButton = null
	for b in kit.find_children("*", "BaseButton", true, false):
		if String(b.get("text")) == "Reset" and (b as Control).is_visible_in_tree():
			reset_b = b
	_ok(reset_b != null, "Reset asks first")
	if reset_b != null:
		reset_b.pressed.emit()
		await _wait(1.0)
		var guide_on: bool = main.get_children().any(func(c): return c is Guide)
		_ok(guide_on, "after Reset the first-time guide starts again")
		_ok(main._current == 0, "after Reset the game shows Earn, where the guide starts")
	await _close_settings()


func _tap(at: Vector2) -> void:
	## A finger: a touch, which the phone turns into a mouse click (as p2's spam did).
	for down in [true, false]:
		var tt := InputEventScreenTouch.new()
		tt.index = 0
		tt.pressed = down
		tt.position = at
		Input.parse_input_event(tt)


func _rivals_toggle() -> void:
	var rp := RivalsPage.new()
	main.push(rp)
	await _wait(0.7)
	var t: Control = null
	for b in rp.find_children("*", "Row", true, false):
		if String(b.title_l.text).begins_with("Show ") and (b as Control).is_visible_in_tree():
			t = b
			break
	_ok(t != null, "Rivals has a Show richer or Show passed row")
	if t != null:
		var before: String = String(t.title_l.text)
		_tap(t.get_global_rect().get_center())
		await _wait(0.3)
		var after := ""
		for b in rp.find_children("*", "Row", true, false):
			if String(b.title_l.text).begins_with("Hide "):
				after = String(b.title_l.text)
		_ok(after != "", "a tap on '%s' opens the group (%s)" % [before, after])
	main.pop()
	await _wait(0.6)


func _celebration_aside() -> void:
	kit.celebrate("Goal done", "Sam's test goal", "+£1")
	await _wait(0.6)
	kit.sheet("Sam's sheet", "A dialog over the celebration", [{"text": "OK", "style": "primary"}])
	await _wait(0.5)
	kit.close_top()
	await _wait(4.5)   # past the first card's 3.2 s, and the card shown again after the dialog
	_ok(kit._cele_queue.is_empty(), "the celebration came back after the dialog and is done")
	await _wait(3.5)
	_ok(not kit._cele_open, "no celebration left open")
