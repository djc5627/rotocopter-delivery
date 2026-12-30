class_name EveningShop
extends CanvasLayer
## The evening's shop: up to two upgrades (Shop.offers()) as paper cards with tonight's price, the
## run's money over them, and under them what tomorrow brings and the Start button.
##
## All players share one cursor (MenuPush): left and right between the cards, down to
## Start and up again. Grab, Enter or A, or a tap, buys the card it's on (Shop.buy()),
## which gets a tick, or shakes it if there isn't enough money. Only Start starts the day
## (started), so nobody skips the shop by accident, and nothing is heard for the first
## arm_delay. The cursor starts on the first card, or on Start with no money for one.
##
## Built in code and scaled down (never up) to fit the screen, as CardPick is. It's in the
## group "touch_blockers", so a tap here doesn't also act an elf.

## Start was pressed (once per open()).
signal started

## Seconds after it appears before anything is heard.
@export_range(0.0, 5.0, 0.05) var arm_delay := 0.8
## The share of the visible width and height it may fill at most.
@export_range(0.1, 1.0, 0.01) var fit_margin := 0.94
## Seconds a card shakes when there isn't enough money, and how far (pixels).
@export_range(0.0, 2.0, 0.05) var shake_time := 0.35
@export_range(0.0, 100.0, 1.0) var shake_width := 14.0

@export_group("Look")
@export var dim_color := Color(0.05, 0.04, 0.08, 0.74)
@export var card_size := Vector2(400.0, 480.0)
@export_range(0.0, 200.0, 1.0) var card_gap := 64.0
@export_range(16.0, 512.0, 1.0) var picture_size := 196.0
@export var start_size := Vector2(520.0, 104.0)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export var price_color := Color(0.12, 0.5, 0.2)
## A price there isn't enough money for.
@export var dear_color := Color(0.7, 0.2, 0.18)
@export var cursor_color := Color(1.0, 0.8, 0.2)
@export var title_color := Color(1.0, 0.85, 0.3)
@export var text_color := Color(1.0, 0.97, 0.9)
@export var start_color := Color(0.36, 0.66, 0.32)
@export_range(8, 256, 1) var title_font_size := 80
@export_range(8, 128, 1) var tomorrow_font_size := 48
@export_range(8, 128, 1) var start_font_size := 54
## How big what the cursor is on is, how dim the rest, and a card there's no money for.
@export_range(1.0, 2.0, 0.01) var cursor_scale := 1.06
@export_range(0.0, 1.0, 0.01) var other_shade := 0.78
@export_range(0.0, 1.0, 0.01) var dear_shade := 0.5
## Scale a bought card pops to.
@export_range(1.0, 2.0, 0.01) var pop_scale := 1.2

const TITLE_HEIGHT := 134.0
const TOMORROW_HEIGHT := 112.0

var _push := MenuPush.new()
var _offers: Array[Upgrade] = []
var _cards: Array[PaperCard] = []
## The card it's on, or how many there are for Start.
var _cursor := 0
## The card it was on last, for going up from Start.
var _last_card := 0
## Seconds since it opened.
var _time := 0.0
## Seconds each card still shakes for.
var _shakes: Array[float] = []
var _done := false
## Everything but the dimming, laid out at full size and scaled to fit.
var _sheet: Control
var _title: Label
var _sold_out: Label
var _tomorrow_row: HBoxContainer
var _tomorrow: Label
var _tomorrow_picture: TextureRect
var _start: Button
var _start_box := StyleBoxFlat.new()


func _ready() -> void:
	layer = 10
	visible = false
	add_to_group(&"touch_blockers")
	add_to_group(&"evening_screens")
	_build()
	get_viewport().size_changed.connect(_fit)


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_update_look(delta)


func _physics_process(_delta: float) -> void:
	if not visible:
		return
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.grab_pressed() and not _push.is_echo():
			press()
			return


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		_push.expect_echo()
		# The pause menu's debug row may have added some.
		if visible:
			_show_money()


func _input(event: InputEvent) -> void:
	# Always read, so a stick already held as it opens doesn't count.
	var push := _push.read(event)
	if not visible:
		return
	if MenuPush.is_accept(event):
		get_viewport().set_input_as_handled()
		# The elf whose button it is hears it too.
		_push.expect_echo()
		press()
	elif push != Vector2i.ZERO and _time >= arm_delay:
		_move(push)


## Shows [param offers] for sale, [param favourite] as what tomorrow has most orders for
## (null for nothing) and [param day_name] on the Start button.
func open(offers: Array[Upgrade], favourite: DeliveryItem, day_name: String) -> void:
	_offers = offers
	_time = 0.0
	_done = false
	for card in _cards:
		card.free()
	_cards.clear()
	_shakes.clear()
	for i in offers.size():
		var card := PaperCard.new()
		card.name = "Card_%s" % offers[i].id
		card.picture_size = picture_size
		card.fill(card_size, offers[i].picture, offers[i].title, offers[i].text)
		card.pressed.connect(_on_tapped.bind(i))
		_sheet.add_child(card)
		_cards.append(card)
		_shakes.append(0.0)
	_sold_out.visible = offers.is_empty()
	_cursor = offers.size()
	_last_card = 0
	if Shop.can_afford() and not offers.is_empty():
		_cursor = 0
	_tomorrow_row.visible = favourite != null
	if favourite:
		_tomorrow.text = "Tomorrow: lots of %s!" % favourite.plural()
		_tomorrow_picture.texture = ItemPicture.sticker_for(favourite.model)
	_start.text = ("Start %s" % day_name).strip_edges()
	visible = true
	_fit()
	_show_money()
	_update_look(1.0)


func is_showing() -> bool:
	return visible


## What's for sale, and the card the cursor is on: how many there are means Start.
func offers() -> Array[Upgrade]:
	return _offers


func cursor() -> int:
	return _cursor


func is_on_start() -> bool:
	return _cursor == _offers.size()


## What it reads, "" for what isn't showing (for tests).
func title_text() -> String:
	return _title.text


func tomorrow_text() -> String:
	return _tomorrow.text if visible and _tomorrow_row.visible else ""


func start_text() -> String:
	return _start.text


func is_sold_out() -> bool:
	return visible and _sold_out.visible


func has_tick(i: int) -> bool:
	return _cards[i].is_ticked()


func is_shaking(i: int) -> bool:
	return _shakes[i] > 0.0


## Where they are on screen (for tests).
func card_rect(i: int) -> Rect2:
	return _cards[i].get_global_rect()


func start_rect() -> Rect2:
	return _start.get_global_rect()


func sheet_rect() -> Rect2:
	return _sheet.get_global_rect()


## True anywhere while it shows, so no tap reaches an elf.
func blocks_touch(_point: Vector2) -> bool:
	return visible


## A press from any player: buys the card the cursor is on, or starts the day.
func press() -> void:
	if not visible:
		return
	if is_on_start():
		start()
	elif _time >= arm_delay:
		_buy(_cursor)


## Starts the next day, whatever the cursor is on.
func start() -> void:
	if not visible or _done or _time < arm_delay:
		return
	_done = true
	visible = false
	started.emit()


func _on_tapped(i: int) -> void:
	if _time >= arm_delay:
		_cursor = i
		_last_card = i
		_buy(i)


func _buy(i: int) -> void:
	if Shop.owns(_offers[i].id):
		return
	if not Shop.buy(_offers[i]):
		_shakes[i] = shake_time
		return
	_cards[i].scale = Vector2.ONE * pop_scale
	_show_money()


func _move(push: Vector2i) -> void:
	if push.y > 0:
		_cursor = _offers.size()
	elif is_on_start():
		if push.y < 0 and not _offers.is_empty():
			_cursor = _last_card
	elif push.x != 0:
		_cursor = clampi(_cursor + push.x, 0, _offers.size() - 1)
		_last_card = _cursor


## The money left, each card's price in the colour that says if there's enough, and the
## ticks.
func _show_money() -> void:
	_title.text = "Shop · $%d" % RunState.run_total
	for i in _cards.size():
		var owned := Shop.owns(_offers[i].id)
		_cards[i].set_ticked(owned)
		if owned:
			_cards[i].set_money("Yours!", price_color)
		else:
			_cards[i].set_money("$%d" % Shop.price(), price_color if Shop.can_afford() else dear_color)


func _update_look(delta: float) -> void:
	var step := 1.0 - exp(-14.0 * delta)
	for i in _cards.size():
		var on := i == _cursor
		_shakes[i] = maxf(_shakes[i] - delta, 0.0)
		var shake := sin(_shakes[i] * 60.0) * shake_width * _shakes[i] / maxf(shake_time, 0.01)
		var row := card_size.x * _cards.size() + card_gap * (_cards.size() - 1)
		_cards[i].position = Vector2((_sheet.size.x - row) * 0.5 + i * (card_size.x + card_gap) + shake, TITLE_HEIGHT)
		_cards[i].scale = _cards[i].scale.lerp(Vector2.ONE * (cursor_scale if on else 1.0), step)
		var shade := 1.0 if on else other_shade
		if not Shop.owns(_offers[i].id) and not Shop.can_afford():
			shade *= dear_shade
			if on:
				shade = lerpf(dear_shade, 1.0, 0.4)
		_cards[i].modulate = _cards[i].modulate.lerp(Color(shade, shade, shade), step)
		_cards[i].z_index = 1 if on else 0
		_cards[i].set_edge(cursor_color if on else outline_color)
	var starting := is_on_start()
	_start.scale = _start.scale.lerp(Vector2.ONE * (cursor_scale if starting else 1.0), step)
	_start_box.border_color = cursor_color if starting else outline_color
	_start.modulate = _start.modulate.lerp(Color.WHITE if starting else Color(other_shade, other_shade, other_shade), step)


## Scales the sheet to the screen and centres it.
func _fit() -> void:
	var screen := get_viewport().get_visible_rect()
	# Always wide enough for two, and for tomorrow's words.
	_sheet.size = Vector2(card_size.x * 2.0 + card_gap + 60.0,
			TITLE_HEIGHT + card_size.y + TOMORROW_HEIGHT + start_size.y + 10.0)
	_title.size.x = _sheet.size.x
	_sold_out.position = Vector2(0.0, TITLE_HEIGHT)
	_sold_out.size = Vector2(_sheet.size.x, card_size.y)
	_tomorrow_row.position = Vector2(0.0, TITLE_HEIGHT + card_size.y + 12.0)
	_tomorrow_row.size = Vector2(_sheet.size.x, TOMORROW_HEIGHT - 20.0)
	_start.position = Vector2((_sheet.size.x - start_size.x) * 0.5, TITLE_HEIGHT + card_size.y + TOMORROW_HEIGHT)
	var room := screen.size * fit_margin
	_sheet.scale = Vector2.ONE * minf(1.0, minf(room.x / _sheet.size.x, room.y / _sheet.size.y))
	_sheet.position = screen.position + (screen.size - _sheet.size * _sheet.scale) * 0.5


func _build() -> void:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = dim_color
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_sheet = Control.new()
	_sheet.name = "Sheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_title = _label("Title", title_font_size, title_color)
	_sheet.add_child(_title)
	_sold_out = _label("SoldOut", title_font_size, text_color)
	_sold_out.text = "Sold out!"
	_sheet.add_child(_sold_out)
	_tomorrow_row = HBoxContainer.new()
	_tomorrow_row.name = "Tomorrow"
	_tomorrow_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tomorrow_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tomorrow_row.add_theme_constant_override("separation", 14)
	_tomorrow_picture = PaperCard.sticker_rect(null, 88.0)
	_tomorrow_row.add_child(_tomorrow_picture)
	_tomorrow = _label("Words", tomorrow_font_size, text_color)
	_tomorrow_row.add_child(_tomorrow)
	_sheet.add_child(_tomorrow_row)
	_start = Button.new()
	_start.name = "Start"
	_start.focus_mode = Control.FOCUS_NONE
	_start.size = start_size
	_start.pivot_offset = start_size * 0.5
	_start_box.bg_color = start_color
	_start_box.set_border_width_all(10)
	_start_box.set_corner_radius_all(26)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		_start.add_theme_stylebox_override(state, _start_box)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_start.add_theme_color_override(color_name, text_color)
	_start.add_theme_color_override("font_outline_color", outline_color)
	_start.add_theme_constant_override("outline_size", 12)
	_start.add_theme_font_size_override("font_size", start_font_size)
	_start.pressed.connect(start)
	_sheet.add_child(_start)


func _label(label_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", 16)
	return label
