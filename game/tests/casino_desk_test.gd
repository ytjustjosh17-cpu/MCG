extends SceneTree
## The casino on a computer (Kit.desktop): the lobby as a games library and
## every game laid out as a PC table, played with the mouse and the keys.
##   $G --headless --path . -s res://tests/casino_desk_test.gd -- --desktop
## Checks, at 1440 x 900 and at the smallest window (1024 x 640):
##   the lobby: a card for every game, Buy chips and Rules in the header, a card opens its game;
##   every game opens over the lobby (not in the inspector), the board beside a
##   rail, its name in the page header, Rules there, the rail inside the
##   window and its main button at least 28 units high;
##   keys: Space plays a round (stake saved), a held Space (echo) plays none,
##   Space under a pop-up plays none, Up raises the bet, Esc goes back to the
##   lobby; blackjack's H and S, roulette's Left and Right chips;
##   and that the money is the same as with clicks (a round's stake is taken once).

var fails := 0
var main
var g
var kit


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


func _settle(t := 0.05) -> void:
	for i in 4:
		await process_frame
	await create_timer(t).timeout
	await process_frame


func _key(k: Key, echo := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		e.echo = echo and down
		root.push_input(e, true)
		await process_frame
	await _settle(0.1)


func _click(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e, true)
		await process_frame
	await _settle(0.15)


func _lobby() -> Control:
	return main._pages[6] if main._pages.size() > 6 else null


func _inside(c: Control) -> bool:
	return Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0).encloses(c.get_global_rect())


func _hover_ok(b: BaseButton) -> bool:
	## A look of its own under the mouse: drawn by the control, a hover style
	## that differs from the normal one, or a hover text colour.
	if b.has_meta("own_hover"):
		return true
	var n := b.get_theme_stylebox("normal")
	var h := b.get_theme_stylebox("hover")
	if n is StyleBoxFlat and h is StyleBoxFlat:
		if (n as StyleBoxFlat).bg_color != (h as StyleBoxFlat).bg_color or (n as StyleBoxFlat).border_color != (h as StyleBoxFlat).border_color:
			return true
	elif n != h and not h is StyleBoxEmpty:
		return true
	return b.get_theme_color("font_hover_color") != b.get_theme_color("font_color")


func _no_hover(roots: Array) -> Array:
	var bad: Array = []
	for rc in roots:
		if rc == null:
			continue
		for b in (rc as Node).find_children("*", "BaseButton", true, false):
			var bb := b as BaseButton
			if bb.is_visible_in_tree() and bb.mouse_filter != Control.MOUSE_FILTER_IGNORE and not _hover_ok(bb):
				bad.append("%s '%s'" % [bb.get_class(), String(bb.get("text"))])
	return bad


func _run() -> void:
	Engine.max_fps = 0
	g = root.get_node("Game")
	kit = root.get_node("Kit")
	_ok(bool(kit.desktop), "Kit.desktop is on (run with -- --desktop)")
	if not bool(kit.desktop):
		print("Failures: ", fails)
		quit(1)
		return
	root.size = Vector2i(1440, 900)
	g.reset_game(true)
	g.ui["guide_done"] = true
	g.reduce_motion = true
	g.streak_day = g._today()
	g.streak_unseen = []
	g.counters["rivals"] = float(Data.RIVALS.size())
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _settle(0.6)
	g.cash = 5.0e9
	g.grant_node("u_casino")
	g.grant_node("u_tables")
	g.buy_chips(2.0e6)
	while kit.close_top():
		await _settle(0.2)
	main.show_page(6)
	await _settle(0.5)
	var lobby = _lobby()
	_ok(lobby != null and lobby.get("_desk") != null, "the Casino section is the desktop lobby")
	if lobby == null or lobby.get("_desk") == null:
		print("Failures: ", fails)
		quit(1)
		return
	var desk = lobby._desk
	_ok(kit.sfx != null, "the sound player is there (the murmur checks below mean something)")
	_ok(kit.sfx == null or kit.sfx.ambience_on(), "the room murmur is on in the lobby")
	var bjc = desk._cards.get("blackjack")
	_ok(bjc != null and String(bjc.tooltip_text).contains("no jackpot"), "blackjack's card says it has no jackpot (%s)" % (bjc.tooltip_text if bjc != null else "none"))
	_ok(desk._cards.size() == lobby.GAMES.size(), "the casino floor shows every game (%d)" % desk._cards.size())
	# The number on each card is the game's own return (from Data).
	var ret_ok := true
	for gm in lobby.GAMES:
		var cd = desk._cards.get(String(gm[0]))
		if cd == null or cd.ret_t != ("%.1f%%" % float(Data.CASINO_RETURN[String(gm[0])])):
			ret_ok = false
	_ok(ret_ok, "every card shows its game's pays back from Data")
	var actions: Array = lobby.header_right.get_children().filter(func(b): return b is Button).map(func(b): return String((b as Button).text))
	_ok(actions.has("Buy chips") and actions.has("Cash out") and actions.has("Stats") and actions.has("Rules"), "Buy chips, Cash out, Stats and Rules are the header's actions %s" % [actions])
	_ok(lobby.header_right.get_children().any(func(b): return b.is_in_group("cas_mute")), "the casino's speaker sits in the header")
	# The chip rate beside them is the rate the game uses: buy X, chips up X
	# and cash down X; cash out X, cash up X.
	_ok(desk._rate_l != null and desk._rate_l.is_visible_in_tree() and desk._rate_l.text == desk.RATE_TEXT, "the chip rate shows beside Buy chips")
	var cash0: float = g.cash
	var k0: float = g.chips()
	g.buy_chips(1000.0)
	var bought: bool = absf(g.chips() - k0 - 1000.0) < 0.001 and absf(cash0 - g.cash - 1000.0) < 0.001
	g.cash_out(500.0)
	var sold: bool = absf(g.cash - (cash0 - 500.0)) < 0.001
	_ok(bought and sold and desk.RATE_TEXT.contains("1 to 1") and desk.RATE_TEXT.contains("no fee"), "chips really swap 1 to 1 with cash, no fee")
	# A fresh casino: no empty Continue, cards point.
	lobby.refresh()
	await _settle(0.2)
	_ok(not desk._recent_wrap.visible, "no Continue before a game is played")
	var rb: Button = desk._cards.get("forge")
	_ok(rb != null and rb.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "a game's card shows a hand cursor")
	# The floor's second row: Tables, then Arcade (phones keep High tables).
	_ok(desk._groups.has("Tables") and desk._groups.has("Arcade") and desk._groups["Arcade"]["ids"] == ["races", "tower"], "the PC floor groups Tables and Arcade")
	# A number key opens its game (keys run in floor order: 2 is Red Sun Classic).
	await _key(KEY_2)
	var kp: Control = lobby.hosted_game()
	_ok(kp != null and kp.get_script().resource_path.ends_with("slots_page.gd") and g.casino_game == "classic", "key 2 opens Red Sun Classic from the lobby")
	if kp != null:
		lobby.close_game()
		await _settle(0.3)
	g.ui["casino_recent"] = []
	# A 1366 x 768 laptop sees every game without scrolling.
	root.size = Vector2i(1366, 768)
	await _settle(0.4)
	var seen := 0
	for gm in lobby.GAMES:
		var r: Button = desk._cards.get(String(gm[0]))
		if r != null and r.get_global_rect().end.y <= 768.0:
			seen += 1
	_ok(seen == lobby.GAMES.size(), "at 1366 x 768 %d of %d games are in view (all)" % [seen, lobby.GAMES.size()])
	root.size = Vector2i(1440, 900)
	await _settle(0.3)
	# A click on a card opens that game over the lobby.
	lobby.scroll.ensure_control_visible(desk._cards["plinko"])
	await _settle(0.2)
	await _click(desk._cards["plinko"])
	var pg: Control = lobby.hosted_game()
	_ok(pg != null and pg.get_script().resource_path.ends_with("plinko_page.gd"), "a click on a game's card opens it in the casino page")
	_ok(kit.sfx == null or kit.sfx.ambience_on(), "the room murmur keeps on with a game open")
	_ok(main._stack.is_empty(), "the game is not in the inspector")
	if pg != null:
		# Space drops a ball: one stake, saved.
		var bet0 := float(g.counters.get("casino_bet", 0.0))
		await _key(KEY_UP)
		var bb = pg.find_bet_bar()
		var v0: float = bb.value
		await _key(KEY_DOWN)
		_ok(bb.value < v0, "Up and Down step the bet (%s then %s)" % [v0, bb.value])
		await _key(KEY_SPACE)
		var bet1 := float(g.counters.get("casino_bet", 0.0))
		_ok(absf(bet1 - bet0 - bb.value) < 0.01, "Space plays one round (stake %s)" % (bet1 - bet0))
		await _settle(0.5)
		await _key(KEY_SPACE, true)
		_ok(absf(float(g.counters.get("casino_bet", 0.0)) - bet1) < 0.001, "a held Space (key repeat) plays nothing")
		kit.alert("Test", "A pop-up", [{"text": "OK", "style": "plain"}])
		await _settle(0.2)
		await _key(KEY_SPACE)
		_ok(absf(float(g.counters.get("casino_bet", 0.0)) - bet1) < 0.001, "Space under a pop-up plays nothing")
		await _key(KEY_ESCAPE)
		_ok(not kit.has_open() and lobby.hosted_game() == pg, "Esc closes the pop-up only")
		# M mutes the casino and M again unmutes it; the speaker follows.
		var m0 := bool(g.ui.get("cas_mute", false))
		await _key(KEY_M)
		var m1 := bool(g.ui.get("cas_mute", false))
		await _key(KEY_M)
		_ok(m1 != m0 and bool(g.ui.get("cas_mute", false)) == m0 and String(pg.mute_b.tooltip_text).contains("(M)"), "M toggles the casino's sound (%s, %s)" % [m1, pg.mute_b.tooltip_text])
		await _settle(1.5)
		await _key(KEY_ESCAPE)
		_ok(lobby.hosted_game() == null and lobby.scroll.visible, "Esc goes back to the lobby")
	lobby.refresh()
	await _settle(0.2)
	_ok(desk._recent_wrap.visible and desk._recent_box.get_child_count() >= 1, "Continue shows the game just played")
	# With the inspector open beside it (Stats), the folded lobby and the
	# stats table stay inside their margins, at a laptop size and the smallest.
	main.push(load("res://scripts/casino_stats_page.gd").new(), true)
	for wsize in [Vector2i(1366, 768), Vector2i(1024, 640)]:
		root.size = wsize
		await _settle(0.5)
		var lobby_end: float = desk.get_global_rect().end.x
		var head_end: float = lobby.header_right.get_global_rect().end.x
		var sp = main._stack.back() if not main._stack.is_empty() else null
		# The pane's own 16 inset on the right, measured from the window (the
		# page itself once grew past the window, taking the table with it).
		var st_end: float = sp._table.get_global_rect().end.x if sp != null else INF
		var all_end: float = sp.body.get_global_rect().end.x if sp != null else INF
		var st_ok: bool = sp != null and sp.get_global_rect().end.x <= wsize.x + 0.5 and st_end <= wsize.x - 16.0 + 0.5 and all_end <= wsize.x - 16.0 + 0.5
		_ok(lobby_end <= head_end + 0.5 and st_ok, "at %dx%d with Stats open the lobby ends by its header (%d, %d) and the stats panels end 16 inside the window (%d, %d)" % [wsize.x, wsize.y, int(lobby_end), int(head_end), int(all_end), int(st_end)])
	while not main._stack.is_empty():
		main.pop()
		await _settle(0.4)
	root.size = Vector2i(1440, 900)
	await _settle(0.3)
	# Hover on everything clickable in the lobby, and the lobby uses the width.
	var no_hover := _no_hover([lobby])
	_ok(no_hover.is_empty(), "every button in the lobby has a hover look %s" % [no_hover])
	root.size = Vector2i(1920, 1080)
	await _settle(0.4)
	var lw: float = desk.get_global_rect().size.x
	_ok(lw >= 0.6 * 1920.0, "the lobby spans %d of 1920 (at least 60%%)" % int(lw))
	root.size = Vector2i(1440, 900)
	await _settle(0.3)
	# Every game at three sizes: beside, rail in the window, header title, Rules;
	# hover on every button; at 1920 the table and its rail use the width.
	for size in [Vector2i(1920, 1080), Vector2i(1440, 900), Vector2i(1024, 640)]:
		root.size = size
		await _settle(0.3)
		for gm in lobby.GAMES:
			var gid := String(gm[0])
			lobby._on_game(gid)
			await _settle(0.4)
			var gp = lobby.hosted_game()
			if gp == null:
				_ok(false, "%s opens" % gid)
				continue
			var tag := "%s at %dx%d" % [gid, size.x, size.y]
			var go = gp.go_button()
			var ok: bool = gp.beside and gp._rail.is_visible_in_tree() and _inside(gp._rail) and go != null and _inside(go) \
				and go.size.y >= 28.0 and gp.title_row == null and gp._title_label.text == gp.title \
				and gp.rules_b != null and gp.rules_b.is_visible_in_tree() and _inside(gp.area)
			_ok(ok, "%s: board beside a rail in the window, main button %s, title in the header" % [tag, go.size if go != null else Vector2.ZERO])
			var keys_ok: bool = gp._keys_l is HFlowContainer and gp._keys_l.get_child_count() >= 3
			for pr in gp._keys_l.get_children():
				var labs: Array = (pr as Node).find_children("*", "Label", true, false)
				if labs.size() > 1 and absf((labs[0] as Control).get_global_rect().position.y - (labs[labs.size() - 1] as Control).get_global_rect().position.y) > 1.0:
					keys_ok = false
			_ok(keys_ok, "%s: the keys line keeps each key with its word" % tag)
			var kt: String = gp._keys_l.tooltip_text
			var line_keys: Array = gp._keys_l.get_children().map(func(pr): return String(((pr as Node).get_child(0) as Label).text))
			_ok(line_keys.has("Space") and line_keys.has("I") and line_keys.has("M") and line_keys.has("Esc") and line_keys.size() == 4 and kt.contains("M mute") and kt.contains("Esc"), "%s: one keys line (Space, I, M, Esc), every key in its tooltip %s" % [tag, line_keys])
			var mi: int = gp.mute_b.get_index() if gp.mute_b != null else -1
			_ok(gp.mute_b != null and gp.mute_b.get_parent() == gp.header_right and mi == gp.rules_b.get_index() + 1, "%s: the speaker sits right of Rules" % tag)
			# The money sits just above the bet bar (no dead gap between them).
			var st_end: float = gp.status.get_global_rect().end.y
			var dk_top: float = gp.dock.get_global_rect().position.y
			_ok(gp.status.get_index() < gp.dock.get_index() and dk_top - st_end <= 60.0, "%s: chips and win sit just above the bet (%d px)" % [tag, int(dk_top - st_end)])
			if size.x == 1920:
				var span: float = gp._rail.get_global_rect().end.x - gp.area.get_global_rect().position.x
				_ok(span >= 0.6 * 1920.0, "%s: the table and rail span %d (at least 60%%)" % [tag, int(span)])
			elif size.x == 1440:
				var nh := _no_hover([gp._rail, gp.header_right, gp.area])
				_ok(nh.is_empty(), "%s: every button has a hover look %s" % [tag, nh])
			lobby.close_game()
			await _settle(0.2)
	root.size = Vector2i(1440, 900)
	await _settle(0.3)
	# Blackjack on the keys: Space deals, S stands, the hand is paid once.
	lobby._on_game("blackjack")
	await _settle(0.5)
	var bj = lobby.hosted_game()
	if bj != null:
		var before: float = g.chips()
		await _key(KEY_SPACE)
		await _settle(1.2)
		var dealt: bool = bj._bj.phase != "idle" or bj._settled
		_ok(dealt and g.chips() < before + bj._paid + 0.01, "blackjack: Space deals")
		if bj._bj.phase == "player":
			_ok(bj.is_busy(), "blackjack: busy while a hand is in play (the rail waits)")
			await _key(KEY_SPACE)
			await _settle(0.3)
			_ok(bj._bj.phase == "player", "blackjack: Space mid-hand does not stand")
			await _key(KEY_S)
			await _settle(2.5)
		_ok(bj._bj.phase != "player", "blackjack: S stands")
		var t_idle := Time.get_ticks_msec()
		while bj.is_busy() and Time.get_ticks_msec() - t_idle < 6000:
			await _settle(0.2)
		_ok(not bj.is_busy(), "blackjack: not busy once the result has shown")
		lobby.close_game()
		await _settle(0.3)
	# Video poker: keys 1 to 5 hold the cards; busy while the draw turns over.
	lobby._on_game("poker")
	await _settle(0.5)
	var vp = lobby.hosted_game()
	if vp != null:
		await _key(KEY_SPACE)
		await _settle(0.8)
		if vp._phase == "hold":
			await _key(KEY_1)
			await _key(KEY_3)
			_ok(vp._holds == [true, false, true, false, false], "poker: keys 1 and 3 hold those cards (%s)" % [vp._holds])
			await _key(KEY_1)
			_ok(not vp._holds[0], "poker: 1 again frees the card")
			vp._on_go()
			_ok(vp.is_busy() or Motion.reduced(), "poker: busy while the drawn cards turn over")
			var t_vp := Time.get_ticks_msec()
			while vp.is_busy() and Time.get_ticks_msec() - t_vp < 5000:
				await _settle(0.2)
			_ok(not vp.is_busy() and vp._phase == "idle", "poker: idle again after the draw")
		else:
			_ok(false, "poker: Space deals (phase %s)" % vp._phase)
		lobby.close_game()
		await _settle(0.3)
	# Roulette: Right picks the next chip.
	lobby._on_game("roulette")
	await _settle(0.5)
	var rp = lobby.hosted_game()
	if rp != null:
		var c0: float = rp._chip
		await _key(KEY_RIGHT)
		_ok(rp._chip > c0, "roulette: Right picks a bigger chip (%s to %s)" % [c0, rp._chip])
		await _key(KEY_LEFT)
		_ok(is_equal_approx(rp._chip, c0), "roulette: Left goes back")
		# The whole mat on a computer: no tabs, every bet's cell in view on
		# the felt, none on another, and a click on one places a chip there.
		var mat_r: Rect2 = rp._mat.get_global_rect().grow(0.5)
		var rects: Array = []
		var cells_ok: bool = rp._full and not rp._tabs.is_visible_in_tree() and rp._cells.size() == 49
		for k in rp._cells.keys():
			var cb: Button = rp._cells[k]
			var cr := cb.get_global_rect()
			if not cb.is_visible_in_tree() or not mat_r.encloses(cr) or not _inside(cb):
				cells_ok = false
			for o in rects:
				if (o as Rect2).grow(-0.5).intersects(cr.grow(-0.5)):
					cells_ok = false
			rects.append(cr)
		_ok(cells_ok, "roulette: one whole mat, all 49 bets in view, none overlapping, no tabs")
		var z: Button = rp._cells["straight:0"]
		var c1: Button = rp._cells["column:1"]
		var n1: Button = rp._cells["straight:1"]
		var n3: Button = rp._cells["straight:3"]
		_ok(z.size.y > 2.5 * n1.size.y and absf(c1.get_global_rect().get_center().y - n1.get_global_rect().get_center().y) < 1.0 \
			and n3.global_position.y < n1.global_position.y and rp._wheel.get_parent() == rp._wheel_slot and rp._wheel.is_visible_in_tree(),
			"roulette: zero down three rows, 3 above 1, Col 1 at the end of 1's row, the wheel above the mat")
		await _click(rp._cells["straight:17"])
		await _click(rp._cells["red"])
		_ok(rp._bets.has("straight:17") and rp._bets.has("red"), "roulette: a click on the mat places a chip (%s)" % [rp._bets.keys()])
		await _key(KEY_C)
		await _key(KEY_TAB)
		_ok(not rp._tabs.is_visible_in_tree(), "roulette: Tab does nothing with the whole mat")
		# A resize with a game open keeps the desktop sizes (no second shrink).
		var go_h: float = rp.go_button().size.y
		root.size = Vector2i(1024, 640)
		await _settle(0.4)
		root.size = Vector2i(1440, 900)
		await _settle(0.4)
		_ok(absf(rp.go_button().size.y - go_h) < 0.5 and rp.go_button().size.y >= 40.0, "a resize keeps the main button's size (%s then %s)" % [go_h, rp.go_button().size.y])
		# With the inspector open beside the game, Esc closes the inspector first.
		main.push(load("res://scripts/casino_stats_page.gd").new(), true)
		await _settle(0.6)
		# The board beside the inspector is too narrow for the whole mat:
		# the tabs come back, every cell still a fair size.
		var n7: Button = rp._cells["straight:7"]
		_ok(not rp._full and rp._tabs.is_visible_in_tree() and n7.size.x >= 30.0, "roulette with the inspector open: the tabbed mat, cells %s" % n7.size)
		await _key(KEY_ESCAPE)
		await _settle(0.4)
		_ok(lobby.hosted_game() == rp and main._stack.is_empty(), "Esc closes the inspector before the game")
		_ok(rp._full and not rp._tabs.is_visible_in_tree() and rp._wheel.is_visible_in_tree(), "roulette: the inspector closed, the whole mat and the wheel are back")
		lobby.close_game()
		await _settle(0.3)
	# A game pushed into the inspector (as a plain page) still works there,
	# laid out down the page.
	var ip = load("res://scripts/roulette_page.gd").new()
	main.push(ip, true)
	await _settle(0.8)
	var ig = ip.go_button()
	_ok(not ip.beside and ig != null and _inside(ig), "a game in the inspector lays out down the page, main button in the window")
	_ok(not ip._full and ip._tabs.is_visible_in_tree(), "roulette in the inspector keeps its Numbers and Outside tabs")
	while not main._stack.is_empty():
		main.pop()
		await _settle(0.4)
	# Another section ends the game, as leaving it does on a phone.
	lobby._on_game("tower")
	await _settle(0.4)
	main.show_page(0)
	await _settle(0.4)
	_ok(lobby.hosted_game() == null, "leaving the Casino section closes the game")
	_ok(kit.sfx == null or not kit.sfx.ambience_on(), "leaving the Casino section stops the room murmur")
	print("Failures: ", fails)
	quit(1 if fails > 0 else 0)
