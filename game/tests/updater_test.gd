extends SceneTree
## Updater test, offline (no network): which file each build asks a release
## for, and what the PC build does with a download. Run it twice:
##   godot --headless --path game -s res://tests/updater_test.gd               (phone: Sol.apk)
##   godot --headless --path game -s res://tests/updater_test.gd -- --desktop  (PC: Sol.exe)
## Phone: a release with Sol.apk is an update. PC: a release without Sol.exe is
## not; one with it is; the download is checked against its sha256 and size,
## renamed from .part only when it matches, deleted when it doesn't, and the
## PC never writes update.apk. Until the Windows build exists (no "Windows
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
		up.state = up.State.DOWNLOADING
		up._on_downloaded(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
		_ok(up.state == up.State.FAILED and not FileAccess.file_exists(up._part), "PC: a wrong fingerprint deletes the file and fails")
		# Too small: deleted, failed.
		f = FileAccess.open(up._part, FileAccess.WRITE)
		f.store_string("tiny")
		f.close()
		up.state = up.State.DOWNLOADING
		up._on_downloaded(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
		_ok(up.state == up.State.FAILED and not FileAccess.file_exists(up._part), "PC: a too-small file is refused")
		_ok(not FileAccess.file_exists("user://update.apk"), "PC never writes update.apk")
		DirAccess.remove_absolute(up.saved_path)
		DirAccess.remove_absolute(dir)
	print("Failures: ", fails)
	quit(1 if fails > 0 else 0)
