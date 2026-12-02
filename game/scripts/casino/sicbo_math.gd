class_name SicBoMath
extends RefCounted
## Sic Bo (three dice), no pictures. Sol's own pay table: every bet returns
## 210/216 (97.22%) or 208/216 (96.30%) of its stake on average, which
## tests/casino_test.gd checks over all 216 rolls. Totals 9 to 12 are left
## out: no whole-number pay lands their edge between 2 and 5%.
##
## Bet kinds and their `arg`:
##   small, big     total 4-10 / 11-17, a triple loses   pays 1 to 1
##   odd, even      odd / even total, a triple loses     pays 1 to 1
##   single  1-6    that face once / twice / three times pays 1 / 2 / 12 to 1
##   pair    [a, b] two different faces both show        pays 6 to 1
##   double  1-6    that face at least twice             pays 12 to 1
##   any_triple     all three the same                   pays 34 to 1
##   triple  1-6    three of that face                   pays 207 to 1
##   total   4-8, 13-17  the exact total                 pays TOTAL_PAYS to 1
## A bet's key is "kind" or "kind:arg" ("pair:1-6", "total:7").

const SINGLE_PAYS := [1, 2, 12]     # to 1, for one, two or three matching dice
const PAIR_PAYS := 6
const DOUBLE_PAYS := 12
const ANY_TRIPLE_PAYS := 34
const TRIPLE_PAYS := 207
const EVEN_PAYS := 1                # small, big, odd and even
const TOTAL_PAYS := {4: 69, 5: 34, 6: 20, 7: 13, 8: 9, 13: 9, 14: 13, 15: 20, 16: 34, 17: 69}
const TOTALS := [4, 5, 6, 7, 8, 13, 14, 15, 16, 17]
const MAX_SPOTS := 10               # bets on the table in one roll

var rng := RandomNumberGenerator.new()


func _init(rng_seed := -1) -> void:
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()


func roll(r: RandomNumberGenerator = null) -> Array:
	## Three dice, 1-6 each, in the order they were thrown.
	var g := r if r != null else rng
	return [g.randi_range(1, 6), g.randi_range(1, 6), g.randi_range(1, 6)]


static func total(dice: Array) -> int:
	return int(dice[0]) + int(dice[1]) + int(dice[2])


static func is_triple(dice: Array) -> bool:
	return int(dice[0]) == int(dice[1]) and int(dice[1]) == int(dice[2])


static func count(dice: Array, face: int) -> int:
	var n := 0
	for d in dice:
		if int(d) == face:
			n += 1
	return n


static func key(kind: String, arg = null) -> String:
	if arg == null:
		return kind
	if arg is Array:
		return "%s:%d-%d" % [kind, int(arg[0]), int(arg[1])]
	return "%s:%d" % [kind, int(arg)]


static func parse(k: String) -> Array:
	## [kind, arg] from a key ("pair:2-5" gives ["pair", [2, 5]]).
	var cut := k.find(":")
	if cut < 0:
		return [k, null]
	var kind := k.substr(0, cut)
	var rest := k.substr(cut + 1)
	if rest.contains("-"):
		var p := rest.split("-")
		return [kind, [int(p[0]), int(p[1])]]
	return [kind, int(rest)]


static func _face(arg) -> int:
	return int(arg) if typeof(arg) in [TYPE_INT, TYPE_FLOAT] and int(arg) >= 1 and int(arg) <= 6 else 0


static func valid(kind: String, arg = null) -> bool:
	match kind:
		"small", "big", "odd", "even", "any_triple":
			return arg == null
		"single", "double", "triple":
			return _face(arg) > 0
		"pair":
			return arg is Array and arg.size() == 2 and _face(arg[0]) > 0 and _face(arg[1]) > 0 and int(arg[0]) < int(arg[1])
		"total":
			return typeof(arg) in [TYPE_INT, TYPE_FLOAT] and TOTAL_PAYS.has(int(arg))
	return false


static func all_bets() -> Array:
	## Every bet on the table as [kind, arg]: 48 in all.
	var out: Array = [["small", null], ["big", null], ["odd", null], ["even", null], ["any_triple", null]]
	for f in range(1, 7):
		out.append(["single", f])
		out.append(["double", f])
		out.append(["triple", f])
	for a in range(1, 7):
		for b in range(a + 1, 7):
			out.append(["pair", [a, b]])
	for t in TOTALS:
		out.append(["total", t])
	return out


static func pays(kind: String, arg = null) -> int:
	## What a win pays "to 1" (the stake comes back on top). A single number
	## gives its best case (three dice); singles() has all three.
	match kind:
		"small", "big", "odd", "even":
			return EVEN_PAYS
		"single":
			return SINGLE_PAYS[2]
		"pair":
			return PAIR_PAYS
		"double":
			return DOUBLE_PAYS
		"any_triple":
			return ANY_TRIPLE_PAYS
		"triple":
			return TRIPLE_PAYS
		"total":
			return int(TOTAL_PAYS.get(int(arg), 0))
	return 0


static func back_x(kind: String, arg = null) -> int:
	## A win's return per chip, stake included (the "×" Sol's tables print).
	return pays(kind, arg) + 1


static func payout(kind: String, arg, dice: Array) -> float:
	## What a bet of 1 gives back for this roll, stake included. 0 if it lost.
	if not valid(kind, arg) or dice.size() != 3:
		return 0.0
	var t := total(dice)
	var trip := is_triple(dice)
	var won := false
	match kind:
		"small":
			won = not trip and t >= 4 and t <= 10
		"big":
			won = not trip and t >= 11 and t <= 17
		"odd":
			won = not trip and t % 2 == 1
		"even":
			won = not trip and t % 2 == 0
		"single":
			var n := count(dice, int(arg))
			return float(SINGLE_PAYS[n - 1] + 1) if n > 0 else 0.0
		"pair":
			won = count(dice, int(arg[0])) > 0 and count(dice, int(arg[1])) > 0
		"double":
			won = count(dice, int(arg)) >= 2
		"any_triple":
			won = trip
		"triple":
			won = trip and int(dice[0]) == int(arg)
		"total":
			won = t == int(arg)
	return float(back_x(kind, arg)) if won else 0.0


static func wins(kind: String, arg, dice: Array) -> bool:
	return payout(kind, arg, dice) > 0.0


static func ways(kind: String, arg = null) -> int:
	## In how many of the 216 rolls this bet wins.
	var n := 0
	for a in range(1, 7):
		for b in range(1, 7):
			for c in range(1, 7):
				if payout(kind, arg, [a, b, c]) > 0.0:
					n += 1
	return n


static func back_per_216(kind: String, arg = null) -> int:
	## What a chip of 1 gets back, summed over all 216 rolls (whole numbers,
	## so the edge is exact): 210 is 97.22%, 208 is 96.30%.
	var n := 0
	for a in range(1, 7):
		for b in range(1, 7):
			for c in range(1, 7):
				n += int(payout(kind, arg, [a, b, c]))
	return n


static func rtp(kind: String, arg = null) -> float:
	return float(back_per_216(kind, arg)) / 216.0


static func best_rtp() -> float:
	var best := 0.0
	for b in all_bets():
		best = maxf(best, rtp(String(b[0]), b[1]))
	return best


static func settle(bets: Array, dice: Array) -> float:
	## Total given back for a list of bets [{type, arg, amount}], stakes included.
	var back := 0.0
	for b in bets:
		back += float(b.get("amount", 0.0)) * payout(String(b.get("type", "")), b.get("arg"), dice)
	return back
