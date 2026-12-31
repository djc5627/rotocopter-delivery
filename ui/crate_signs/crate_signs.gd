class_name CrateSigns
extends CanvasLayer
## The signs over the crates by the copter (PartCrate, group "part_crates").
##
## Each crate that's open (it has landed, isn't full and isn't leaving) has a white bubble
## with one sticker for each box it wants, and a green tick in place of each it has, ticks
## first. With a player (group "players") within card_range of any of them, all the bubbles
## open into cream cards that also say what the part is called and what it does
## (PartVersion.title and line), so the two can be compared. A sign shakes when its crate
## is offered only boxes it doesn't need (PartCrate.refused).
##
## Signs stay on screen and off each other. Cards also stay to the left of the post office's
## bins (group "item_bins", the stored ones to the right of the crates), as much of them as is
## seen, sign and sticker included. If that leaves too little room the cards shrink. A title
## that's too long for its card is written smaller, and a line goes on two rows. Cards shown
## together have the same height and title size.
##
## Drawn like BoxBubbles' bubbles (flat, Node2Ds, under the HUD, after the camera has moved).
## Of layers with the same number the later sibling is on top, so put it after BoxBubbles in
## the level. Sizes are in the base window's pixels (the canvas_items stretch scales them).
## Must never refer to Elf (see DayBell).

## How near a player must be to a crate to open the cards (flat, in m, from its middle), and
## how much farther they must go to close them again.
@export_range(0.0, 10.0, 0.05) var card_range := 2.2
@export_range(0.0, 2.0, 0.05) var card_range_slack := 0.2
## Where the tail's tip is, in m from the crate's origin: over the back of it.
@export var tip_at := Vector3(0.0, 1.35, -0.85)
## How far over that point it floats, in pixels.
@export_range(0.0, 50.0, 0.5) var tip_lift := 6.0

@export_group("Moving")
## Seconds a sign takes to grow to its size when it comes, opens or closes, and the share of
## its size it starts at.
@export_range(0.01, 1.0, 0.01) var pop_time := 0.12
@export_range(0.0, 1.0, 0.05) var pop_from := 0.6
## How far a sign shakes to each side (pixels), how many times, and for how long (s).
@export_range(0.0, 30.0, 0.5) var shake_size := 5.0
@export_range(0.5, 20.0, 0.5) var shake_times := 4.0
@export_range(0.01, 2.0, 0.01) var shake_time := 0.4

@export_group("Room")
## Least space between two signs, and between a card and the bins, in pixels.
@export_range(0.0, 50.0, 0.5) var gap := 6.0
@export_range(0.0, 50.0, 0.5) var bin_gap := 1.0
## Least space between a sign and the edge of the screen, in pixels.
@export_range(0.0, 50.0, 0.5) var screen_margin := 6.0
## The smallest cards get when there's too little room, 1 being full size.
@export_range(0.1, 1.0, 0.05) var least_scale := 0.5

@export_group("Bubble")
@export var bubble_color := Color(1.0, 1.0, 1.0)
## Height of the bubble with its border, and the space at each end of the stickers.
@export_range(4.0, 128.0, 0.5) var bubble_height := 35.0
@export_range(0.0, 50.0, 0.5) var bubble_padding := 7.0
@export_range(4.0, 128.0, 0.5) var bubble_sticker := 22.0
## Distance between the middles of neighbouring stickers.
@export_range(4.0, 128.0, 0.5) var bubble_spacing := 24.0
@export_range(1.0, 64.0, 0.5) var bubble_tick := 9.0
@export_range(0.0, 50.0, 0.5) var bubble_tail := 7.0

@export_group("Card")
@export var card_color := Color(1.0, 0.97, 0.9)
## Its size with its border, with the line on one row. Each more row makes it higher.
@export var card_size := Vector2(138.0, 88.0)
## Least space at each side of the words, the border included.
@export_range(0.0, 50.0, 0.5) var card_padding := 4.5
@export_range(6, 64) var title_size := 18
## The smallest a long title gets.
@export_range(6, 64) var least_title_size := 11
@export_range(6, 64) var line_size := 11
@export_range(4.0, 64.0, 0.5) var row_height := 13.0
@export var title_color := Color(0.12, 0.1, 0.14)
@export var line_color := Color(0.28, 0.23, 0.28)
## How far down the bottom of the title's and the line's letters are, and the stickers' tops.
@export_range(0.0, 200.0, 0.5) var title_down := 22.0
@export_range(0.0, 200.0, 0.5) var line_down := 39.0
@export_range(0.0, 200.0, 0.5) var order_down := 49.0
@export_range(4.0, 128.0, 0.5) var card_sticker := 30.0
@export_range(4.0, 128.0, 0.5) var card_spacing := 31.0
@export_range(1.0, 64.0, 0.5) var card_tick := 12.0
@export_range(0.0, 50.0, 0.5) var card_tail := 11.0
@export var shadow_color := Color(0.0, 0.0, 0.0, 0.25)
@export var shadow_offset := Vector2(2.0, 3.0)

@export_group("Both")
@export var border_color := Color(0.12, 0.1, 0.14)
@export_range(0, 20) var border_width := 3
@export_range(0, 64) var corner_radius := 12
## Width of the tail where it meets the sign.
@export_range(0.0, 100.0, 0.5) var tail_width := 19.0
## The tick's badge, and how much of its radius is border.
@export var tick_badge_color := Color(0.36, 0.75, 0.36)
@export var tick_color := Color(1.0, 1.0, 1.0)
@export_range(0.0, 1.0, 0.01) var tick_border := 0.18

## How much bolder than the game's font a title is.
const TITLE_BOLD := 0.9

var _title_font := FontVariation.new()
## Signs by their crate's instance id.
var _signs := {}
var _cards_open := false
## What the cards must stay to the left of: the bounds of each bin (world), measured as they open.
var _bins: Array[AABB] = []


func _init() -> void:
	# Over the 3D view, under the HUD (layer 1) and every menu.
	layer = 0
	# After the CameraRig (10) has moved the camera this frame.
	process_priority = 20
	_title_font.variation_embolden = TITLE_BOLD


func _ready() -> void:
	_title_font.base_font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	var crates := _open_crates()
	var were_open := _cards_open
	_cards_open = _is_player_near(crates)
	if _cards_open and not were_open:
		_measure_bins()
	var camera := get_viewport().get_camera_3d()
	var shown: Array[Sign] = []
	var kept := {}
	for crate in crates:
		var id := crate.get_instance_id()
		kept[id] = true
		var its := _signs.get(id) as Sign
		if its == null:
			its = Sign.new()
			its.name = "Sign"
			its.overlay = self
			its.crate = crate
			_signs[id] = its
			add_child(its)
			crate.refused.connect(its.shake)
		if its.is_card != _cards_open:
			its.is_card = _cards_open
			its.pop()
		var over := crate.global_position + tip_at
		its.visible = camera != null and not camera.is_position_behind(over)
		if its.visible:
			its.tip = camera.unproject_position(over) + Vector2.UP * tip_lift
			shown.append(its)
	for id: int in _signs.keys():
		if not kept.has(id):
			var old := _signs[id] as Sign
			_signs.erase(id)
			old.queue_free()
	_place(shown, camera)
	for its in shown:
		its.move(delta)


## The sign showing over [param crate], or null if it has none.
func sign_for(crate: PartCrate) -> Sign:
	if not is_instance_valid(crate):
		return null
	var its := _signs.get(crate.get_instance_id()) as Sign
	return its if its and its.visible else null


## Every sign showing now.
func signs() -> Array[Sign]:
	var found: Array[Sign] = []
	for its: Sign in _signs.values():
		if its.visible:
			found.append(its)
	return found


func _open_crates() -> Array[PartCrate]:
	var found: Array[PartCrate] = []
	for node in get_tree().get_nodes_in_group(PartCrate.GROUP):
		var crate := node as PartCrate
		if crate and not crate.is_queued_for_deletion() and crate.is_open():
			found.append(crate)
	return found


## Whether a player is near enough to any of [param crates] for the cards.
func _is_player_near(crates: Array[PartCrate]) -> bool:
	var reach := card_range + (card_range_slack if _cards_open else 0.0)
	for node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Node3D
		if player == null or player.is_queued_for_deletion():
			continue
		for crate in crates:
			var away := player.global_position - crate.global_position
			if Vector2(away.x, away.z).length() <= reach:
				return true
	return false


## Works out what each of [param shown] says and where it goes.
func _place(shown: Array[Sign], camera: Camera3D) -> void:
	if shown.is_empty():
		return
	shown.sort_custom(func(a: Sign, b: Sign) -> bool: return a.tip.x < b.tip.x)
	var area := get_viewport().get_visible_rect().grow(-screen_margin)
	var tips := PackedVector2Array()
	var size := Vector2(0.0, bubble_height)
	var tail := bubble_tail
	for its in shown:
		tips.append(its.tip)
		size.x = maxf(size.x, bubble_padding * 2.0 + bubble_sticker + (its.crate.count - 1) * bubble_spacing)
	if _cards_open:
		size = card_size + Vector2.DOWN * row_height * (_write(shown) - 1)
		tail = card_tail
		area.end.x = minf(area.end.x, _bins_left(tips[-1].x, camera) - bin_gap)
	var rects := lay_out(tips, size, tail, area, gap, least_scale)
	for i in shown.size():
		shown[i].body = rects[i]
		shown[i].body_scale = rects[i].size.x / size.x


## Fits the words of [param shown] to the cards. Returns how many rows their lines need.
func _write(shown: Array[Sign]) -> int:
	var room := card_size.x - card_padding * 2.0
	var rows := 1
	var fitting := title_size
	for its in shown:
		its.rows = split_line(its.crate.version.line, ThemeDB.fallback_font, line_size, room)
		rows = maxi(rows, its.rows.size())
		while fitting > least_title_size and text_width(_title_font, its.crate.version.title, fitting) > room:
			fitting -= 1
	for its in shown:
		its.title_size = fitting
		its.row_space = rows
	return rows


## Where signs of [param size] go, each over its own of [param tips] (left to right, on
## screen) by [param tail], or as near as it can be while they're inside [param area] and
## [param apart] from each other. They shrink to fit, but no smaller than [param least].
static func lay_out(tips: PackedVector2Array, size: Vector2, tail: float, area: Rect2, apart: float,
		least: float) -> Array[Rect2]:
	var count := tips.size()
	var room := area.size.x - apart * (count - 1)
	var fitted := size * clampf(room / (size.x * count), least, 1.0)
	var rects: Array[Rect2] = []
	rects.resize(count)
	var end := area.end.x
	for i in range(count - 1, -1, -1):
		var left := minf(tips[i].x - fitted.x * 0.5, end - fitted.x)
		rects[i] = Rect2(Vector2(left, maxf(tips[i].y - tail - fitted.y, area.position.y)), fitted)
		end = left - apart
	var start := area.position.x
	for i in count:
		rects[i].position.x = maxf(rects[i].position.x, start)
		start = rects[i].end.x + apart
	return rects


## [param line] on one row, or on two of about the same length if it's wider than
## [param room].
static func split_line(line: String, font: Font, size: int, room: float) -> PackedStringArray:
	var best: PackedStringArray = [line]
	if text_width(font, line, size) <= room:
		return best
	var least := INF
	var at := line.find(" ")
	while at >= 0:
		var halves: PackedStringArray = [line.left(at), line.substr(at + 1)]
		var wide := maxf(text_width(font, halves[0], size), text_width(font, halves[1], size))
		if wide < least:
			least = wide
			best = halves
		at = line.find(" ", at + 1)
	return best


static func text_width(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _measure_bins() -> void:
	_bins.clear()
	for node in get_tree().get_nodes_in_group(&"item_bins"):
		var bin := node as ItemBin
		if bin and bin.stored:
			var parts: Array[AABB] = []
			_add_bounds(bin, parts)
			if not parts.is_empty():
				var whole := parts[0]
				for part in parts:
					whole = whole.merge(part)
				_bins.append(whole)


## Adds the bounds (world) of everything that's drawn of [param node], the sticker and the
## number BinSign keeps as internal children too.
func _add_bounds(node: Node, into: Array[AABB]) -> void:
	var drawn := node as VisualInstance3D
	if drawn and drawn.is_visible_in_tree() and drawn.get_aabb().has_surface():
		into.append(drawn.global_transform * drawn.get_aabb())
	for child in node.get_children(true):
		_add_bounds(child, into)


## The left edge on screen of the bins that are to the right of [param from] (a screen x), or
## INF with none.
func _bins_left(from: float, camera: Camera3D) -> float:
	var left := INF
	for bin in _bins:
		if camera.is_position_behind(bin.get_center()) or camera.unproject_position(bin.get_center()).x <= from:
			continue
		for i in 8:
			left = minf(left, camera.unproject_position(bin.get_endpoint(i)).x)
	return left


## One crate's sign, drawn from its overlay's colours and sizes. Its origin (position) is the
## tail's tip.
class Sign:
	extends Node2D

	var overlay: CrateSigns
	var crate: PartCrate
	## Open, with the words. Else only the order's bubble.
	var is_card := false
	## Where its tail points, on screen.
	var tip := Vector2.ZERO
	## The sign without its tail, on screen, once it's full size and still. A card's border is in it.
	var body := Rect2()
	## How much smaller than its set size it is, for want of room.
	var body_scale := 1.0
	## A card's line, one string for each row, and how many rows there's room for.
	var rows := PackedStringArray()
	var row_space := 1
	var title_size := 0
	## Seconds since it last popped, and since it was last shaken.
	var _popped := 0.0
	var _shaken := INF

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## Grows to its size anew.
	func pop() -> void:
		_popped = 0.0

	## Shakes from side to side for a moment.
	func shake(_crate: PartCrate = null) -> void:
		_shaken = 0.0

	func is_shaking() -> bool:
		return _shaken < overlay.shake_time

	## How many boxes it shows as in, and how many as wanted still.
	func ticks() -> int:
		return crate.count_in()

	func stickers() -> int:
		return crate.count - crate.count_in()

	func sticker() -> Texture2D:
		return ItemPicture.sticker_for(crate.item.model)

	## Where a card's title and each row of its line are, on screen, once it's full size.
	func text_rects() -> Array[Rect2]:
		var found: Array[Rect2] = [_text_rect(overlay._title_font, crate.version.title, overlay.title_down, title_size)]
		for i in rows.size():
			found.append(_text_rect(ThemeDB.fallback_font, rows[i], _row_down(i), overlay.line_size))
		return found

	## Moves on by [param delta] s.
	func move(delta: float) -> void:
		_popped += delta
		_shaken += delta
		var left := 1.0 - clampf(_popped / overlay.pop_time, 0.0, 1.0)
		scale = Vector2.ONE * lerpf(1.0, overlay.pop_from, left * left)
		position = tip
		if is_shaking():
			var share := _shaken / overlay.shake_time
			position.x += overlay.shake_size * sin(share * TAU * overlay.shake_times) * (1.0 - share)
		# Picks up another box, and colours and sizes tuned in the inspector.
		queue_redraw()

	func _draw() -> void:
		var at := body.position - tip
		_draw_tail(Rect2(at, body.size))
		draw_set_transform(at, 0.0, Vector2.ONE * body_scale)
		var size := body.size / body_scale
		if not is_card:
			_draw_panel(Rect2(Vector2.ZERO, size), overlay.bubble_color, overlay.border_width)
			_draw_order(size.x, (size.y - overlay.bubble_sticker) * 0.5, overlay.bubble_sticker,
					overlay.bubble_spacing, overlay.bubble_tick)
			return
		_draw_panel(Rect2(overlay.shadow_offset, size), overlay.shadow_color, 0)
		_draw_panel(Rect2(Vector2.ZERO, size), overlay.card_color, overlay.border_width)
		_draw_text(overlay._title_font, crate.version.title, overlay.title_down, title_size, overlay.title_color)
		for i in rows.size():
			_draw_text(ThemeDB.fallback_font, rows[i], _row_down(i), overlay.line_size, overlay.line_color)
		# Smaller if there are more than fit side by side.
		var fit := minf(1.0, (size.x - overlay.card_padding * 2.0) / (overlay.card_spacing * crate.count))
		_draw_order(size.x, overlay.order_down + overlay.row_height * (row_space - 1),
				overlay.card_sticker * fit, overlay.card_spacing * fit, overlay.card_tick * fit)

	## The tail, from [param under] (its border hides the seam) to the tip.
	func _draw_tail(under: Rect2) -> void:
		var half := overlay.tail_width * 0.5
		var side := overlay.corner_radius + half
		var middle := clampf(0.0, under.position.x + side, maxf(under.end.x - side, under.position.x + side))
		var top := under.end.y - overlay.border_width * 0.5
		if top < 0.0:
			draw_colored_polygon(PackedVector2Array([Vector2(middle - half, top), Vector2(middle + half, top),
					Vector2.ZERO]), overlay.border_color)

	func _draw_panel(rect: Rect2, color: Color, border: int) -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.border_color = overlay.border_color
		style.set_border_width_all(border)
		style.set_corner_radius_all(overlay.corner_radius)
		draw_style_box(style, rect)

	## The ticks and then the stickers, in a row in the middle of [param width].
	func _draw_order(width: float, top: float, side: float, spacing: float, tick: float) -> void:
		var picture := sticker()
		var left := (width - side - spacing * (crate.count - 1)) * 0.5
		for i in crate.count:
			var spot := Rect2(left + spacing * i, top, side, side)
			if i < ticks():
				var border := tick * overlay.tick_border
				TickBadge.draw(self, spot.get_center(), tick - border, overlay.tick_badge_color,
						overlay.tick_color, tick * 0.24, border, overlay.border_color)
			else:
				draw_texture_rect(picture, spot, false)

	func _draw_text(font: Font, text: String, down: float, size: int, color: Color) -> void:
		var left := (overlay.card_size.x - CrateSigns.text_width(font, text, size)) * 0.5
		draw_string(font, Vector2(left, down), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	## How far down row [param i] of the line is. One row alone is in the middle of the space.
	func _row_down(i: int) -> float:
		return overlay.line_down + overlay.row_height * (i + (row_space - rows.size()) * 0.5)

	func _text_rect(font: Font, text: String, down: float, size: int) -> Rect2:
		var wide := CrateSigns.text_width(font, text, size)
		var rect := Rect2((overlay.card_size.x - wide) * 0.5, down - font.get_ascent(size), wide, font.get_height(size))
		return Rect2(body.position + rect.position * body_scale, rect.size * body_scale)
