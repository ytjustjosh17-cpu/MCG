extends SceneTree
## CasinoDecor and the casino sounds, headless:
##   godot --headless --path game -s res://tests/casino_decor_test.gd
## Every casino sound name the pages use has files that load; the room
## murmur loops without a seam; the speaker button flips Game.ui["cas_mute"]
## (saved with the settings) and every copy follows; the motion helpers land
## where they should with Reduce Motion on; each draw helper runs without a
## script error (when the headless renderer calls _draw at all).

const NAMES := ["chip", "chip_stack", "chip_pay", "card_deal", "card_flip", "shuffle", "dice_shake", "dice_land",
	"wheel_spin", "ball_tick", "ball_drop", "reel_spin", "reel_stop", "win_small", "win_big", "coin", "click"]

var fails := 0
# Loaded at run time: naming these classes in a -s script fails to compile
# (they use the Kit and Game autoloads, which don't exist yet then).
var D
var S
var U
var CG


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


func _run() -> void:
	await process_frame
	await process_frame
	var game = root.get_node("Game")
	var kit = root.get_node("Kit")
	D = load("res://scripts/casino_decor.gd")
	S = load("res://scripts/sfx.gd")
	U = load("res://scripts/ui.gd")
	CG = load("res://scripts/casino_game.gd")

	# Sounds: every name has 1 to 4 files and every file loads.
	for n in NAMES:
		_ok(S.CASINO.has(n), "sound '%s' is registered" % n)
	var missing: Array = []
	var count := 0
	for key in S.CASINO:
		var files: Array = S.CASINO[key][0]
		if files.is_empty() or files.size() > 4:
			missing.append("%s has %d files" % [key, files.size()])
		for f in files:
			count += 1
			var path: String = S.CASINO_DIR + str(f) + ".ogg"
			if not ResourceLoader.exists(path) or not (load(path) is AudioStream):
				missing.append(path)
	_ok(missing.is_empty(), "all %d casino sound files load %s" % [count, missing])
	_ok(S.group_of("click") == "ui" and S.group_of("chip") == "fx", "casino click follows the interface volume, the rest the effects")
	_ok(not S.is_casino("tap") and not S.is_casino("buy"), "the synth sounds are not casino sounds (the mute leaves them)")

	# The murmur: one second at 22050 Hz, looped, not silent, no seam.
	var w: AudioStreamWAV = S.murmur(1.0, 0.25, 7)
	var n := w.data.size() / 2
	_ok(n == S.RATE and w.loop_mode == AudioStreamWAV.LOOP_FORWARD and w.loop_end == n, "the murmur is a forward loop of the right length")
	var peak := 0
	for i in range(0, n, 7):
		peak = maxi(peak, absi(w.data.decode_s16(i * 2)))
	_ok(peak > 8000, "the murmur is not silent (peak %d)" % peak)
	var jump := absi(w.data.decode_s16((n - 1) * 2) - w.data.decode_s16(0))
	_ok(jump < 2500, "the loop point has no click (jump %d)" % jump)
	kit.sfx.ambience(true)
	_ok(kit.sfx.ambience_on(), "ambience(true) is remembered")
	kit.sfx.ambience(false)
	_ok(not kit.sfx.ambience_on(), "ambience(false) turns it off")
	for nm in NAMES:
		kit.sfx.play(nm)   # headless: silent, but no errors
	kit.sfx.play("no_such_sound")

	# The speaker button.
	game.ui.erase("cas_mute")
	_ok(not S.casino_muted(), "a save without cas_mute plays casino sounds")
	var holder := Control.new()
	root.add_child(holder)
	var b1: Button = D.mute_button()
	var b2: Button = D.mute_button()
	holder.add_child(b1)
	holder.add_child(b2)
	_ok(b1.custom_minimum_size.x >= 34.0 and b1.tooltip_text == "Mute casino sounds", "the button is at least 34 px and says what it does")
	b1.pressed.emit()
	_ok(S.casino_muted(), "a click mutes the casino")
	_ok(b1.tooltip_text == "Unmute" and b2.tooltip_text == "Unmute", "every speaker button follows (%s, %s)" % [b1.tooltip_text, b2.tooltip_text])
	_ok(bool(game.to_dict()["ui"].get("cas_mute", false)), "the choice is in the save (Game.ui)")
	b2.pressed.emit()
	_ok(not S.casino_muted() and b1.tooltip_text == "Mute casino sounds", "a second click (on another copy) unmutes")

	# Motion with Reduce Motion on: everything lands at once.
	var was: bool = game.reduce_motion
	game.reduce_motion = true
	var card := Control.new()
	card.size = Vector2(60, 84)
	holder.add_child(card)
	D.deal_to(card, Vector2(500, 0), Vector2(40, 30), 0.1)
	_ok(card.position == Vector2(40, 30), "deal_to lands at once under Reduce Motion")
	var flipped := [false]
	D.flip_card(card, func(): flipped[0] = true)
	_ok(flipped[0] and card.scale == Vector2.ONE, "flip_card shows the face at once under Reduce Motion")
	D.chip_slide(card, Vector2(5, 6))
	_ok(card.position == Vector2(5, 6), "chip_slide lands at once under Reduce Motion")
	game.reduce_motion = false
	D.chip_slide(card, Vector2(100, 120))
	await create_timer(0.6).timeout
	_ok(card.position.distance_to(Vector2(100, 120)) < 0.5, "chip_slide ends on its spot (%s)" % card.position)
	D.deal_to(card, Vector2(0, 0), Vector2(200, 10))
	await create_timer(0.6).timeout
	_ok(card.position.distance_to(Vector2(200, 10)) < 0.5 and absf(card.rotation) <= 0.031, "deal_to ends on its spot with a small tilt")
	game.reduce_motion = was

	# Textures are made once and reused.
	_ok(D.felt_texture() == D.felt_texture() and D.felt_texture().get_width() == D.FIBRE_TILE, "the felt texture is cached")
	_ok(D.radial_texture(1.6, true) == D.radial_texture(1.6, true), "radial textures are cached")

	# Lights and every draw helper.
	var lights: Control = D.Lights.new(18.0, 6.0)
	lights.size = Vector2(300, 120)
	holder.add_child(lights)
	lights.flash(0.3)
	var canvas := DrawProbe.new()
	canvas.D = D
	canvas.U = U
	canvas.CG = CG
	canvas.size = Vector2(800, 600)
	holder.add_child(canvas)
	canvas.queue_redraw()
	for i in 6:
		await process_frame
	if canvas.drawn:
		_ok(canvas.done, "every draw helper ran to the end")
	else:
		print("SKIP  the headless renderer did not call _draw")
	_ok(D._perimeter_point(Rect2(0, 0, 10, 20), 15.0) == Vector2(10, 5), "bulbs walk the edge clockwise")
	holder.queue_free()
	await process_frame
	print("Failures: ", fails)
	quit(1 if fails > 0 else 0)


class DrawProbe extends Control:
	var drawn := false
	var done := false
	var D
	var U
	var CG

	func _draw() -> void:
		drawn = true
		var r := Rect2(Vector2(20, 20), size - Vector2(40, 40))
		D.carpet(self, Rect2(Vector2.ZERO, size), 12.0)
		D.light_pool(self, size * 0.5, 200.0)
		D.wood_rail(self, r, 30.0, 14.0)
		D.felt(self, r.grow(-14.0), 16.0)
		D.leather_rail(self, Rect2(30, 400, 300, 60), 20.0, 12.0)
		D.brass_ring(self, Vector2(400, 300), 40.0, 48.0)
		D.brass_rect(self, Rect2(500, 50, 200, 100), 12.0, 3.0)
		D.neon_line(self, PackedVector2Array([Vector2(50, 50), Vector2(200, 60)]), U.NEON, 3.0, 1.0)
		D.neon_text(self, U.DISPLAY, Vector2(60, 120), "SOL SEVENS", 32, U.NEON, 0.8)
		D.bulbs(self, Rect2(500, 200, 200, 80), 18.0, 2)
		D.printed_arc_text(self, Vector2(400, 100), 260.0, PI * 0.3, PI * 0.7, "BLACKJACK PAYS 3 TO 2", 14)
		D.marquee(self, Rect2(450, 420, 300, 90), "SIC BO", 3)
		CG.draw_table(self, Rect2(40, 460, 300, 120), 20.0, 7.0)
		for t in 6:
			CG.draw_chip(self, Vector2(60 + t * 40, 300), 18.0, t, "1K")
		CG.draw_chip_stack(self, Vector2(340, 300), 18.0, 4, "2.5K", 3)
		D.felt(self, Rect2(400, 400, 120, 80), 0.0)          # square corners
		D.brass_rect(self, Rect2(540, 400, 120, 80), 2.0, 4.0)  # radius under the width
		D.vignette(self, Rect2(Vector2.ZERO, size))
		done = true
