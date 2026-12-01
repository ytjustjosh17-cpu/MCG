extends SceneTree
## Updater test, offline (no network): which file each build asks a release
## for, and what the PC build does with a download. Run it twice:
##   godot --headless --path game -s res://tests/updater_test.gd               (phone: Sol.apk)
##   godot --headless --path game -s res://tests/updater_test.gd -- --desktop  (PC: Sol.exe)
## Phone: a release with Sol.apk is an update. PC: a release without Sol.exe is
## not; one with it is; the download is checked against its sha256 and size,
## renamed from .part only when it matches, deleted when it doesn't, and the
## PC never writes update.apk. The PC's in-place update (Windows only, so
## driven here through the updater's seams): the helper script's text
## (quoting, the wait for the game, the swap, the old odd-named exe, the
## restart, the self-delete), the background download that waits, the
## apply on quit, Restart, Update automatically off, and the fallback when
## the helper can't start. Until the Windows build exists (no "Windows
## Desktop" preset in export_presets.cfg) an updater without the desktop path
## is skipped; after that it fails.

var fails := 0


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func():
		print("FAIL  timed out")
		print("Failures: ", fails + 1)
		quit(1))
	_run.call_deferred()


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _has_windows_preset() -> bool:
	var f := FileAccess.open("res://export_presets.cfg", FileAccess.READ)
	return f != null and f.get_as_text().contains("platform=\"Windows Desktop\"")


func _run() -> void:
	await process_frame
	await process_frame
	var up = root.get_node_or_null("Updater")
	var kit = root.get_node("Kit")
	var desk: bool = kit.desktop
	print("NOTE  Kit.desktop = %s" % desk)
	_ok(up != null, "the Updater autoload is there")
	if up == null:
		print("Failures: ", fails)
		quit(1)
		return
	var api := ["release_has", "asset_name", "texts", "_on_checked", "_on_downloaded", "_set_state", "has_update"]
	var missing := api.filter(func(m): return not up.has_method(m))
	if not missing.is_empty():
		if _has_windows_preset():
			_ok(false, "the updater has the desktop path (missing %s)" % ", ".join(missing))
		else:
			print("SKIP  the updater has no desktop path yet (%s) and there is no Windows preset" % ", ".join(missing))
		print("Failures: ", fails)
		quit(1 if fails > 0 else 0)
		return
	var both := {"tag_name": "v9.9.9", "assets": [{"name": "Sol.apk"}, {"name": "Sol.apk.sha256"}, {"name": "Sol.exe"}, {"name": "Sol.exe.sha256"}]}
	var apk_only := {"tag_name": "v9.9.9", "assets": [{"name": "Sol.apk"}, {"name": "Sol.apk.sha256"}]}
	_ok(up.release_has(both, "Sol.exe") and up.release_has(both, "Sol.apk"), "release_has finds both files")
	_ok(not up.release_has(apk_only, "Sol.exe") and not up.release_has({}, "Sol.apk") and not up.release_has(null, "Sol.apk"), "release_has: a missing file, an empty release, no release")
	_ok(up.asset_name() == ("Sol.exe" if desk else "Sol.apk"), "this build asks for %s" % up.asset_name())

	# Results from a fake API answer.
	up.latest_version = ""
	up._set_state(up.State.CHECKING)
	up._on_checked(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), JSON.stringify(apk_only).to_utf8_buffer())
	if desk:
		_ok(up.state == up.State.IDLE and not up.has_update(), "PC: a release with only Sol.apk is not an update")
	else:
		_ok(up.state == up.State.AVAILABLE, "phone: a release with Sol.apk is an update")
	up._set_state(up.State.CHECKING)
	up._on_checked(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), JSON.stringify(both).to_utf8_buffer())
	_ok(up.state == up.State.AVAILABLE and up.latest_version == "9.9.9", "a release with both files is an update")
	var t: PackedStringArray = up.texts()
	_ok(t.size() >= 2 and t[1] == ("Download" if desk else "Update") and t[0] == "Update ready", "words when an update is ready: %s" % str(t))
	up.progress = 0.42
	up.state = up.State.DOWNLOADING
	_ok(up.texts()[1] == "Downloading 42%", "words while downloading")
	up.state = up.State.READY
	_ok(up.texts()[1] == ("Show file" if desk else "Install"), "words when downloaded: %s" % str(up.texts()))

	if not desk:
		# Phone: a background download (no tap) waits, checked, for one tap.
		var rn := [0]
		up.update_ready.connect(func(_v): rn[0] += 1)
		var apk := PackedByteArray()
		apk.resize(5100000)
		var fa := FileAccess.open(up.APK_PATH, FileAccess.WRITE)
		fa.store_buffer(apk)
		fa.close()
		up._want_sha = FileAccess.get_sha256(up.APK_PATH)
		up._asked = false
		up.state = up.State.DOWNLOADING
		up._on_downloaded(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
		_ok(up.state == up.State.READY and rn[0] == 1 and up._downloaded_version() == "9.9.9",
			"phone: a background download waits, checked, and says so once")
		_ok(up.texts()[0] == "Update ready" and up.texts()[1] == "Install", "phone: one tap installs: %s" % str(up.texts()))
		up.start_update(true)
		_ok(up.state == up.State.READY, "phone: a background fetch never opens the installer by itself")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(up.APK_PATH))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(up.APK_META))
	if desk:
		var dir := ProjectSettings.globalize_path("user://updater_test")
		DirAccess.make_dir_recursive_absolute(dir)
		up.saved_path = dir.path_join("Sol-9.9.9.exe")
		up._part = up.saved_path + ".part"
		var blob := PackedByteArray()
		blob.resize(21000000)
		# A checked file: renamed from .part.
		var f := FileAccess.open(up._part, FileAccess.WRITE)
		f.store_buffer(blob)
		f.close()
		up._want_sha = FileAccess.get_sha256(up._part)
		up.state = up.State.DOWNLOADING
		up._on_downloaded(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
		_ok(up.state == up.State.READY and FileAccess.file_exists(up.saved_path) and not FileAccess.file_exists(up._part), "PC: a checked download is renamed to Sol-9.9.9.exe")
		# Wrong fingerprint: deleted, failed.
		f = FileAccess.open(up._part, FileAccess.WRITE)
		f.store_buffer(blob)
		f.close()
		up._want_sha = "0".repeat(64)
		up._asked = true
		up.state = up.State.DOWNLOADING
		up._on_downloaded(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
		_ok(up.state == up.State.FAILED and not FileAccess.file_exists(up._part), "PC: a wrong fingerprint deletes the file and fails")
		# Too small: deleted, failed.
		f = FileAccess.open(up._part, FileAccess.WRITE)
		f.store_string("tiny")
		f.close()
		up._asked = true
		up.state = up.State.DOWNLOADING
		up._on_downloaded(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
		_ok(up.state == up.State.FAILED and not FileAccess.file_exists(up._part), "PC: a too-small file is refused")
		_ok(not FileAccess.file_exists("user://update.apk"), "PC never writes update.apk")
		# A background download that fails waits for the next check (no browser).
		f = FileAccess.open(up._part, FileAccess.WRITE)
		f.store_string("tiny")
		f.close()
		up._asked = false
		up.state = up.State.DOWNLOADING
		up._on_downloaded(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
		_ok(up.state == up.State.AVAILABLE and not FileAccess.file_exists(up._part), "PC: a failed background download tries again later")
		DirAccess.remove_absolute(up.saved_path)
		DirAccess.remove_absolute(dir)
		_in_place(up, kit, blob)
	print("Failures: ", fails)
	quit(1 if fails > 0 else 0)


func _in_place(up, kit, blob: PackedByteArray) -> void:
	## The PC replaces its own Sol.exe (helper text, then the flow through seams).
	_ok(up.ps_quote("C:\\a b\\Sam's") == "'C:\\a b\\Sam''s'", "helper: a quote in a path is doubled")
	_ok(up.ps_quote("x\u2019y") == "'x\u2019\u2019y'", "helper: a curly quote is doubled too")
	var plan: Dictionary = up.plan_for("C:/Users/A B/Downloads/Sol 1.4.165.exe")
	_ok(plan["target"] == "C:/Users/A B/Downloads/Sol.exe" and plan["new"] == "C:/Users/A B/Downloads/Sol.exe.new" \
		and plan["script"] == "C:/Users/A B/Downloads/Sol-update.ps1" and plan["running"] == "C:/Users/A B/Downloads/Sol 1.4.165.exe",
		"helper: Sol.exe, Sol.exe.new and the helper sit beside the running exe")
	var t: String = up.helper_script(4321, plan, true, PackedStringArray(["--headless", "--", "--smoke-relaunched"]))
	_ok(t.contains("$gamePid = 4321") and t.contains("Get-Process -Id $gamePid") and t.contains("AddSeconds(60)"),
		"helper: waits for this game's process, at most 60 s")
	_ok(t.contains("$new = 'C:\\Users\\A B\\Downloads\\Sol.exe.new'") and t.contains("$target = 'C:\\Users\\A B\\Downloads\\Sol.exe'") \
		and t.contains("$running = 'C:\\Users\\A B\\Downloads\\Sol 1.4.165.exe'"), "helper: every path quoted whole, spaces and all")
	_ok(t.contains("[System.IO.File]::Move($target, $old)") and t.contains("[System.IO.File]::Move($new, $target)"),
		"helper: the old Sol.exe steps aside, then the new file becomes Sol.exe")
	_ok(t.contains("[System.IO.File]::Move($old, $target)") and t.contains("Start-Sol $running"),
		"helper: if the move fails the old exe goes back and starts")
	var loop := t.substr(t.find("for ($i = 0; $i -lt 20"), t.find("if ($ok) {") - t.find("for ($i = 0; $i -lt 20"))
	_ok(loop != "" and not loop.contains("Delete($old)") and loop.contains("-not [System.IO.File]::Exists($old)"),
		"helper: the old exe is never deleted while the swap is still being tried")
	_ok(t.contains("if ($running -ine $target) { try { [System.IO.File]::Delete($running)"),
		"helper: an old copy under another name is deleted (only when the name differs)")
	_ok(t.contains("$relaunch = $true") and t.contains("if ($relaunch) { Start-Sol $target }") and t.contains("$startArgs = '--headless -- --smoke-relaunched'"),
		"helper: Restart starts the new Sol.exe")
	_ok(t.contains("Remove-Item -LiteralPath $PSCommandPath"), "helper: deletes itself")
	_ok(t.contains("if ($relaunch -and $gone -and"), "helper: after a failed swap the old exe starts only once the game has closed")
	_ok(t.count("\n") == t.count("\r\n") and not t.contains("Remove-Item -Path"), "helper: Windows line ends, literal paths only")
	var t2: String = up.helper_script(1, up.plan_for("D:/Games/Sol.exe"), false)
	_ok(t2.contains("$relaunch = $false") and t2.contains("$startArgs = ''"), "helper: on quit it swaps without starting the game")
	var cmd: PackedStringArray = up.helper_command("C:/a b/Sol-update.ps1")
	_ok(cmd.has("-File") and cmd[cmd.find("-File") + 1] == "C:\\a b\\Sol-update.ps1" and cmd.has("Hidden") and cmd.has("Bypass") and cmd.has("-NoProfile"),
		"helper: started hidden by PowerShell with its own path")

	# The flow, with the seams: a folder that pretends to hold "Sol 1.0.0.exe".
	var dir := ProjectSettings.globalize_path("user://updater_inplace")
	DirAccess.make_dir_recursive_absolute(dir)
	var spawned: Array = []
	var quits := [0]
	var ready_n := [0]
	var spawn_ret := [1234]
	up.exe_path_override = dir.path_join("Sol 1.0.0.exe")
	up.spawn_fn = func(path: String, args: PackedStringArray) -> int:
		spawned.append([path, args])
		return spawn_ret[0]
	up.quit_fn = func(): quits[0] += 1
	up.update_ready.connect(func(_v): ready_n[0] += 1)
	up._self_ok = 1
	up._handed_over = false
	up.latest_version = "9.9.9"
	up.state = up.State.AVAILABLE
	_ok(up.texts()[1] == "Update", "PC in place: the button says Update")
	var win = kit.window
	if win != null:
		win.set_auto_update(false)
		_ok(not up.fetches_alone(), "PC: Update automatically off: nothing downloads by itself")
		win.set_auto_update(true)
	_ok(up.fetches_alone(), "PC in place, Update automatically on: it downloads by itself")
	# A release that keeps failing isn't fetched again and again.
	up._tag = "v9.9.9"
	up._tries = {"v9.9.9": up.AUTO_TRIES}
	up.start_update(true)
	_ok(up.state == up.State.AVAILABLE and int(up._tries["v9.9.9"]) == up.AUTO_TRIES and not up._asked,
		"PC: after %d background tries of one release, only a click downloads it" % up.AUTO_TRIES)
	# A background download, checked: it waits beside the game.
	var p: Dictionary = up.plan_for(up.exe_path_override)
	up._in_place = true
	up._asked = false
	up.saved_path = p["new"]
	up._part = up.saved_path + ".part"
	var f := FileAccess.open(up._part, FileAccess.WRITE)
	f.store_buffer(blob)
	f.close()
	up._want_sha = FileAccess.get_sha256(up._part)
	up.state = up.State.DOWNLOADING
	up._on_downloaded(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
	_ok(up.state == up.State.READY and FileAccess.file_exists(p["new"]) and not FileAccess.file_exists(up._part),
		"PC: a checked background download waits as Sol.exe.new")
	_ok(spawned.is_empty() and quits[0] == 0 and ready_n[0] == 1, "PC: it never restarts by itself, and says it's ready once")
	_ok(up.texts()[0] == "Update ready" and up.texts()[1] == "Restart" and up.chip_text() == "Update ready · Restart",
		"PC: top bar chip says %s" % up.chip_text())
	var found := [null]
	up.check_finished.connect(func(x): found[0] = x, CONNECT_ONE_SHOT)
	up.check(true)
	_ok(up.state == up.State.READY and found[0] == true, "PC: a check while an update waits keeps it")
	# Closing Sol with Update automatically off: nothing happens.
	if win != null:
		win.set_auto_update(false)
		_ok(not up.apply_on_quit() and spawned.is_empty(), "PC: auto off: closing Sol leaves the update waiting")
		win.set_auto_update(true)
	# Closing Sol: the helper swaps it in, without starting the game.
	up._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var script := String(p["script"])
	var body := FileAccess.get_file_as_bytes(script)
	var txt := body.slice(3).get_string_from_utf8()
	_ok(spawned.size() == 1 and String(spawned[0][1][-1]) == script.replace("/", "\\") and up._handed_over,
		"PC: closing Sol starts the helper (%d started)" % spawned.size())
	_ok(body.size() > 3 and body[0] == 0xEF and body[1] == 0xBB and body[2] == 0xBF and txt.contains("$relaunch = $false"),
		"PC: the helper is written beside the game, marked UTF-8, swap only")
	_ok(quits[0] == 0, "PC: on quit the game is already closing (no second quit)")
	up._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_ok(spawned.size() == 1, "PC: only one helper")
	# Restart: save, helper with a restart, quit.
	up._handed_over = false
	up.relaunch_args = PackedStringArray()
	up.restart_now()
	txt = FileAccess.get_file_as_bytes(script).slice(3).get_string_from_utf8()
	_ok(spawned.size() == 2 and quits[0] == 1 and up.state == up.State.INSTALLING and txt.contains("$relaunch = $true"),
		"PC: Restart starts the helper with a restart, then quits")
	_ok(up.chip_text() == "Restarting", "PC: chip while restarting")
	# A click during a background download restarts once it is checked.
	up._handed_over = false
	up._asked = false
	f = FileAccess.open(up._part, FileAccess.WRITE)
	f.store_buffer(blob)
	f.close()
	up.state = up.State.DOWNLOADING
	up.start_update()
	_ok(up.state == up.State.DOWNLOADING and up._asked, "PC: a click mid-download is remembered")
	up._on_downloaded(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
	_ok(spawned.size() == 3 and quits[0] == 2, "PC: ...and restarts once the file is checked")
	# The helper can't start: the old way (Downloads) or the release page.
	up._handed_over = false
	up.state = up.State.READY
	spawn_ret[0] = -1
	up.restart_now()
	_ok(quits[0] == 2 and not FileAccess.file_exists(script) and not FileAccess.file_exists(p["new"]) and not up._in_place,
		"PC: no helper: no quit, nothing left beside the game, back to the old way")
	_ok(up.state == up.State.FAILED or (up.state == up.State.READY and up.saved_path.ends_with("Sol-9.9.9.exe")),
		"PC: ...the file is in Downloads or the release page opens (%s)" % up.State.keys()[up.state])
	if up.saved_path.ends_with("Sol-9.9.9.exe"):
		DirAccess.remove_absolute(up.saved_path)
	up._self_ok = -1
	up.exe_path_override = ""
	DirAccess.remove_absolute(dir)
