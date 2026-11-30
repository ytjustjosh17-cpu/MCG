extends Node
## Finds new builds on GitHub, downloads them inside the game and hands the
## file to Android's installer, so updating is: Profile > Update > Android's "Update".
## If anything in the in-app route fails, it falls back to the browser download.

signal update_available(version: String)
signal check_finished(found: bool)
signal state_changed

const API := "https://api.github.com/repos/ytjustjosh17-cpu/Sol-Mobile-Game/releases/latest"
const DOWNLOAD := "https://github.com/ytjustjosh17-cpu/Sol-Mobile-Game/releases/latest/download/Sol.apk"   # browser fallback
# The in-app download takes the exact release it checked (not "latest", which
# could change in between) and checks the file against that release's SHA-256.
const TAG_FILE := "https://github.com/ytjustjosh17-cpu/Sol-Mobile-Game/releases/download/%s/%s"
const APK_PATH := "user://update.apk"
const APK_META := "user://update.txt"
const AUTHORITY := "com.redsunholdings.game.fileprovider"
const MIN_GAP_S := 600.0
const MIN_APK_BYTES := 5000000

enum State { IDLE, CHECKING, AVAILABLE, DOWNLOADING, READY, INSTALLING, FAILED }

var state := State.IDLE
var latest_version := ""
var progress := 0.0
var _http: HTTPRequest
var _dl: HTTPRequest
var _sha: HTTPRequest
var _tag := ""          # the release tag the check found, e.g. "v1.3.104"
var _want_sha := ""     # that release's Sol.apk SHA-256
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
	if OS.has_feature("android"):
		_timer = Timer.new()
		_timer.wait_time = MIN_GAP_S
		_timer.autostart = true
		_timer.timeout.connect(func(): check())
		add_child(_timer)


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
	return state in [State.AVAILABLE, State.DOWNLOADING, State.READY, State.INSTALLING, State.FAILED] and latest_version != ""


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
	var found := tag != "" and is_newer(tag, current_version())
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
	if not OS.has_feature("android"):
		open_download()
		return
	if _tag == "":
		open_download()
		return
	progress = 0.0
	_remove(APK_PATH)
	_want_sha = ""
	# First the release's fingerprint (tiny), then the app itself.
	var err := _sha.request(TAG_FILE % [_tag, "Sol.apk.sha256"], ["User-Agent: Sol-game"])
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
	_dl.download_file = APK_PATH
	var err := _dl.request(TAG_FILE % [_tag, "Sol.apk"], ["User-Agent: Sol-game"])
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


# ---- installing -------------------------------------------------------------

func install() -> void:
	## Hands the downloaded file to Android's package installer.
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
	GameLog.info("update", "Opening download link")
	OS.shell_open(DOWNLOAD)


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
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
