class_name OrderTickets
extends CanvasLayer
## The orders, as a row of tickets in the top-right corner of the screen,
## beside the HUD's clock bar: one per waiting customer, oldest on the left.
##
## Each ticket is a card in its customer's roof colour (Home.address_color())
## with a paper square in their wanted_item's colour holding the item's sticker
## (ItemPicture, the same as in the customer's speech bubble; a package's on
## plain paper for a customer who takes any package). The row has
## max_tickets fixed slots, the last against the right edge (inside a phone's
## notch), so a ticket doesn't move when later ones arrive. It shows the
## oldest max_tickets; the rest wait their turn. A ticket goes when its
## customer is served or gives up (no longer wants_package(), or freed), and
## the row closes up.
##
## After them, in the slots left, come "next" tickets: the spawners'
## upcoming_orders() (orders picked for customers yet to come out), each grey
## with its paper mixed towards grey (next_paper_mix) and marked NEXT under it,
## so an elf can pack ahead. When that customer comes out, theirs becomes a
## normal ticket in their roof colour.
##
## A ticket for a recipe (an item with ingredients) has a paper tab hanging from
## under its card, with its ingredients' stickers side by side, a third under the first two. On a "next"
## ticket the tab is grey too, and NEXT goes under it.
##
## The part customer's ticket (Character.offer) has a gold edge between two thin dark lines
## in place of the dark one.
##
## The ticket of a customer whose patience can run out (Character.has_patience) has a bar
## above its paper with how much is left, in the colours of the ring round their bubble
## (PatienceColors). It shrinks towards the left, on a dark track. "Next" tickets have none.
##
## It finds its customers itself: the spawner export if set, else every
## CustomerSpawner in group "customer_spawners". Built in code. Sizes are in
## pixels at the 1152x648 base size, where five tickets just fit beside the
## clock bar.

## The spawner whose customers it shows. Empty: every spawner in group
## "customer_spawners".
@export var spawner: CustomerSpawner
## How many tickets fit in the row; the oldest waiting customers are shown.
@export_range(1, 20) var max_tickets := 5

@export_group("Look")
## Width and height of a ticket, in pixels.
@export var ticket_size := Vector2(54, 66)
## Gap between neighbouring tickets, in pixels.
@export_range(0.0, 50.0, 1.0) var ticket_gap := 4.0
## Pixels from the top of the screen.
@export_range(0.0, 200.0, 1.0) var top_margin := 10.0
## Pixels from the right edge of the screen to the last slot.
@export_range(0.0, 200.0, 1.0) var right_margin := 9.0
## Roof colour showing round the paper, in pixels, and above it.
@export_range(0.0, 30.0, 1.0) var paper_margin := 6.0
@export_range(0.0, 40.0, 1.0) var paper_top := 13.0
@export_range(0, 16, 1) var outline_width := 3
@export_range(0, 32, 1) var corner_radius := 7
@export var outline_color := Color(0.15, 0.12, 0.18)
## The paper of a customer who takes any package. The others' are in their item's
## colour.
@export var paper_color := Color(1.0, 0.97, 0.9)

@export_group("Patience")
## Height of the bar with its dark edge, in pixels: it stands on the paper, and has to stay
## clear of a gold edge above it.
@export_range(2.0, 40.0, 1.0) var bar_height := 8.0
## Width of the dark edge round the bar, in pixels.
@export_range(0.0, 8.0, 1.0) var bar_line_width := 1.0
@export_range(0, 16, 1) var bar_corner_radius := 3
@export_group("Recipe tab")
## Width and height of each ingredient's sticker, in pixels.
@export_range(4.0, 64.0, 1.0) var ingredient_size := 22.0
## Space between the stickers, in pixels.
@export_range(0.0, 20.0, 0.5) var ingredient_gap := 1.0
## Space above and below the stickers, in pixels.
@export_range(0.0, 20.0, 0.5) var tab_padding := 1.0
## How much narrower than the card the tab is on each side, in pixels.
@export_range(0.0, 20.0, 0.5) var tab_inset := 2.0
@export_range(0, 16, 1) var tab_outline_width := 2
@export_group("Copter part")
## The edge of the part customer's ticket.
@export var offer_color := CopterBook.GOLD
## Width of the gold edge, and of the dark lines outside and inside it, in pixels.
@export_range(0.0, 16.0, 1.0) var offer_edge_width := 4.0
@export_range(0.0, 8.0, 1.0) var offer_line_width := 1.0
@export_group("Next tickets")
## Card colour of a "next" ticket (an order whose customer hasn't come out).
@export var next_color := Color(0.62, 0.62, 0.66)
@export var next_paper_color := Color(0.86, 0.86, 0.88)
## How far a "next" ticket's paper goes from its item's colour to next_paper_color.
@export_range(0.0, 1.0, 0.05) var next_paper_mix := 0.6
## How solid the item's picture is on a "next" ticket.
@export_range(0.0, 1.0, 0.05) var next_picture_alpha := 0.7
@export var next_text_color := Color(1.0, 0.97, 0.9)
@export_range(6, 64, 1) var next_font_size := 13
@export_range(0, 32, 1) var next_outline_size := 6

## The customers it knows are waiting, oldest first: each [customer, home].
var _entries: Array[Array] = []
## Customer → their ticket (only for the shown ones).
var _tickets := {}
## The "next" tickets shown after the waiting ones, first next.
var _next_tickets: Array[Control] = []
## Holds the tickets, anchored to the top-right corner.
var _row: Control


func _ready() -> void:
	_row = Control.new()
	_row.name = "Row"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	add_child(_row)
	get_viewport().size_changed.connect(_place_row)
	_place_row()


## The tickets showing now, left (oldest) to right.
func tickets() -> Array[Control]:
	var shown: Array[Control] = []
	for customer in ticket_customers():
		if _tickets.has(customer):
			shown.append(_tickets[customer] as Control)
	return shown


## The customers whose tickets are showing now, left (oldest) to right.
func ticket_customers() -> Array[Character]:
	var shown: Array[Character] = []
	for i in mini(_entries.size(), max_tickets):
		shown.append(_entries[i][0] as Character)
	return shown


## The "next" tickets showing now (upcoming orders), left to right.
func next_tickets() -> Array[Control]:
	return _next_tickets.duplicate()


## The roof colour on [param ticket].
func ticket_color(ticket: Control) -> Color:
	return (ticket.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color


## The colour of [param ticket]'s paper.
func ticket_paper(ticket: Control) -> Color:
	return _paper_style(ticket).bg_color


## Whether [param ticket] has the gold edge of the part customer's.
func has_gold_edge(ticket: Control) -> bool:
	return ticket.has_node(^"GoldEdge")


## Whether [param ticket] has a bar with its customer's patience.
func has_patience_bar(ticket: Control) -> bool:
	return _bar(ticket).visible


## How much of [param ticket]'s bar is filled, 0 to 1.
func patience_shown(ticket: Control) -> float:
	return _bar_fill(ticket).size.x / _bar_room().x if _bar_fill(ticket).visible else 0.0


## The colour of [param ticket]'s bar.
func patience_color(ticket: Control) -> Color:
	return (_bar_fill(ticket).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color


## [param ticket]'s bar with its dark edge, on screen; empty if it has none.
func patience_bar_rect(ticket: Control) -> Rect2:
	return _bar(ticket).get_global_rect() if has_patience_bar(ticket) else Rect2()


## The sticker shown on [param ticket] (ItemPicture's texture), or null.
func ticket_picture(ticket: Control) -> Texture2D:
	return (ticket.get_node(^"Picture") as TextureRect).texture


## The ingredients' stickers on [param ticket]'s tab, left to right; none if it has
## no tab (it isn't for a recipe).
func ticket_ingredients(ticket: Control) -> Array[Texture2D]:
	var shown: Array[Texture2D] = []
	if _tab(ticket).visible:
		for sticker: TextureRect in _tab(ticket).get_children():
			if sticker.visible:
				shown.append(sticker.texture)
	return shown


## The part of [param ticket]'s tab that shows under its card, on screen; empty
## if it has no tab.
func ticket_tab_rect(ticket: Control) -> Rect2:
	if not _tab(ticket).visible:
		return Rect2()
	var rect := _tab(ticket).get_global_rect()
	var card_bottom := ticket.get_global_rect().end.y
	return Rect2(rect.position.x, card_bottom, rect.size.x, rect.end.y - card_bottom)


## [param ticket]'s screen rect, with its tab and its NEXT label if it has them.
func ticket_rect(ticket: Control) -> Rect2:
	var rect := ticket.get_global_rect()
	if _tab(ticket).visible:
		rect = rect.merge(_tab(ticket).get_global_rect())
	var label := ticket.get_node_or_null(^"Next") as Label
	return rect.merge(label.get_global_rect()) if label else rect


func _physics_process(_delta: float) -> void:
	_update_entries()
	_update_tickets()


## Puts the row in the top-right corner, clear of a phone's notch.
func _place_row() -> void:
	var width := max_tickets * (ticket_size.x + ticket_gap) - ticket_gap
	var inset := TouchControls.safe_insets(get_viewport().get_visible_rect().size).y
	_row.offset_right = -(right_margin + inset)
	_row.offset_left = _row.offset_right - width
	_row.offset_top = top_margin
	_row.offset_bottom = top_margin + ticket_size.y


## Drops the customers no longer waiting and adds new ones, oldest first.
func _update_entries() -> void:
	for i in range(_entries.size() - 1, -1, -1):
		var customer: Variant = _entries[i][0]
		if not is_instance_valid(customer) or not (customer as Character).wants_package():
			_entries.remove_at(i)
	for found in _spawners():
		var homes := found.get_homes()
		for customer in found.waiting_customers():
			if not customer.wants_package() or _knows(customer):
				continue
			_entries.append([customer, _home_of(customer, homes)])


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


func _knows(customer: Character) -> bool:
	for entry in _entries:
		if entry[0] == customer:
			return true
	return false


static func _home_of(customer: Character, homes: Array[Home]) -> Home:
	for home in homes:
		if is_instance_valid(home) and home.customer == customer:
			return home
	return null


## Frees the tickets of customers no longer shown, makes the missing ones, and
## lays the row out left to right.
func _update_tickets() -> void:
	var shown := ticket_customers()
	for customer: Variant in _tickets.keys():
		if not shown.has(customer):
			_remove(_tickets[customer] as Control)
			_tickets.erase(customer)
	for i in shown.size():
		var customer := shown[i]
		var ticket: Control = _tickets.get(customer)
		if ticket == null:
			var home := _entries[i][1] as Home
			ticket = _make_ticket(home.address_color() if is_instance_valid(home) else Color.WHITE)
			if customer.offer:
				_add_gold_edge(ticket)
			_tickets[customer] = ticket
			_row.add_child(ticket)
		var item := customer.wanted_item
		_show_item(ticket, item, item.color if item else paper_color)
		_show_patience(ticket, customer)
		ticket.position = _slot_position(i)
	_update_next_tickets(shown.size())


## Shows the spawners' upcoming orders as "next" tickets in the slots after
## the [param used] waiting ones.
func _update_next_tickets(used: int) -> void:
	var upcoming: Array[DeliveryItem] = []
	for found in _spawners():
		upcoming.append_array(found.upcoming_orders())
	var count := clampi(max_tickets - used, 0, upcoming.size())
	while _next_tickets.size() > count:
		_remove(_next_tickets.pop_back() as Control)
	while _next_tickets.size() < count:
		var ticket := _make_next_ticket()
		_row.add_child(ticket)
		_next_tickets.append(ticket)
	for i in count:
		var item := upcoming[i]
		_show_item(_next_tickets[i], item,
				item.color.lerp(next_paper_color, next_paper_mix) if item else next_paper_color)
		_next_tickets[i].position = _slot_position(used + i)


func _remove(ticket: Control) -> void:
	_row.remove_child(ticket)
	ticket.queue_free()


## Where ticket slot [param i] sits in the row (slot 0 at the left end).
func _slot_position(i: int) -> Vector2:
	return Vector2(i * (ticket_size.x + ticket_gap), 0.0)


## A ticket: a card in [param color] with a square of paper on it, and an empty
## picture over that (_show_item fills in both).
func _make_ticket(color: Color) -> Panel:
	var ticket := Panel.new()
	ticket.name = "Ticket"
	ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticket.size = ticket_size
	var card := StyleBoxFlat.new()
	card.bg_color = color
	card.border_color = outline_color
	card.set_border_width_all(outline_width)
	card.set_corner_radius_all(corner_radius)
	ticket.add_theme_stylebox_override(&"panel", card)
	var area := Rect2(paper_margin, paper_top, ticket_size.x - paper_margin * 2.0,
			ticket_size.y - paper_top - paper_margin)
	var sheet := Panel.new()
	sheet.name = "Paper"
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.position = area.position
	sheet.size = area.size
	var sheet_style := StyleBoxFlat.new()
	sheet_style.set_corner_radius_all(maxi(corner_radius - outline_width, 0))
	sheet.add_theme_stylebox_override(&"panel", sheet_style)
	ticket.add_child(sheet)
	var picture := TextureRect.new()
	picture.name = "Picture"
	_set_up_picture(picture, area)
	ticket.add_child(picture)
	ticket.add_child(_make_bar())
	ticket.add_child(_make_tab())
	return ticket


## The bar for a customer's patience, hidden until _show_patience has some to show.
func _make_bar() -> Panel:
	var bar := _make_bar_part("Patience", outline_color, bar_corner_radius)
	bar.position = Vector2(paper_margin, paper_top - bar_height)
	bar.size = Vector2(ticket_size.x - paper_margin * 2.0, bar_height)
	bar.visible = false
	var fill := _make_bar_part("Fill", PatienceColors.GREEN, maxi(bar_corner_radius - roundi(bar_line_width), 0))
	fill.position = Vector2.ONE * bar_line_width
	fill.size = _bar_room()
	bar.add_child(fill)
	return bar


func _make_bar_part(part_name: String, color: Color, radius: int) -> Panel:
	var part := Panel.new()
	part.name = part_name
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	part.add_theme_stylebox_override(&"panel", style)
	return part


## How big the bar is inside its dark edge when it's full.
func _bar_room() -> Vector2:
	return Vector2(ticket_size.x - paper_margin * 2.0, bar_height) - Vector2.ONE * bar_line_width * 2.0


## Shows how much patience [param customer] has left on their [param ticket], if it can
## run out.
func _show_patience(ticket: Control, customer: Character) -> void:
	_bar(ticket).visible = customer.has_patience
	if not customer.has_patience:
		return
	var share := clampf(customer.patience_share, 0.0, 1.0)
	var fill := _bar_fill(ticket)
	fill.visible = share > 0.0
	fill.size.x = _bar_room().x * share
	var style := fill.get_theme_stylebox(&"panel") as StyleBoxFlat
	var color := PatienceColors.color_for(share)
	if style.bg_color != color:
		style.bg_color = color


## Draws [param ticket]'s edge in gold, between two thin dark lines so it shows on
## any roof colour. The outer line is just outside the card.
func _add_gold_edge(ticket: Control) -> void:
	var whole := Rect2(Vector2.ZERO, ticket_size)
	var line := offer_line_width
	_add_frame(ticket, "OuterLine", whole.grow(line), outline_color, line, corner_radius + line)
	_add_frame(ticket, "GoldEdge", whole, offer_color, offer_edge_width, corner_radius)
	_add_frame(ticket, "InnerLine", whole.grow(-offer_edge_width), outline_color, line,
			corner_radius - offer_edge_width)


## An empty frame on [param ticket], [param width] wide inside [param rect].
func _add_frame(ticket: Control, frame_name: String, rect: Rect2, color: Color, width: float, radius: float) -> void:
	var frame := Panel.new()
	frame.name = frame_name
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.position = rect.position
	frame.size = rect.size
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = color
	style.set_border_width_all(roundi(width))
	style.set_corner_radius_all(maxi(roundi(radius), 0))
	frame.add_theme_stylebox_override(&"panel", style)
	ticket.add_child(frame)


## A recipe's tab, hidden until _show_item has ingredients for it. It's drawn
## behind the card, with its top tucked under the card's round corners.
func _make_tab() -> Panel:
	var tuck := float(corner_radius + outline_width)
	var tab := Panel.new()
	tab.name = "Tab"
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.show_behind_parent = true
	tab.visible = false
	tab.position = Vector2(tab_inset, ticket_size.y - tuck)
	tab.size.x = ticket_size.x - tab_inset * 2.0
	var style := StyleBoxFlat.new()
	style.bg_color = paper_color
	style.border_color = outline_color
	style.set_border_width_all(tab_outline_width)
	style.set_corner_radius_all(corner_radius)
	tab.add_theme_stylebox_override(&"panel", style)
	var step := ingredient_size + ingredient_gap
	var left := (tab.size.x - ingredient_size - step) * 0.5
	for place: Vector2 in [Vector2.ZERO, Vector2(step, 0.0), Vector2(step * 0.5, step)]:
		var sticker := TextureRect.new()
		sticker.name = "Ingredient%d" % (tab.get_child_count() + 1)
		_set_up_picture(sticker, Rect2(Vector2(left, tuck + tab_padding) + place, Vector2.ONE * ingredient_size))
		tab.add_child(sticker)
	return tab


func _set_up_picture(picture: TextureRect, area: Rect2) -> void:
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.position = area.position
	picture.size = area.size


## A grey ticket marked NEXT just under it (_show_item moves that under a tab).
func _make_next_ticket() -> Panel:
	var ticket := _make_ticket(next_color)
	ticket.name = "NextTicket"
	(ticket.get_node(^"Picture") as TextureRect).modulate.a = next_picture_alpha
	(_tab(ticket).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color = next_paper_color
	for sticker: TextureRect in _tab(ticket).get_children():
		sticker.modulate.a = next_picture_alpha
	var label := Label.new()
	label.name = "Next"
	label.text = "NEXT"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", next_font_size)
	label.add_theme_color_override(&"font_color", next_text_color)
	label.add_theme_color_override(&"font_outline_color", outline_color)
	label.add_theme_constant_override(&"outline_size", next_outline_size)
	label.size = Vector2(ticket_size.x, 0.0)
	ticket.add_child(label)
	return ticket


## Shows [param item]'s sticker on [param ticket] (a package's for no item), on
## [param paper], and its ingredients on the tab if it's a recipe. The NEXT label, if
## it has one, goes under what's there.
func _show_item(ticket: Control, item: DeliveryItem, paper: Color) -> void:
	var picture := ticket.get_node(^"Picture") as TextureRect
	var texture := ItemPicture.sticker_for(item.model if item else null)
	if picture.texture != texture:
		picture.texture = texture
	var sheet := _paper_style(ticket)
	if sheet.bg_color != paper:
		sheet.bg_color = paper
	var tab := _tab(ticket)
	tab.visible = item != null and not item.ingredients.is_empty()
	if tab.visible:
		var bottom := 0.0
		for i in tab.get_child_count():
			var sticker := tab.get_child(i) as TextureRect
			sticker.visible = i < item.ingredients.size()
			if sticker.visible:
				sticker.texture = ItemPicture.sticker_for(item.ingredients[i].model)
				bottom = sticker.position.y + sticker.size.y
		tab.size.y = bottom + tab_padding + tab_outline_width
	var label := ticket.get_node_or_null(^"Next") as Label
	if label:
		label.position.y = tab.position.y + tab.size.y if tab.visible else ticket_size.y - 2.0


func _bar(ticket: Control) -> Panel:
	return ticket.get_node(^"Patience") as Panel


func _bar_fill(ticket: Control) -> Panel:
	return _bar(ticket).get_node(^"Fill") as Panel


func _tab(ticket: Control) -> Panel:
	return ticket.get_node(^"Tab") as Panel


func _paper_style(ticket: Control) -> StyleBoxFlat:
	return (ticket.get_node(^"Paper") as Panel).get_theme_stylebox(&"panel") as StyleBoxFlat
