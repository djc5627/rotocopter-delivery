class_name OrderTickets
extends CanvasLayer
## What's next: the orders of the customers still to come out, as a row of grey cards in the
## top-right corner of the screen, so an elf can pack ahead. Customers who are out show
## theirs in their bubble (CustomerIcons) instead.
##
## There's one card for each household (the spawners' upcoming_households(): those held over
## first, then the next wave), the next to come out on the left, and NEXT to the left of them
## all. Each order on a card is a square in its item's colour mixed towards grey (paper_mix),
## with the item's sticker (ItemPicture, the same as in the bubbles). A recipe of two or more
## ingredients has a paper tab hanging from under the card, below its square and no wider,
## with its ingredients' stickers side by side, a third under the first two. With nobody to
## come there's nothing.
##
## The row ends at the right edge (inside a phone's notch). It's drawn smaller, all of it
## alike but NEXT, when it would come too near the Hud beside it: the cards stay clear of the
## strip and the heads under it, and NEXT of the strip. NEXT ends above the heads.
##
## It finds the spawners itself: the spawner export if set, else every CustomerSpawner in
## group "customer_spawners". The Hud is the one next to it in the scene. Built in code.
## Sizes are in pixels at the 1152x648 base size.

## The spawner whose customers it shows. Empty: every spawner in group
## "customer_spawners".
@export var spawner: CustomerSpawner

@export_group("Row")
## Pixels from the top of the screen.
@export_range(0.0, 200.0, 1.0) var top_margin := 10.0
## Pixels from the right edge of the screen to the last card.
@export_range(0.0, 200.0, 1.0) var right_margin := 9.0
## Gap between neighbouring cards, in pixels.
@export_range(0.0, 50.0, 1.0) var card_gap := 4.0
## Least pixels between the row and the Hud.
@export_range(0.0, 100.0, 1.0) var hud_gap := 8.0

@export_group("Cards")
## Width and height of an order's square, and the gap between two, in pixels.
@export_range(8.0, 200.0, 1.0) var order_size := 46.0
@export_range(0.0, 50.0, 1.0) var order_gap := 3.0
## From the card's edge to the squares, with its outline, in pixels.
@export_range(0.0, 30.0, 1.0) var card_padding := 6.0
@export_range(0, 16, 1) var outline_width := 3
@export_range(0, 32, 1) var corner_radius := 8
@export_range(0, 32, 1) var paper_corner_radius := 4
@export var outline_color := Color(0.15, 0.12, 0.18)
@export var card_color := Color(0.62, 0.62, 0.66)
## The tabs' colour, and how far a square goes from its item's colour to it.
@export var paper_color := Color(0.86, 0.86, 0.88)
@export_range(0.0, 1.0, 0.05) var paper_mix := 0.6
## How solid the stickers are.
@export_range(0.0, 1.0, 0.05) var picture_alpha := 0.7

@export_group("Recipe tab")
## Width and height of each ingredient's sticker, in pixels. Two have to fit side by side in
## an order's width.
@export_range(4.0, 64.0, 1.0) var ingredient_size := 21.0
## Space between the stickers, in pixels. They have an edge of their own.
@export_range(0.0, 20.0, 0.5) var ingredient_gap := 0.0
## Space above and below the stickers, in pixels.
@export_range(0.0, 20.0, 0.5) var tab_padding := 1.0
@export_range(0, 16, 1) var tab_outline_width := 2

@export_group("Next")
@export var next_text_color := Color(1.0, 0.97, 0.9)
@export_range(6, 64, 1) var next_font_size := 13
@export_range(0, 32, 1) var next_outline_size := 6
## Gap between NEXT and the first card, in pixels.
@export_range(0.0, 50.0, 1.0) var next_gap := 8.0

## How far a phone's notch reaches in from the right, in pixels (read again when the screen
## changes).
var notch := 0.0

## The households the cards show, each an Array[DeliveryItem].
var _shown: Array[Array] = []
## Holds the cards, its top right corner in the screen's. Its scale makes them fit.
var _row: Control
var _label: Label
var _hud: Hud


func _init() -> void:
	# After the Hud has laid itself out this frame.
	process_priority = 10


func _ready() -> void:
	for node in get_parent().get_children():
		if node is Hud:
			_hud = node
	_row = Control.new()
	_row.name = "Row"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_label = _make_label()
	add_child(_label)
	get_viewport().size_changed.connect(_read_notch)
	_read_notch()


## The cards showing now, one for each household to come, left (the next) to right.
func cards() -> Array[Control]:
	var found: Array[Control] = []
	found.assign(_row.get_children())
	return found


## The orders on [param card], left to right.
func orders_on(card: Control) -> Array[Control]:
	var found: Array[Control] = []
	found.assign(card.find_children("Order*", "", false, false))
	return found


## Every order showing now, left to right.
func orders() -> Array[Control]:
	var found: Array[Control] = []
	for card in cards():
		found.append_array(orders_on(card))
	return found


## The colour of [param order]'s square.
func order_paper(order: Control) -> Color:
	return ((order as Panel).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color


## The sticker on [param order] (ItemPicture's texture).
func order_picture(order: Control) -> Texture2D:
	return (order.get_node(^"Picture") as TextureRect).texture


## The stickers on [param order]'s tab, left to right; none if it has no tab.
func order_ingredients(order: Control) -> Array[Texture2D]:
	var found: Array[Texture2D] = []
	var tab := _tab_of(order)
	if tab:
		for sticker: TextureRect in tab.get_children():
			found.append(sticker.texture)
	return found


## The part of [param order]'s tab that shows under the card, on screen; empty if it has no
## tab.
func tab_rect(order: Control) -> Rect2:
	var tab := _tab_of(order)
	if tab == null:
		return Rect2()
	var rect := tab.get_global_rect()
	var bottom := (order.get_parent() as Control).get_global_rect().end.y
	return Rect2(rect.position.x, bottom, rect.size.x, rect.end.y - bottom)


## [param card]'s screen rect, with its tabs.
func card_rect(card: Control) -> Rect2:
	var rect := card.get_global_rect()
	for order in orders_on(card):
		if _tab_of(order):
			rect = rect.merge(tab_rect(order))
	return rect


## The screen rect of the word NEXT; empty with nobody to come.
func next_rect() -> Rect2:
	return _label.get_global_rect() if _label.visible else Rect2()


## How big the cards are drawn: 1, or less where they wouldn't fit.
func row_scale() -> float:
	return _row.scale.x


func _process(_delta: float) -> void:
	var households: Array[Array] = []
	for found in _spawners():
		households.append_array(found.upcoming_households())
	if households != _shown:
		_shown = households
		_fill_row()
	_place_row()


func _spawners() -> Array[CustomerSpawner]:
	var found: Array[CustomerSpawner] = []
	if is_instance_valid(spawner):
		found.append(spawner)
		return found
	for node in get_tree().get_nodes_in_group(&"customer_spawners"):
		var each := node as CustomerSpawner
		if each:
			found.append(each)
	return found


func _read_notch() -> void:
	notch = TouchControls.safe_insets(get_viewport().get_visible_rect().size).y


## Puts the row in the top-right corner, as big as there's room for, and NEXT left of it.
func _place_row() -> void:
	_label.visible = not _shown.is_empty()
	if _shown.is_empty():
		return
	var screen := get_viewport().get_visible_rect().size
	var right := screen.x - right_margin - notch
	var before := _label.size.x + next_gap
	# How far left the cards may come.
	var left := screen.x * 0.5 + before
	var heads := Rect2()
	if _hud and _hud.strip_rect().has_area():
		heads = _hud.lose_row_rect()
		left = _hud.strip_rect().end.x + hud_gap + before
		if heads.has_area():
			left = maxf(left, heads.end.x + hud_gap)
	var size := clampf((right - left) / _row.size.x, 0.05, 1.0)
	_row.scale = Vector2.ONE * size
	_row.position = Vector2(right - _row.size.x * size, top_margin)
	var middle := top_margin + _row.size.y * size * 0.5
	_label.position = Vector2(_row.position.x - before, middle - _label.size.y * 0.5)
	if heads.has_area():
		_label.position.y = minf(_label.position.y, heads.position.y - _label.size.y)


## Makes the cards anew.
func _fill_row() -> void:
	for card in cards():
		_row.remove_child(card)
		card.queue_free()
	var x := 0.0
	for household in _shown:
		var card := _make_card(household)
		card.position.x = x
		x += card.size.x + card_gap
		_row.add_child(card)
	_row.size = Vector2(maxf(x - card_gap, 1.0), order_size + card_padding * 2.0)


## A grey card with [param household]'s orders (DeliveryItems) on it.
func _make_card(household: Array) -> Panel:
	var card := _make_panel(card_color, corner_radius, outline_width)
	card.name = "Card"
	var step := order_size + order_gap
	card.size = Vector2(household.size() * step - order_gap, order_size) + Vector2.ONE * card_padding * 2.0
	for i in household.size():
		var item := household[i] as DeliveryItem
		var order := _make_panel(item.color.lerp(paper_color, paper_mix), paper_corner_radius)
		order.name = "Order%d" % i
		order.position = Vector2(card_padding + i * step, card_padding)
		order.size = Vector2.ONE * order_size
		var picture := _make_picture(item, Rect2(Vector2.ZERO, order.size))
		picture.name = "Picture"
		order.add_child(picture)
		card.add_child(order)
		if item.ingredients.size() > 1:
			var tab := _make_tab(item)
			tab.name = "Tab%d" % i
			tab.position = Vector2(order.position.x, card.size.y - _tab_tuck())
			card.add_child(tab)
	return card


## How far a tab goes up behind the card, past its round corners.
func _tab_tuck() -> float:
	return corner_radius + outline_width


## The tab with the ingredients of [param item], drawn behind the card.
func _make_tab(item: DeliveryItem) -> Panel:
	var tab := _make_panel(paper_color, corner_radius, tab_outline_width)
	tab.show_behind_parent = true
	var step := ingredient_size + ingredient_gap
	var left := (order_size - ingredient_size - step) * 0.5
	var top := _tab_tuck() + tab_padding
	for i in item.ingredients.size():
		# Two in each row, one left over in the middle of its own.
		var is_alone := i % 2 == 0 and i == item.ingredients.size() - 1
		var column := 0.5 if is_alone else float(i % 2)
		var place := Vector2(left + column * step, top + floorf(i / 2.0) * step)
		tab.add_child(_make_picture(item.ingredients[i], Rect2(place, Vector2.ONE * ingredient_size)))
	var rows := ceilf(item.ingredients.size() / 2.0)
	tab.size = Vector2(order_size, top + rows * step - ingredient_gap + tab_padding + tab_outline_width)
	return tab


func _make_panel(color: Color, radius: int, outline := 0) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = outline_color
	style.set_border_width_all(outline)
	style.set_corner_radius_all(radius)
	panel.add_theme_stylebox_override(&"panel", style)
	return panel


func _make_picture(item: DeliveryItem, area: Rect2) -> TextureRect:
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture = ItemPicture.sticker_for(item.model)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.position = area.position
	picture.size = area.size
	picture.modulate.a = picture_alpha
	return picture


func _make_label() -> Label:
	var label := Label.new()
	label.name = "Next"
	label.text = "NEXT"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", next_font_size)
	label.add_theme_color_override(&"font_color", next_text_color)
	label.add_theme_color_override(&"font_outline_color", outline_color)
	label.add_theme_constant_override(&"outline_size", next_outline_size)
	label.size = label.get_minimum_size()
	label.visible = false
	return label


func _tab_of(order: Control) -> Control:
	return order.get_parent().get_node_or_null("Tab" + str(order.name).trim_prefix("Order")) as Control
