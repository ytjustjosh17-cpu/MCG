class_name HorizonBand
extends Control
## The horizon band (computer only, Kit.desktop): a calm strip behind a
## section page's header. The title (40, Tanker) and a line of how much of
## the game is done sit over a low, flat skyline, and the one red sun rises
## behind the roofs as Game.completion() grows. No motion: the sun moves
## only when the game does. Phones never make one.
##   func build() -> void:
##       ...
##       HorizonBand.attach(self)   # does nothing on a phone, hosted or in the inspector

const H := 120.0         # the band's height: the header row, the line, the roofs
const ROW_TOP := 6.0     # the header row starts here
const LINE_Y := 60.0     # the "game done" line
const FLOOR_GAP := 8.0   # under the horizon line, before the first panel
const TITLE_SIZE := 40   # the PC title size with the band (Kit.fs_title() is 28)
const SUN_R := 22.0

var page: Page
var line: Label   # "9% of the game done. ..."
var done := -1.0  # the completion drawn now (0..1)
var _checked_ms := -100000
const CHECK_MS := 1000


static func attach(p: Page) -> HorizonBand:
	## Puts the band behind `p`'s header and moves the page down under it.
	## Returns null where there is none: a phone, a page hosted inside
	## another (Profile's views) or a page without a header.
	if not Kit.desktop or p == null or p.header == null or p.has_meta("hosted"):
		return null
	var b := HorizonBand.new()
	b.name = "HorizonBand"
	b.page = p
	p.add_child(b)
	p.move_child(b, 0)   # behind the scroll and the header
	p.header.offset_top = ROW_TOP
	p.header.offset_bottom = ROW_TOP + Page.HEADER_H
	if p.scroll != null:
		p.scroll.offset_top = H
	if p._title_label != null:
		p._title_label.add_theme_font_size_override("font_size", TITLE_SIZE)
	return b


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	anchor_right = 1.0
	offset_bottom = H


func _ready() -> void:
	line = UI.label("", Kit.fs_caption(), UI.sub())
	line.name = "DoneLine"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	if page != null:
		page.header.resized.connect(_place)
		page.header.item_rect_changed.connect(_place)
		page.header_right.item_rect_changed.connect(queue_redraw)
	resized.connect(_place)
	Game.changed.connect(_sync)
	visibility_changed.connect(func():
		_checked_ms = -100000   # shown again: check now
		_sync())
	_sync()
	_place()


func _sync() -> void:
	## Redraws only when the share of the game done really moved.
	if not is_visible_in_tree():
		return
	var t := Time.get_ticks_msec()
	if done >= 0.0 and t - _checked_ms < CHECK_MS:
		return   # at most once a second: the game done share moves slowly
	_checked_ms = t
	var c := clampf(Game.completion(), 0.0, 1.0)
	if absf(c - done) < 0.0005:
		return
	done = c
	line.text = "%d%% of the game done. The sun climbs as you go." % int(floor(c * 100.0))
	queue_redraw()


func _place() -> void:
	if page == null or line == null:
		return
	line.position = Vector2(page.header.position.x, LINE_Y)
	line.size = Vector2(maxf(0.0, page.header.size.x * 0.5), line.get_minimum_size().y)
	queue_redraw()


func strip() -> Rect2:
	## Where the skyline runs: under the header, edge to edge of the content.
	var x := page.header.position.x if page != null else 0.0
	var w := page.header.size.x if page != null else size.x
	return Rect2(x, LINE_Y, w, H - FLOOR_GAP - LINE_Y)


func sun_x() -> float:
	## About two thirds along, clear of the line on the left and of the
	## header's own actions on the right.
	var r := strip()
	var x := r.position.x + r.size.x * 0.66
	if page != null and page.header_right != null and page.header_right.get_combined_minimum_size().x > 0.0:
		x = minf(x, page.header.position.x + page.header_right.position.x - SUN_R - 32.0)
	return maxf(x, r.position.x + 380.0)


func _draw() -> void:
	if page == null:
		return
	Art.horizon(self, strip(), sun_x(), maxf(done, 0.0), SUN_R)
