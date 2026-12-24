class_name PartTicket
extends CanvasLayer
## The gold ticket: today's copter part and the order that wins it, on the left of
## the screen some way under the HUD's money, from the countdown on. On a
## 16:9 screen that's over the forest round the board, clear of the wood's trees (but for
## a leaf or two) and the cottages.
##
## One row without words: the order's ingredients on a paper tab, its sticker on
## paper in its colour (as on the OrderTickets), an arrow, and the part's sticker,
## all on dark wood with an edge in the copter's gold. It follows a
## CustomerSpawner's part_state(): hidden with no part customer today, given a white
## tick in a green badge (BoxBubbles') once the part is won, and faded once the
## part customer has gone without being served, or the day has ended. It pops once as
## they come out, and once when the part is won.
##
## It finds the spawner itself: the spawner export if set, else the first in group
## "customer_spawners" with a part today. It's read every frame, as Run may give the
## spawner its part after this is ready. Built in code. Sizes are in pixels at the
## 1152x648 base size. It never catches mouse or touch input.

## The spawner whose part it shows. Empty: one in group "customer_spawners".
@export var spawner: CustomerSpawner

@export_group("Place")
## Pixels from the top of the screen: under the money, below the wood's far row and
## above the yellow cottage.
@export_range(0.0, 400.0, 1.0) var top_margin := 190.0
## Pixels from the left edge of the screen (or a phone's notch).
@export_range(0.0, 200.0, 1.0) var left_margin := 6.0

@export_group("Look")
## Width and height of the order's paper and the part, in pixels.
@export_range(16.0, 128.0, 1.0) var picture_size := 46.0
## Width of the ingredients' tab, in pixels. With three of them it's twice that.
@export_range(8.0, 128.0, 1.0) var tab_width := 24.0
## Width of the arrow with the space round it, in pixels, and its height.
@export_range(8.0, 128.0, 1.0) var arrow_width := 26.0
@export_range(4.0, 128.0, 1.0) var arrow_height := 22.0
## Space between the edge and what's inside, in pixels.
@export_range(0.0, 32.0, 1.0) var padding := 2.0
## Width of the gold edge, and of the dark line round it, in pixels.
@export_range(0.0, 20.0, 0.5) var edge_width := 4.0
@export_range(0.0, 20.0, 0.5) var outline_width := 3.0
@export_range(0, 32, 1) var corner_radius := 12
@export var edge_color := CopterBook.GOLD
@export var outline_color := Color(0.15, 0.12, 0.18)
## The wood behind the pictures.
@export var back_color := Color(0.33, 0.22, 0.17)
@export var arrow_color := Color(1.0, 0.97, 0.9)
## The ingredients' paper, and the order's when it's for any package.
@export var paper_color := Color(1.0, 0.97, 0.9)

@export_group("Won and gone")
## Width of the tick's badge without its border, in pixels.
@export_range(4.0, 64.0, 0.5) var badge_size := 26.0
## How far the badge's middle is in from the bottom right corner, both ways, in pixels.
@export_range(0.0, 64.0, 0.5) var badge_inset := 8.0
@export var badge_color := Color(0.1, 0.45, 0.18)
@export var tick_color := Color(1.0, 1.0, 1.0)
@export_range(0.5, 16.0, 0.25) var tick_width := 5.0
## How solid it is once the part can't be won any more, and how long it takes to
## fade to that (s).
@export_range(0.0, 1.0, 0.01) var gone_alpha := 0.25
@export_range(0.01, 5.0, 0.05) var fade_time := 0.8

@export_group("Juice")
## Scale it pops to when the part customer comes out and when the part is won, and
## how long that takes (s).
@export_range(1.0, 2.0, 0.01) var pop_scale := 1.15
@export_range(0.05, 2.0, 0.05) var pop_time := 0.35

## Fades everything as one, so nothing under a picture shows through it.
var _group: CanvasGroup
## Everything it draws.
var _card: Control
var _paper: StyleBoxFlat
var _order_picture: TextureRect
var _part_picture: TextureRect
var _tab: Panel
var _badge: Control
var _tween: Tween
## What it shows. The order is kept, as the spawner has none once it's won or gone.
var _part: CopterPart
var _order: DeliveryItem
var _state := CustomerSpawner.PartState.NONE
## How many ingredients the tab has room for.
var _slots := 2


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_place)
	_place()
	_update(0.0)


func _process(delta: float) -> void:
	_update(delta)


## Whether it shows at all, faded or not.
func is_shown() -> bool:
	return _card.visible


## Whether the part is won: it has its tick.
func has_tick() -> bool:
	return is_shown() and _badge.visible


## How solid it is: 1, down to gone_alpha once the part is gone.
func alpha() -> float:
	return _group.self_modulate.a


## How big it's drawn: 1, or more during a pop.
func pop() -> float:
	return _card.scale.x


## The part it shows, or null while it's hidden.
func shown_part() -> CopterPart:
	return _part if is_shown() else null


## The stickers it shows, left to right: the ingredients, the order and the part.
func pictures() -> Array[Texture2D]:
	var found: Array[Texture2D] = []
	if not is_shown():
		return found
	if _tab.visible:
		for sticker: TextureRect in _tab.get_children():
			if sticker.visible:
				found.append(sticker.texture)
	found.append(_order_picture.texture)
	found.append(_part_picture.texture)
	return found


## Its screen rect at rest, with room for the tick's badge.
func ticket_rect() -> Rect2:
	var rect := Rect2(_card.position, _card.size)
	return rect.merge(Rect2(_card.position + _badge_middle(), Vector2.ZERO).grow(_badge_reach()))


func _update(delta: float) -> void:
	var from := _find_spawner()
	var state := from.part_state() if from else CustomerSpawner.PartState.NONE
	var part := from.part_offer() if from else null
	if part != _part:
		_part = part
		_order = null
		_state = CustomerSpawner.PartState.NONE
	if from and from.part_order():
		_order = from.part_order()
	_card.visible = state != CustomerSpawner.PartState.NONE
	if _card.visible:
		_show_pictures()
	_badge.visible = state == CustomerSpawner.PartState.WON
	var gone := state == CustomerSpawner.PartState.GONE
	if not gone:
		_group.self_modulate.a = 1.0
	elif _state != CustomerSpawner.PartState.NONE:
		_group.self_modulate.a = move_toward(_group.self_modulate.a, gone_alpha, (1.0 - gone_alpha) * delta / fade_time)
	else:
		_group.self_modulate.a = gone_alpha
	# Not the first time it's seen: only as it happens.
	if state != _state and _state != CustomerSpawner.PartState.NONE \
			and state in [CustomerSpawner.PartState.WAITING, CustomerSpawner.PartState.WON]:
		_pop()
	_state = state


func _find_spawner() -> CustomerSpawner:
	if is_instance_valid(spawner):
		return spawner
	for node in get_tree().get_nodes_in_group(&"customer_spawners"):
		var each := node as CustomerSpawner
		if each and each.part_offer():
			return each
	return null


func _show_pictures() -> void:
	var slots := clampi(_order.ingredients.size(), 2, 3) if _order else 2
	if slots != _slots:
		_slots = slots
		_group.free()
		_build()
		_place()
	_part_picture.texture = ItemPicture.sticker_for(_part.model)
	_order_picture.texture = ItemPicture.sticker_for(_order.model if _order else null)
	var paper := _order.color if _order else paper_color
	if _paper.bg_color != paper:
		_paper.bg_color = paper
	_tab.visible = _order != null and not _order.ingredients.is_empty()
	if not _tab.visible:
		return
	for i in _tab.get_child_count():
		var sticker := _tab.get_child(i) as TextureRect
		sticker.visible = i < _order.ingredients.size()
		if sticker.visible:
			sticker.texture = ItemPicture.sticker_for(_order.ingredients[i].model)


func _pop() -> void:
	if _tween:
		_tween.kill()
	_card.scale = Vector2.ONE
	_tween = create_tween()
	_tween.tween_property(_card, "scale", Vector2.ONE * pop_scale, pop_time * 0.3)
	_tween.tween_property(_card, "scale", Vector2.ONE, pop_time * 0.7).set_trans(Tween.TRANS_BACK)


## Puts it under the money, clear of a phone's notch.
func _place() -> void:
	var inset := TouchControls.safe_insets(get_viewport().get_visible_rect().size).x
	_card.position = Vector2(left_margin + inset, top_margin)


func _build() -> void:
	var border := outline_width + edge_width
	var inside := border + padding
	_card = Control.new()
	_card.name = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tab_across := tab_width * (_slots - 1)
	_card.size = Vector2(tab_across + picture_size * 2.0 + arrow_width, picture_size) + Vector2.ONE * inside * 2.0
	# It pops away from the screen's edge.
	_card.pivot_offset = Vector2.ZERO
	_group = CanvasGroup.new()
	_group.name = "Group"
	add_child(_group)
	_group.add_child(_card)
	var whole := Rect2(Vector2.ZERO, _card.size)
	_add_panel(_card, "Outline", whole, outline_color, corner_radius)
	_add_panel(_card, "Edge", whole.grow(-outline_width), edge_color, corner_radius - outline_width)
	_add_panel(_card, "Back", whole.grow(-border), back_color, corner_radius - border)

	var round_by := maxf(corner_radius - border, 3.0)
	var at := Vector2.ONE * inside
	_tab = _add_panel(_card, "Tab", Rect2(at, Vector2(tab_across + round_by, picture_size)), paper_color, round_by)
	var side := minf(tab_width, picture_size * 0.5)
	for i in _slots:
		# Two on top of each other, and a third beside them.
		var middle := Vector2(tab_width * (0.5 + floori(i / 2.0)), picture_size * (0.25 + 0.5 * i if i < 2 else 0.5))
		_add_picture(_tab, "Ingredient%d" % (i + 1), Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side))
	at.x += tab_across
	var area := Rect2(at, Vector2.ONE * picture_size)
	# Over the tab's right end.
	_paper = _add_panel(_card, "Paper", area, paper_color, round_by).get_theme_stylebox(&"panel") as StyleBoxFlat
	_order_picture = _add_picture(_card, "Order", area.grow(-2.0))
	at.x += picture_size
	var arrow := Control.new()
	arrow.name = "Arrow"
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.position = at
	arrow.size = Vector2(arrow_width, picture_size)
	arrow.draw.connect(_draw_arrow.bind(arrow))
	_card.add_child(arrow)
	at.x += arrow_width
	_part_picture = _add_picture(_card, "Part", Rect2(at, Vector2.ONE * picture_size))
	_badge = Control.new()
	_badge.name = "Badge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.visible = false
	_badge.position = _badge_middle()
	_badge.draw.connect(_draw_badge)
	_card.add_child(_badge)


func _add_panel(parent: Control, panel_name: String, rect: Rect2, color: Color, radius: float) -> Panel:
	var panel := Panel.new()
	panel.name = panel_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = rect.position
	panel.size = rect.size
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(maxi(roundi(radius), 0))
	panel.add_theme_stylebox_override(&"panel", style)
	parent.add_child(panel)
	return panel


func _add_picture(parent: Control, picture_name: String, rect: Rect2) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = picture_name
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.position = rect.position
	picture.size = rect.size
	parent.add_child(picture)
	return picture


## A chunky arrow pointing right, in the middle of [param arrow].
func _draw_arrow(arrow: Control) -> void:
	var middle := arrow.size * 0.5
	var half := Vector2(arrow_width * 0.36, arrow_height * 0.5)
	var neck := middle.x
	var thick := half.y * 0.42
	var points := PackedVector2Array([
		Vector2(middle.x - half.x, middle.y - thick), Vector2(neck, middle.y - thick),
		Vector2(neck, middle.y - half.y), Vector2(middle.x + half.x, middle.y),
		Vector2(neck, middle.y + half.y), Vector2(neck, middle.y + thick),
		Vector2(middle.x - half.x, middle.y + thick)])
	arrow.draw_colored_polygon(points, arrow_color)
	points.append(points[0])
	arrow.draw_polyline(points, arrow_color, 1.5, true)


func _draw_badge() -> void:
	BoxBubbles.draw_tick(_badge, Vector2.ZERO, badge_size * 0.5, badge_color, tick_color, tick_width,
			outline_width, outline_color)


## The middle of the badge on the card.
func _badge_middle() -> Vector2:
	return _card.size - Vector2.ONE * badge_inset


## From the badge's middle to the outside of its border.
func _badge_reach() -> float:
	return badge_size * 0.5 + outline_width
