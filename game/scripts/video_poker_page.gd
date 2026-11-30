class_name VideoPokerPage
extends CasinoGame
## Video poker, Jacks or Better (9/6). Deal five cards, tap the ones to keep,
## draw. A fresh deck every hand. Money: the bet is taken (and saved) at Deal;
## at Draw the result is worked out and paid at once, then the new cards flip
## over. Leaving mid-hand draws with what you held and pays it; if the app is
## killed mid-hand the stake was already taken, so that hand is lost.

const CARD := Vector2(64, 88)

var _pm := PokerMath.new()
var _phase := "idle"        # idle, hold, show
var _holds := [false, false, false, false, false]
var _bet_now := 0.0
var _hidden_win := 0.0
var _last := ""             # last result id
var _cards: Array = []      # CardSlot x5
var _pay: PayTable
var _result: Label
var _tip: Label
var _bet: BetBar
var _go: Button
var _hint: Button
var _hold_l: Label          # short screens (no room for the pay table): what you hold now


func _init() -> void:
	super("Video poker", true)


func play_button() -> Button:
	return _go


func finish_for_test() -> void:
	if _phase == "hold":
		_on_go()
	await get_tree().create_timer(0.3).timeout


func build_game() -> void:
	var felt := PanelContainer.new()
	var fsb := StyleBoxEmpty.new()   # the cabinet is drawn below; this only pads the content
	fsb.content_margin_left = 8    # five cards just fit a 358 px column
	fsb.content_margin_right = 8
	fsb.content_margin_top = 16
	fsb.content_margin_bottom = 16
	felt.add_theme_stylebox_override("panel", fsb)
	felt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# A machine cabinet: a bevelled frame around a lit green screen.
	felt.draw.connect(func():
		var face := CasinoGame.draw_frame(felt, Rect2(Vector2.ZERO, felt.size), 18.0, UI.FELT.darkened(0.15))
		for k in 4:
			var t := float(k + 1) / 5.0
			var rr := Rect2(face.position + face.size * t * 0.15, face.size * (1.0 - t * 0.3))
			felt.draw_colored_polygon(UI.rounded_rect_poly(rr, 12.0), Color(UI.FELT.lightened(0.05), 0.25)))
	area.add_child(felt)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 10)
	fv.alignment = BoxContainer.ALIGNMENT_CENTER
	felt.add_child(fv)
	_pay = PayTable.new()
	_pay.size_flags_vertical = Control.SIZE_EXPAND_FILL   # takes the room left; hides on a short screen
	fv.add_child(_pay)
	_result = UI.label("", 17, UI.TEXT, true)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fv.add_child(_result)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4 if not Kit.desktop else 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	fv.add_child(row)
	for i in 5:
		var cs := CardSlot.new(i)
		cs.pressed.connect(func(): _toggle(cs.index))
		row.add_child(cs)
		_cards.append(cs)
	# Under the cards: a hint while idle, "Suggest holds" while holding.
	var under := CenterContainer.new()
	under.custom_minimum_size = Vector2(0, 48)
	fv.add_child(under)
	_tip = UI.label("Pair of jacks or better pays", 13, UI.FELT_LINE)
	under.add_child(_tip)
	_hint = UI.pill("Suggest holds", Color(UI.INK, 0.35), UI.TEXT, 15, 24)
	_hint.custom_minimum_size = Vector2(168, 48)
	_hint.pressed.connect(_on_hint)
	Kit.press_fx(_hint)
	under.add_child(_hint)
	_hold_l = UI.label("", 15, UI.GOLD, true)
	_hold_l.clip_text = true
	_hold_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hold_l.visible = false
	dock.add_child(_hold_l)
	_bet = BetBar.new()
	_bet.key = game_id()
	dock.add_child(_bet)
	_go = primary("Deal", _on_go)
	dock.add_child(_go)
	tree_exiting.connect(_settle_on_leave)
	if Kit.desktop:
		felt.resized.connect(func(): _fit_cards(felt))
	_show_idle_line()


func in_jackpot() -> bool:
	return false


func desk_board_max() -> Vector2:
	## A computer: a wider machine, so five big cards sit side by side.
	return Vector2(1120, board_max().y * DESK_BOARD_K)


func rail_info_content() -> Control:
	## The rail: how it plays only. The pays are on the machine, where the
	## hand you hold lights up (the Rules sheet keeps them too).
	return how_to(["Deal five cards.", "Tap the cards to keep, then draw.", "Pays are times your bet."])


func _fit_cards(felt: Control) -> void:
	## A computer: the cards as big as the machine allows (at most 200 wide),
	## with the pays, the result line and Suggest holds still fitting under.
	if felt.size.x < 100.0:
		return
	var w := (felt.size.x - 16.0 - 4.0 * 12.0) / 5.0 * 0.92
	var h_room := felt.size.y - 32.0 - 30.0 - 48.0 - 40.0 - 26.0 - 150.0
	var cw := floorf(clampf(minf(w, h_room * CARD.x / CARD.y), CARD.x, 200.0))
	var sz := Vector2(cw, floorf(cw * CARD.y / CARD.x))
	for c in _cards:
		(c as CardSlot).set_card(sz)


func go_word() -> String:
	return "deal, draw"


func game_id() -> String:
	return "poker"


func details_text(_extra := "") -> String:
	return super("A fresh deck every hand. Tap Suggest holds to see the best play.")


func info_content() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.add_child(how_to(["Deal five cards.", "Tap the cards to keep, then draw.", "Pays are times your bet."]))
	var gap := Control.new()   # a small gap before the pay table
	gap.custom_minimum_size.y = 6
	box.add_child(gap)
	for p in PokerMath.PAYTABLE:
		box.add_child(pay_line(String(p[1]), "×%d" % int(p[2]), String(p[0]) == _last))
	return box


func _show_idle_line() -> void:
	_result.text = "Jacks or better"
	_result.add_theme_color_override("font_color", UI.TEXT)


func refresh() -> void:
	if _go == null:
		return
	_bet.locked = _phase == "hold"
	_bet.refresh()
	status.set_chips(Game.chips() - _hidden_win)
	_go.text = "Draw" if _phase == "hold" else "Deal · " + Game.money_short(_bet.value)
	set_go(_go, _phase != "show")
	_hint.visible = _phase == "hold"
	_tip.visible = _phase != "hold"
	for c in _cards:
		(c as CardSlot).choosing = _phase == "hold"
	# While you choose, the row of the hand you already hold is outlined; after
	# the draw, the winning row is filled.
	var now := PokerMath.evaluate(_pm.hand) if _phase == "hold" else ""
	_pay.soft = _phase == "hold"
	_pay.highlight = _last if _phase == "idle" else now
	_hold_l.visible = _page_size().y < SHORT_H and _phase == "hold"   # a short table has no room for the pays
	_hold_l.text = ("You hold: %s · ×%d" % [PokerMath.name_of(now), int(PokerMath.pays(now))]) if now != "" else "You hold: nothing yet"
	_hold_l.add_theme_color_override("font_color", UI.GOLD if now != "" else UI.SUB)


func layout_changed_game(_landscape: bool) -> void:
	refresh()


func _toggle(i: int) -> void:
	if _phase != "hold":
		return
	Kit.haptic("selection")
	_holds[i] = not _holds[i]
	_cards[i].held = _holds[i]


func _on_hint() -> void:
	if _phase != "hold":
		return
	Kit.tick()
	_holds = PokerMath.auto_hold(_pm.hand)
	for i in 5:
		_cards[i].held = _holds[i]


func _on_go() -> void:
	if _phase == "show":
		Motion.shake(_go)   # the drawn cards are still turning: no new hand yet
		return
	if _phase == "hold":
		hold_taps()
		_draw_now(true)
		return
	_bet.refresh()
	var bet := _bet.value
	if bet > Game.chips() + 0.001:
		Kit.toast("Not enough chips")
		Motion.shake(_go)
		offer_chips()
		return
	if not Game.casino_stake(bet, 1.0, false):
		Kit.toast("Over the table limit")
		Motion.shake(_go)
		return
	Kit.sound("tap")
	hold_taps()   # Deal becomes Draw under the finger: a double tap only deals
	_bet_now = bet
	_last = ""
	_pm.deal()
	_holds = [false, false, false, false, false]
	_phase = "hold"
	status.clear_win()
	_result.text = ("Click" if Kit.desktop else "Tap") + " cards to hold, then draw"
	_result.add_theme_color_override("font_color", UI.TEXT)
	for i in 5:
		_cards[i].held = false
		_cards[i].show_card(_pm.hand[i], float(i) * 0.06)
	refresh()


func _draw_now(animate: bool) -> void:
	_pm.draw(_holds)
	var id := PokerMath.evaluate(_pm.hand)
	var win := _bet_now * PokerMath.pays(id)
	var paid := Game.casino_pay(win, false) if win > 0.0 else 0.0   # paid and saved before the cards turn
	_phase = "show"
	_last = id
	if not animate:
		return
	_hidden_win = paid
	var k := 0
	for i in 5:
		if not _holds[i]:
			_cards[i].show_card(_pm.hand[i], float(k) * 0.08)
			k += 1
	var wait := Motion.d(0.35 + 0.08 * float(k))
	var stake := _bet_now
	get_tree().create_timer(wait).timeout.connect(func():
		if not is_instance_valid(self):
			return
		_hidden_win = 0.0
		if paid > 0.0:
			_result.text = PokerMath.name_of(id) + ("" if paid > stake + 0.001 else ", bet back")
			_result.add_theme_color_override("font_color", UI.GOLD if paid > stake + 0.001 else UI.TEXT)
		else:
			_result.text = "No win"
			_result.add_theme_color_override("font_color", UI.SUB)
		_phase = "idle"
		win_fx(paid, stake, 25.0)
		refresh())
	refresh()


func _settle_on_leave() -> void:
	## Leaving mid-hand draws with the cards held and pays the result.
	if _phase == "hold":
		_draw_now(false)


class CardSlot extends Button:
	var index := 0
	var held := false:
		set(v):
			held = v
			queue_redraw()
	var choosing := false:   # the hold step: unheld cards show a quiet HOLD tag
		set(v):
			choosing = v
			queue_redraw()
	var _face: TextureRect
	var _card: Dictionary = {}
	var card := VideoPokerPage.CARD   # its size (a computer deals them bigger)
	var tag_h := 17.0

	func _init(i := 0) -> void:
		index = i
		focus_mode = Control.FOCUS_NONE
		flat = true
		custom_minimum_size = Vector2(card.x, card.y + 22)
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_face = TextureRect.new()
		_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_face.size = card
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.texture = load("res://assets/cards/cardBack.png")
		add_child(_face)

	func set_card(sz: Vector2) -> void:
		## A computer: a bigger card and HOLD tag.
		if sz == card:
			return
		card = sz
		tag_h = 17.0 if sz.x < 100.0 else 24.0
		_face.size = sz
		_face.pivot_offset = sz * 0.5
		custom_minimum_size = Vector2(sz.x, sz.y + tag_h + 5.0)
		queue_redraw()

	func show_card(c: Dictionary, delay: float) -> void:
		_card = c
		var tex := load("res://assets/cards/" + BlackjackMath.card_file(c)) as Texture2D
		if Motion.reduced():
			_face.texture = tex
			return
		# A quick flip: squash to nothing, swap the face, open again.
		_face.pivot_offset = card * 0.5
		var t := create_tween()
		t.tween_interval(delay)
		t.tween_property(_face, "scale:x", 0.0, Motion.d(0.1))
		t.tween_callback(func(): _face.texture = tex)
		t.tween_property(_face, "scale:x", 1.0, Motion.d(0.12))

	func _draw() -> void:
		# A soft shadow under the card (the card face itself is a child, drawn on top).
		draw_colored_polygon(UI.rounded_rect_poly(Rect2(Vector2(2, 4), card), 6.0), Color(UI.INK, 0.45))
		var r := Rect2(Vector2(4, card.y + 3), Vector2(size.x - 8, tag_h))
		var fs := 13 if tag_h < 20.0 else 15
		var ty := 13.0 if tag_h < 20.0 else r.size.y * 0.5 + float(fs) * 0.36   # phones as they were
		if held:
			draw_colored_polygon(UI.rounded_rect_poly(Rect2(Vector2(-5, -5), card + Vector2(10, 10)), 9.0), Color(UI.GOLD, 0.25))
			draw_polyline(UI.rounded_rect_poly(Rect2(Vector2(-2, -2), card + Vector2(4, 4)), 7.0), UI.GOLD, 2.5, true)
			draw_colored_polygon(UI.rounded_rect_poly(r, r.size.y * 0.5), UI.GOLD)
			draw_string(UI.SEMI, r.position + Vector2(0, ty), "HELD", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UI.INK)
		elif choosing:
			draw_polyline(UI.rounded_rect_poly(r, r.size.y * 0.5), Color(UI.TEXT, 0.4), 1.2, true)
			draw_string(UI.SEMI, r.position + Vector2(0, ty), "HOLD", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UI.SUB)


class PayTable extends Control:
	## The pays on the felt, quiet, as on a real machine; the winning hand lights gold.
	var highlight := "":
		set(v):
			if v != highlight:
				highlight = v
				queue_redraw()
	var soft := false:   # the hand you hold before the draw: an outline, not a fill
		set(v):
			if v != soft:
				soft = v
				queue_redraw()

	func _draw() -> void:
		## Two columns (five rows and four), half the height of one long list.
		var n := PokerMath.PAYTABLE.size()
		var per := int(ceil(float(n) / 2.0))
		var fs := 13 if not Kit.desktop else 15   # a computer reads it from further back
		var h := minf(18.0 if not Kit.desktop else 24.0, (size.y - 26.0) / float(per))
		if h < 14.0:
			return   # too short to read: the i sheet has the pays
		if h < 20.0:
			fs = 13
		var tot := h * float(per) + 26.0
		var pw := size.x - 8.0 if not Kit.desktop else minf(size.x - 8.0, 760.0)   # a computer: a panel, not a banner
		var pr := Rect2(Vector2(floorf((size.x - pw) * 0.5), (size.y - tot) * 0.5), Vector2(pw, tot))
		draw_colored_polygon(UI.rounded_rect_poly(pr, 10.0), Color(UI.INK, 0.45))
		draw_polyline(UI.rounded_rect_poly(pr, 10.0), Color(UI.GOLD, 0.3), 1.0, true)
		draw_string(UI.SEMI, Vector2(pr.position.x, pr.position.y + 16), "JACKS OR BETTER · PAYS × BET", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, fs, UI.GOLD)
		var y0 := pr.position.y + 22.0
		var cw := (pr.size.x - 8.0) / 2.0
		draw_line(Vector2(pr.position.x + 4.0 + cw, y0), Vector2(pr.position.x + 4.0 + cw, y0 + h * float(per)), Color(UI.GOLD, 0.2), 1.0)
		for i in n:
			var p: Array = PokerMath.PAYTABLE[i]
			var col_i := i / per
			var x := pr.position.x + 4.0 + cw * float(col_i)
			var y := y0 + h * float(i % per)
			var on := String(p[0]) == highlight
			var lit := on and not soft
			if lit:
				draw_colored_polygon(UI.rounded_rect_poly(Rect2(Vector2(x + 2, y), Vector2(cw - 4, h)), 6.0), UI.GOLD)
			elif on:
				draw_polyline(UI.rounded_rect_poly(Rect2(Vector2(x + 2, y), Vector2(cw - 4, h)), 6.0), UI.GOLD, 1.5, true)
			var tc: Color = UI.INK if lit else (UI.GOLD if on else Color(UI.TEXT, 0.8))
			var ly := y + h * 0.74 if not Kit.desktop else y + h * 0.5 + float(fs) * 0.36
			draw_string(UI.SEMI, Vector2(x + 8, ly), String(p[1]), HORIZONTAL_ALIGNMENT_LEFT, cw - 52, fs, tc)
			draw_string(UI.SEMI, Vector2(x + cw - 48, ly), "×%d" % int(p[2]), HORIZONTAL_ALIGNMENT_RIGHT, 40, fs, UI.INK if lit else UI.GOLD)
