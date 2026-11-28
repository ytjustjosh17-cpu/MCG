class_name PropertyDetail
extends Page
## An owned property: rent, upgrades and selling (12% tax).

var index := 0
var _place: Label
var _rent: Label
var _sell: Button
var _imps: Array = []


func _init(i := 0) -> void:
	index = i
	super(Data.property(i)[0], true)
	wide = true   # landscape: the picture and rent on the left, upgrades on the right


func build() -> void:
	var p: Array = Data.property(index)
	_place = UI.label(p[1], 15, UI.SUB)
	body.add_child(_place)
	var tc := TwoCol.new(0.45, 0.55)
	body.add_child(tc)
	var sc := Art.Scene.new(p[3], 16.0)
	sc.seed_id = String(p[0])
	sc.custom_minimum_size = Vector2(0, 140)   # compact, so Sell sits above the bottom bar
	tc.left.add_child(sc)
	# The rent, big: what this home earns you.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	tc.left.add_child(row)
	_rent = UI.display("", 28)
	row.add_child(_rent)
	var ph := UI.label("rent an hour", 15, UI.SUB)
	ph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ph)
	var uh := UI.label("Upgrades", 17, UI.TEXT, true)
	tc.right.add_child(uh)
	var c := card(tc.right)
	for k in range(Data.IMPROVEMENTS.size()):
		if k > 0:
			separator(c)
		var r := Row.new("", "", false)
		r.value_l.custom_minimum_size.x = 92   # every price pill the same width, right-aligned
		r.value_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var kk := k
		r.pressed.connect(func():
			if Game.improve_property(index, kk):
				Kit.tick(20)
				Kit.toast(String(Data.IMPROVEMENTS[kk][0]) + " done", true)
				Game.flush_changes()
			elif not Game.props[str(index)]["imps"][kk]:
				var need := Game.prop_price(index) * float(Data.IMPROVEMENTS[kk][1]) - Game.cash
				if need > 0.0:
					Kit.toast("Need %s more" % Game.money_short(need))
					Motion.shake(r))
		c.add_child(r)
		_imps.append(r)
	# Selling is quiet and last (it asks first); it says what you'd get.
	_sell = UI.text_btn("Sell property")
	_sell.pressed.connect(_on_sell)
	Kit.press_fx(_sell)
	tc.right.add_child(_sell)


func refresh() -> void:
	if _rent == null or not Game.prop_owned(index):
		return
	_rent.text = Game.money_short(Game.prop_rent(index))
	var st := "Sell for " + Game.money_short(Game.sell_property_value(index))
	if _sell.text != st:
		_sell.text = st
	var imps: Array = Game.props[str(index)]["imps"]
	for k in range(_imps.size()):
		var imp: Array = Data.IMPROVEMENTS[k]
		var r: Row = _imps[k]
		var cost := Game.prop_price(index) * float(imp[1])
		# Every row keeps its sub-line, so done rows don't shrink the rhythm.
		# Not bought yet: what it does to this home's rent, before -> after.
		if imps[k]:
			r.set_texts(imp[0], "+%d%% rent" % int(float(imp[2]) * 100))
		else:
			r.set_texts(imp[0], BusinessPage.change_text(Game.prop_rent(index), _rent_with(k)))
		if imps[k]:
			BusinessPage.plain_value(r, "Done")
		else:
			BusinessPage.price_pill(r, Game.money_short(cost), Game.cash >= cost)


func _rent_with(k: int) -> float:
	## This home's rent per hour if improvement k were done as well (the same
	## sum as Game.prop_rent: base rent x (1 + every improvement done)).
	var imps: Array = Game.props[str(index)]["imps"]
	var extra := 0.0
	for j in range(imps.size()):
		if imps[j]:
			extra += float(Data.IMPROVEMENTS[j][2])
	var now := Game.prop_rent(index)
	return now / (1.0 + extra) * (1.0 + extra + float(Data.IMPROVEMENTS[k][2]))


func _on_sell() -> void:
	var v := Game.prop_value(index)
	var you_get := Game.money_short(v - v * Data.SELL_TAX)
	Kit.alert("Sell %s?" % Data.property(index)[0],
		"You get %s. Tax %d%%." % [you_get, int(round(Data.SELL_TAX * 100.0))],
		[
			{"text": "Keep", "style": "primary"},
			{"text": "Sell · " + you_get, "style": "secondary", "call": func():
				Game.sell_property(index)
				Kit.toast("Sold")
				pop_page.emit()},
		])
