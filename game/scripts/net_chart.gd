class_name NetChart
extends Control
## Net worth over the past week, at a glance, in the game's chart look
## (ChartKit): one pale line with a soft fill and the "now" dot. Press and
## hold (a computer: point) to read a value and when it was.
## Profile hides it until week_points() >= 2 (a flat stub says nothing).

var _reader: ChartKit.Reader
var _over: ChartKit.Overlay
var _pts := PackedVector2Array()
var _plot := Rect2()


func _ready() -> void:
	resized.connect(queue_redraw)
	_over = ChartKit.Overlay.new(_paint_over)
	add_child(_over)
	_reader = ChartKit.Reader.new(self)
	_reader.moved.connect(_over.queue_redraw)


func _gui_input(e: InputEvent) -> void:
	if _reader != null:
		_reader.feed(e)


static func week_points() -> int:
	## Saved history points inside the past week (the live point not counted).
	var cutoff := Game.now() - Game.WEEK_S
	var n := 0
	for i in range(Game.history.size() - 1, -1, -1):
		if Game.history[i][0] < cutoff:
			break
		n += 1
		if n >= 2:
			break
	return n


var _hist_n := -1
var _cache: Array = []   # [time, value] pairs, thinned
var _last_ms := 0
var _shown: Array = []   # what the line was drawn from (the cache and now)


func refresh() -> void:
	## Redraw when a history point is added, or once a second for the live
	## end point (not on every game change: a week is up to 2,000 points).
	var t := Time.get_ticks_msec()
	if Game.history.size() != _hist_n or t - _last_ms >= 1000:
		_last_ms = t
		queue_redraw()


func _points() -> Array:
	if Game.history.size() != _hist_n:
		_hist_n = Game.history.size()
		var cutoff := Game.now() - Game.WEEK_S
		var pts: Array = []
		for p in Game.history:
			if p[0] >= cutoff:
				pts.append([float(p[0]), float(p[1])])
		# Thin to about 200 points: plenty for a phone-wide line.
		if pts.size() > 200:
			var step := float(pts.size()) / 200.0
			var thin: Array = []
			var i := 0.0
			while int(i) < pts.size():
				thin.append(pts[int(i)])
				i += step
			pts = thin
		_cache = pts
	var out := _cache.duplicate()
	out.append([Game.now(), Game.net_worth()])
	return out


func _draw() -> void:
	_pts = PackedVector2Array()
	_plot = Rect2(Vector2(0, 8), size - Vector2(10, 14))
	if size.x < 20.0 or size.y < 20.0:
		return
	_shown = _points()
	if _shown.size() < 2:
		ChartKit.empty(self, _plot, "")
		return
	var lo := INF
	var hi := -INF
	for p in _shown:
		lo = minf(lo, float(p[1]))
		hi = maxf(hi, float(p[1]))
	var rng := ChartKit.span(lo, hi, 0.06, lo >= 0.0)
	var n := _shown.size()
	for i in n:
		_pts.append(Vector2(_plot.size.x * float(i) / float(n - 1), ChartKit.y_of(float(_shown[i][1]), rng.x, rng.y, _plot)))
	# Where the week started, as a faint dotted line: above it is growth.
	draw_dashed_line(Vector2(0, _pts[0].y), Vector2(_plot.end.x, _pts[0].y), Color(UI.TEXT, 0.14), 1.0, 3.0)
	ChartKit.fill(self, _pts, size.y, _plot.position.y, UI.TEXT, 0.14)
	ChartKit.line(self, _pts, UI.TEXT)
	ChartKit.marker(self, _pts[n - 1], UI.TEXT)


func _paint_over(ci: Control) -> void:
	if _reader == null or _reader.x < 0.0 or _pts.size() < 2:
		return
	var i := ChartKit.nearest(_pts, _reader.x)
	if i < 0 or i >= _shown.size():
		return
	ChartKit.crosshair(ci, _plot, _pts[i], UI.TEXT)
	var ago := NewsPage.ago(float(_shown[i][0]))
	ChartKit.card(ci, Rect2(Vector2.ZERO, size), _pts[i], [[Game.money_short(float(_shown[i][1])), UI.TEXT], ["Now" if ago == "now" else ago + " ago", Plain.sub_col() if Kit.desktop else UI.SUB]])
