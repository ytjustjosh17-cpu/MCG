extends Node
## Start-up check for the Windows build, run only by CI:
##   Sol.exe --headless -- --smoke-exit
## The Updater adds this node when it sees the user arg --smoke-exit. It waits
## for the main scene, logs what the PC reports (screen, DPI, scale), checks
## the desktop switch came from the export (not from --desktop) and that the
## save lands in the stable "Sol" folder, then quits: 0 when all is well, 1
## when not. It writes the same lines to user://smoke.txt for the CI log.
## Never touches the network.

const RESULT := "user://smoke.txt"
const SETTLE_FRAMES := 30
const TIMEOUT_MS := 60000
const USER_DIR := "Sol"   # %APPDATA%\Sol on Windows; never change (saves live there)

var _lines := PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while get_tree().current_scene == null and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await get_tree().process_frame
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	var bad := PackedStringArray()

	var scene := get_tree().current_scene
	_say("main scene: %s" % (scene.scene_file_path if scene else "none"))
	if scene == null or scene.get_child_count() == 0:
		bad.append("the main scene did not load")

	_say("version %s, %s, display %s" % [ProjectSettings.get_setting("application/config/version", "?"),
		GameLog.os_text(), DisplayServer.get_name()])
	var s := DisplayServer.window_get_current_screen()
	_say("screen %s at %d dpi, scale %.2f, refresh %.0f Hz" % [str(DisplayServer.screen_get_size(s)),
		DisplayServer.screen_get_dpi(s), DisplayServer.screen_get_scale(s), DisplayServer.screen_get_refresh_rate(s)])
	_say("window %s, content scale %.2f, viewport %s" % [str(DisplayServer.window_get_size()),
		get_window().content_scale_factor, str(get_viewport().get_visible_rect().size)])
	_say("renderer %s, adapter %s" % [str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")),
		RenderingServer.get_video_adapter_name()])

	# The switch must come from the export's custom feature: the CI run passes
	# no --desktop, so a missing feature tag shows up here.
	_say("feature desktop %s, Kit.desktop %s" % [OS.has_feature("desktop"), Kit.desktop])
	if not OS.has_feature("desktop"):
		bad.append("the export has no \"desktop\" feature")
	if not Kit.desktop:
		bad.append("Kit.desktop is off")

	var udir := OS.get_user_data_dir().replace("\\", "/")
	_say("save folder %s" % udir)
	if udir.get_file() != USER_DIR or udir.contains("app_userdata"):
		bad.append("saves are not in a folder named \"%s\" (custom user dir unset?)" % USER_DIR)
	Game.save_game()
	if not FileAccess.file_exists(Game.SAVE_PATH):
		bad.append("the game did not save")

	for b in bad:
		_say("FAIL " + b)
	_say("SMOKE OK" if bad.is_empty() else "SMOKE FAILED")
	var f := FileAccess.open(RESULT, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_lines) + "\n")
		f.close()
	get_tree().quit(0 if bad.is_empty() else 1)


func _say(line: String) -> void:
	_lines.append(line)
	GameLog.info("smoke", line)
