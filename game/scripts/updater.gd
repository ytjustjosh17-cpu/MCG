extends Node
## Finds new builds on GitHub, downloads them inside the game and hands the
## file to Android's installer, so updating is: Profile > Update > Android's "Update".
## If anything in the in-app route fails, it falls back to the browser download.
## The Windows build (Kit.desktop) looks for Sol.exe instead, never the APK:
## it saves the checked Sol.exe to the Downloads folder and shows it there
## (a running .exe can't replace itself); its fallback is the release page.

signal update_available(version: String)
signal check_finished(found: bool)
signal state_changed

const API := "https://api.github.com/repos/ytjustjosh17-cpu/Sol/releases/latest"
const DOWNLOAD := "https://github.com/ytjustjosh17-cpu/Sol/releases/latest/download/Sol.apk"   # browser fallback
const RELEASE_PAGE := "https://github.com/ytjustjosh17-cpu/Sol/releases/latest"   # desktop fallback
const APK := "Sol.apk"
const EXE := "Sol.exe"
# The in-app download takes the exact release it checked (not "latest", which
# could change in between) and checks the file against that release's SHA-256.
const TAG_FILE := "https://github.com/ytjustjosh17-cpu/Sol/releases/download/%s/%s"
const APK_PATH := "user://update.apk"
const APK_META := "user://update.txt"
const AUTHORITY := "com.redsunholdings.game.fileprovider"
const MIN_GAP_S := 600.0
const MIN_APK_BYTES := 5000000
const MIN_EXE_BYTES := 20000000

enum State { IDLE, CHECKING, AVAILABLE, DOWNLOADING, READY, INSTALLING, FAILED }

var state := State.IDLE
var latest_version := ""
var progress := 0.0
var _http: HTTPRequest
var _dl: HTTPRequest
var _sha: HTTPRequest
var _tag := ""          # the release tag the check found, e.g. "v1.3.104"
var _want_sha := ""     # that release's Sol.apk (or Sol.exe) SHA-256
var saved_path := ""    # desktop: the checked Sol-<version>.exe in Downloads
var _part := ""         # desktop: the file being downloaded, renamed once checked
var _last := -1e9
var _timer: Timer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	add_child(_http)
	_http.request_completed.connect(_on_checked)
	_dl = HTTPRequest.new()
	_dl.timeout = 120.0
	_dl.max_redirects = 10
	_dl.download_chunk_size = 262144
	add_child(_dl)
	_dl.request_completed.connect(_on_downloaded)
	_sha = HTTPRequest.new()
	_sha.timeout = 20.0
	_sha.max_redirects = 10
	add_child(_sha)
	_sha.request_completed.connect(_on_sha)
	_cleanup_old_download()
	if OS.get_cmdline_user_args().has("--smoke-exit"):
		# CI's start-up check of the Windows build (no network).
		add_child(load("res://scripts/exe_smoke.gd").new())
		return
	# Only the real Windows build (export feature, not the --desktop test arg)
	# checks by itself, so tests and renders never touch the network. Android's
	# first check comes from main.gd; the desktop's from here.
	if OS.has_feature("desktop"):
		get_tree().create_timer(3.0).timeout.connect(func(): check())
	if OS.has_feature("android") or OS.has_feature("desktop"):
		_timer = Timer.new()
		_timer.wait_time = MIN_GAP_S
		_timer.autostart = true
		_timer.timeout.connect(func(): check())
		add_child(_timer)


func asset_name() -> String:
	## The file this build installs from a release: Sol.exe on the PC, Sol.apk on phones.
	return EXE if Kit.desktop else APK


static func release_has(data, file: String) -> bool:
	## True when a GitHub release (the API's JSON) carries a file of that name.
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("assets")) != TYPE_ARRAY:
		return false
	for a in data["assets"]:
		if typeof(a) == TYPE_DICTIONARY and str(a.get("name", "")) == file:
			return true
	return false


func texts() -> PackedStringArray:
	## Title and button words for the update card in the current state. The
	## phone words are the ones Profile always showed; the PC saves a file
	## and shows it instead of opening an installer.
	var pc := Kit.desktop
	match state:
		State.DOWNLOADING:
			return PackedStringArray(["Update", "Downloading %d%%" % int(progress * 100.0)])
		State.INSTALLING:
			return PackedStringArray(["Opening installer", "Wait"])
		State.READY:
			return PackedStringArray(["Update in Downloads", "Show file"] if pc else ["Update downloaded", "Install"])
		State.FAILED:
			return PackedStringArray(["Update failed", "Try again"])
	return PackedStringArray(["Update ready", "Download" if pc else "Update"])


func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


static func build_of(version: String) -> int:
	var parts := version.trim_prefix("v").split(".")
	return int(parts[parts.size() - 1]) if parts.size() > 0 else 0


static func is_newer(a: String, b: String) -> bool:
	## True when version a is newer than b, comparing every part as a number
	## ("1.3.2" > "1.2.97").
	var pa := a.strip_edges().trim_prefix("v").split(".")
	var pb := b.strip_edges().trim_prefix("v").split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false


func has_update() -> bool:
	## Only ever a newer version than this one: an older or equal one (a
	## stale check, a rolled-back release) is never offered.
	return state in [State.AVAILABLE, State.DOWNLOADING, State.READY, State.INSTALLING, State.FAILED] \
		and latest_version != "" and is_newer(latest_version, current_version())


func _set_state(s: State) -> void:
	state = s
	state_changed.emit()


# ---- checking ---------------------------------------------------------------

func check(force := false) -> void:
	if state in [State.CHECKING, State.DOWNLOADING, State.INSTALLING]:
		return
	# At most one check every 10 minutes (resuming the app often shouldn't
	# hit the network each time); the first check always runs.
	if not force and _last > 0.0 and Time.get_ticks_msec() / 1000.0 - _last < MIN_GAP_S:
		return
	_last = Time.get_ticks_msec() / 1000.0
	var before := state
	_set_state(State.CHECKING)
	var err := _http.request(API, ["User-Agent: Sol-game", "Accept: application/vnd.github+json"])
	if err != OK:
		_set_state(before if before != State.CHECKING else State.IDLE)
		check_finished.emit(false)


func _on_checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		GameLog.warn("update", "Update check failed (result %d, HTTP %d)" % [result, code])
		_set_state(State.AVAILABLE if latest_version != "" else State.IDLE)
		check_finished.emit(false)
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	var tag: String = data.get("tag_name", "") if typeof(data) == TYPE_DICTIONARY else ""
	# Only a release that carries this build's file counts (an older release
	# has no Sol.exe for the PC).
	var found := tag != "" and is_newer(tag, current_version()) and release_has(data, asset_name())
	GameLog.info("update", "Latest %s, this is v%s, update %s" % [tag, current_version(), "available" if found else "not needed"])
	if found:
		_tag = tag
		latest_version = tag.trim_prefix("v")
		_set_state(State.READY if _downloaded_version() == latest_version else State.AVAILABLE)
		update_available.emit(latest_version)
	else:
		_set_state(State.IDLE)
	check_finished.emit(found)


# ---- downloading ------------------------------------------------------------

func start_update() -> void:
	## One tap: download (if needed) then open Android's installer.
	if state == State.READY:
		install()
		return
	if state in [State.DOWNLOADING, State.INSTALLING]:
		return
	if not OS.has_feature("android") and not Kit.desktop:
		open_download()
		return
	if _tag == "":
		open_download()
		return
	progress = 0.0
	_want_sha = ""
	if Kit.desktop:
		var dir := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
		if dir == "" or not DirAccess.dir_exists_absolute(dir):
			GameLog.warn("update", "No Downloads folder")
			open_download()
			return
		# A versioned name: the Sol.exe that is running may sit in Downloads.
		saved_path = dir.path_join("Sol-%s.exe" % latest_version)
		_part = saved_path + ".part"
		_remove(_part)
	else:
		_remove(APK_PATH)
	# First the release's fingerprint (tiny), then the app itself.
	var err := _sha.request(TAG_FILE % [_tag, asset_name() + ".sha256"], ["User-Agent: Sol-game"])
	if err != OK:
		GameLog.error("update", "Fingerprint download could not start (error %d)" % err)
		_fail()
		return
	_set_state(State.DOWNLOADING)


func _on_sha(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if state != State.DOWNLOADING:
		return
	var txt := body.get_string_from_utf8().strip_edges()
	var h := txt.split(" ", false)[0].to_lower() if txt != "" else ""
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or h.length() != 64:
		GameLog.error("update", "No fingerprint for %s (result %d, HTTP %d)" % [_tag, result, code])
		_fail()
		return
	_want_sha = h
	if Kit.desktop and FileAccess.file_exists(saved_path) and FileAccess.get_sha256(saved_path).to_lower() == h:
		GameLog.info("update", "v%s is already in Downloads" % latest_version)
		progress = 1.0
		_set_state(State.READY)
		install()
		return
	# The PC file is about 100 MB: give it longer than the phone's APK.
	_dl.timeout = 900.0 if Kit.desktop else 120.0
	_dl.download_file = _part if Kit.desktop else APK_PATH
	var err := _dl.request(TAG_FILE % [_tag, asset_name()], ["User-Agent: Sol-game"])
	if err != OK:
		GameLog.error("update", "Download could not start (error %d)" % err)
		_fail()
		return
	GameLog.info("update", "Downloading v%s" % latest_version)


func _process(_delta: float) -> void:
	if state == State.DOWNLOADING:
		var total := _dl.get_body_size()
		if total > 0:
			var p := clampf(float(_dl.get_downloaded_bytes()) / float(total), 0.0, 1.0)
			if absf(p - progress) >= 0.01:
				progress = p
				state_changed.emit()


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if state != State.DOWNLOADING:
		return
	if Kit.desktop:
		_on_exe_downloaded(result, code)
		return
	var size := GameLog.file_size(APK_PATH)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or size < MIN_APK_BYTES:
		GameLog.error("update", "Download failed (result %d, HTTP %d, %s)" % [result, code, GameLog.bytes(size)])
		_remove(APK_PATH)
		_fail()
		return
	var got := FileAccess.get_sha256(APK_PATH).to_lower()
	if _want_sha == "" or got != _want_sha:
		GameLog.error("update", "Downloaded file doesn't match its fingerprint; deleted")
		_remove(APK_PATH)
		_fail()
		return
	var f := FileAccess.open(APK_META, FileAccess.WRITE)
	if f:
		f.store_string(latest_version)
		f.close()
	GameLog.info("update", "Downloaded v%s (%s)" % [latest_version, GameLog.bytes(size)])
	progress = 1.0
	_set_state(State.READY)
	install()


func _on_exe_downloaded(result: int, code: int) -> void:
	## Desktop: the same size and fingerprint checks as the APK, then the
	## file gets its real name and the folder opens with it selected.
	var size := GameLog.file_size(_part)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or size < MIN_EXE_BYTES:
		GameLog.error("update", "Download failed (result %d, HTTP %d, %s)" % [result, code, GameLog.bytes(size)])
		_remove(_part)
		_fail()
		return
	var got := FileAccess.get_sha256(_part).to_lower()
	if _want_sha == "" or got != _want_sha:
		GameLog.error("update", "Downloaded file doesn't match its fingerprint; deleted")
		_remove(_part)
		_fail()
		return
	_remove(saved_path)
	if DirAccess.rename_absolute(_part, saved_path) != OK:
		GameLog.error("update", "Could not name the downloaded file")
		_remove(_part)
		_fail()
		return
	GameLog.info("update", "Saved v%s to Downloads (%s)" % [latest_version, GameLog.bytes(size)])
	progress = 1.0
	_set_state(State.READY)
	install()


# ---- installing -------------------------------------------------------------

func install() -> void:
	## Hands the downloaded file to Android's package installer. On the PC it
	## shows the checked Sol-<version>.exe in its folder: the player closes Sol
	## and runs the new file (the save stays in %APPDATA%\Sol).
	if Kit.desktop:
		if saved_path != "" and FileAccess.file_exists(saved_path):
			OS.shell_show_in_file_manager(saved_path)
			GameLog.info("update", "Showed v%s in Downloads" % latest_version)
		else:
			_set_state(State.AVAILABLE)
			start_update()
		return
	if not FileAccess.file_exists(APK_PATH):
		_set_state(State.AVAILABLE)
		start_update()
		return
	var ok := _launch_installer(ProjectSettings.globalize_path(APK_PATH))
	if ok:
		GameLog.info("update", "Installer opened for v%s" % latest_version)
		_set_state(State.INSTALLING)
		# If the person backs out of Android's prompt, let them tap again.
		get_tree().create_timer(4.0).timeout.connect(func():
			if state == State.INSTALLING:
				_set_state(State.READY))
	else:
		_fail()


func _launch_installer(path: String) -> bool:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return false
	var rt = Engine.get_singleton("AndroidRuntime")
	var activity = rt.getActivity()
	var context = rt.getApplicationContext()
	if activity == null or context == null:
		GameLog.error("update", "No Android activity")
		return false
	var file = JavaClassWrapper.wrap("java.io.File").File(path)
	if not _java_ok("File") or file == null:
		return false
	var uri = JavaClassWrapper.wrap("androidx.core.content.FileProvider").getUriForFile(context, AUTHORITY, file)
	if not _java_ok("FileProvider") or uri == null:
		return false
	var intent = JavaClassWrapper.wrap("android.content.Intent").Intent("android.intent.action.VIEW")
	if not _java_ok("Intent") or intent == null:
		return false
	intent.setDataAndType(uri, "application/vnd.android.package-archive")
	intent.addFlags(1 | 268435456)  # grant read permission + new task
	if not _java_ok("Intent setup"):
		return false
	activity.startActivity(intent)
	return _java_ok("startActivity")


func _java_ok(step: String) -> bool:
	var ex = JavaClassWrapper.get_exception()
	if ex != null:
		GameLog.error("update", "%s failed: %s" % [step, str(ex.toString()) if ex.has_method("toString") else str(ex)])
		return false
	return true


func _fail() -> void:
	## In-app route failed: fall back to the browser download, which always works.
	GameLog.warn("update", "Falling back to the browser download")
	_set_state(State.FAILED)
	open_download()


func open_download() -> void:
	## The PC opens the release page (notes, Sol.exe and its SHA-256), never the APK.
	GameLog.info("update", "Opening download link")
	OS.shell_open(RELEASE_PAGE if Kit.desktop else DOWNLOAD)


# ---- storage ----------------------------------------------------------------

func _downloaded_version() -> String:
	if not FileAccess.file_exists(APK_META) or not FileAccess.file_exists(APK_PATH):
		return ""
	return FileAccess.get_file_as_string(APK_META).strip_edges()


func _cleanup_old_download() -> void:
	## Once an update is installed, its downloaded file is deleted so it never wastes space.
	var v := _downloaded_version()
	if FileAccess.file_exists(APK_PATH) and (v == "" or not is_newer(v, current_version())):
		GameLog.info("update", "Removed old update file (%s)" % GameLog.bytes(GameLog.file_size(APK_PATH)))
		_remove(APK_PATH)
		_remove(APK_META)


static func _remove(path: String) -> void:
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
