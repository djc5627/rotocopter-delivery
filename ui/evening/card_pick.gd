class_name CardPick
extends CanvasLayer
## The evening's two cards, side by side: paper cards like the order tickets, each with
## one big sticker, its name and a short line. A trouble's is edged in red, with the cash
## it pays under the line.
##
## All players share one cursor: left and right move it (MenuPush), and Grab, Enter or A
## takes the card it's on, or a tap takes the one it lands on. Nothing is heard for the
## first arm_delay, so a press meant for the screen before doesn't pick one. The card
## taken pops and the other drops away (picked); then show_tomorrow() has the words for
## what's coming, and after tomorrow_time, or a press, it's finished.
##
## Built in code and scaled down (never up) to fit the screen, as DayResults is. It's in
## the group "touch_blockers", so a tap here doesn't also act an elf.

## A card was taken (once per open()).
signal picked(card: WeekCard)
## It's been seen, tomorrow's words too: on to what's next.
signal finished

## Seconds after it appears before anything is heard, and again after a card is taken.
@export_range(0.0, 5.0, 0.05) var arm_delay := 0.8
## Seconds between a card being taken and tomorrow's words, and how long those stay.
@export_range(0.0, 5.0, 0.05) var picked_time := 0.8
@export_range(0.0, 10.0, 0.1) var tomorrow_time := 2.0
## The share of the visible width and height it may fill at most.
@export_range(0.1, 1.0, 0.01) var fit_margin := 0.92

@export_group("Look")
@export var dim_color := Color(0.05, 0.04, 0.08, 0.74)
@export var card_size := Vector2(430.0, 560.0)
@export_range(0.0, 200.0, 1.0) var card_gap := 64.0
@export_range(16.0, 512.0, 1.0) var picture_size := 270.0
@export var paper_color := Color(1.0, 0.97, 0.9)
@export var ink_color := Color(0.22, 0.17, 0.24)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export var trouble_color := Color(0.85, 0.2, 0.18)
@export var cash_color := Color(0.12, 0.5, 0.2)
## The edge of the card the cursor is on.
@export var cursor_color := Color(1.0, 0.8, 0.2)
@export var title_color := Color(1.0, 0.85, 0.3)
@export var text_color := Color(1.0, 0.97, 0.9)
@export_range(0, 64, 1) var edge_width := 10
@export_range(0, 64, 1) var corner_radius := 22
@export_range(8, 256, 1) var title_font_size := 84
@export_range(8, 128, 1) var name_font_size := 44
@export_range(8, 128, 1) var text_font_size := 32
@export_range(8, 128, 1) var cash_font_size := 46
@export_range(8, 128, 1) var tomorrow_font_size := 56
## How big the card the cursor is on is, and how dim the other.
@export_range(1.0, 2.0, 0.01) var cursor_scale := 1.07
@export_range(0.0, 1.0, 0.01) var other_shade := 0.68
## Scale the taken card pops to.
@export_range(1.0, 2.0, 0.01) var pop_scale := 1.22

## What each kind of card is called over the two.
const TITLES := {
	WeekCard.Kind.PLACE: "Where to this week?",
	WeekCard.Kind.ORDER: "What's new this week?",
	WeekCard.Kind.FRAGILE: "What's new this week?",
	WeekCard.Kind.TROUBLE: "Trouble on Friday!",
}
const TITLE_HEIGHT := 130.0
## Room under the cards for tomorrow's words.
const TOMORROW_HEIGHT := 120.0

var _push := MenuPush.new()
var _offers: Array[WeekCard] = []
var _buttons: Array[Button] = []
var _cursor := 0
## The card taken, or -1.
var _taken := -1
## Seconds since it opened, or since a card was taken.
var _time := 0.0
var _finished := false
var _dim: ColorRect
## Everything but the dimming, laid out at full size and scaled to fit.
var _sheet: Control
var _title: Label
var _tomorrow: Label
var _tomorrow_picture: TextureRect
var _tomorrow_row: HBoxContainer


func _ready() -> void:
	layer = 10
	visible = false
	add_to_group(&"touch_blockers")
	_build()
	get_viewport().size_changed.connect(_fit)


func _process(delta: float) -> void:
	if not visible or _finished:
		return
	_time += delta
	_update_look(delta)
	if _taken >= 0:
		_tomorrow_row.visible = _time >= picked_time and _tomorrow.text != ""
		var wait := picked_time + (tomorrow_time if _tomorrow.text != "" else 0.0)
		if _time >= wait:
			_finish()


func _physics_process(_delta: float) -> void:
	if not visible:
		return
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.grab_pressed():
			press()
			return


func _input(event: InputEvent) -> void:
	# Always read, so a stick already held as it opens doesn't count.
	var push := _push.read(event)
	if not visible:
		return
	if MenuPush.is_accept(event):
		get_viewport().set_input_as_handled()
		press()
	elif push.x != 0 and _taken < 0 and _time >= arm_delay:
		_cursor = clampi(_cursor + push.x, 0, _offers.size() - 1)


## Shows [param offers], with the cursor on the first.
func open(offers: Array[WeekCard]) -> void:
	_offers = offers
	_cursor = 0
	_taken = -1
	_time = 0.0
	_finished = false
	_tomorrow.text = ""
	_tomorrow_row.visible = false
	_title.text = TITLES.get(offers[0].kind, "")
	for button in _buttons:
		button.free()
	_buttons.clear()
	for i in offers.size():
		var button := _make_card(offers[i])
		button.position = Vector2(i * (card_size.x + card_gap), TITLE_HEIGHT)
		button.pressed.connect(_on_tapped.bind(i))
		_sheet.add_child(button)
		_buttons.append(button)
	visible = true
	_fit()
	_update_look(1.0)


func is_showing() -> bool:
	return visible


## The cards on it, and which one the cursor is on (for tests).
func offers() -> Array[WeekCard]:
	return _offers


func cursor() -> int:
	return _cursor


## Tomorrow's words while they show, else "" (for tests).
func tomorrow_text() -> String:
	return _tomorrow.text if visible and _tomorrow_row.visible else ""


## A card's rect on screen, and the whole sheet's (for tests).
func card_rect(i: int) -> Rect2:
	return _buttons[i].get_global_rect()


func sheet_rect() -> Rect2:
	return _sheet.get_global_rect()


## True anywhere while it shows, so no tap reaches an elf.
func blocks_touch(_point: Vector2) -> bool:
	return visible


## A press from any player: takes the card the cursor is on, or once one is taken goes on
## from tomorrow's words.
func press() -> void:
	if not visible or _finished:
		return
	if _taken < 0:
		_take(_cursor)
	elif _tomorrow_row.visible and _time >= picked_time + arm_delay:
		_finish()


## What tomorrow has most orders for, shown once the card has popped. Null: nothing.
func show_tomorrow(item: DeliveryItem) -> void:
	if item == null:
		return
	_tomorrow.text = "Tomorrow: lots of %s!" % item.plural()
	_tomorrow_picture.texture = ItemPicture.sticker_for(item.model)


func _on_tapped(i: int) -> void:
	if _taken < 0:
		_take(i)
	else:
		press()


func _take(i: int) -> void:
	if _time < arm_delay:
		return
	_cursor = i
	_taken = i
	_time = 0.0
	picked.emit(_offers[i])


func _finish() -> void:
	_finished = true
	finished.emit()


## The cursor's card a little bigger and bright; once one is taken, it pops and moves to
## the middle while the other falls off the screen.
func _update_look(delta: float) -> void:
	var step := 1.0 - exp(-14.0 * delta)
	for i in _buttons.size():
		var button := _buttons[i]
		var on := i == _cursor
		var home := Vector2(i * (card_size.x + card_gap), TITLE_HEIGHT)
		var to_scale := cursor_scale if on else 1.0
		if _taken >= 0:
			if on:
				home.x = (_sheet.size.x - card_size.x) * 0.5
				to_scale = lerpf(pop_scale, 1.0, clampf(_time / maxf(picked_time * 0.6, 0.01), 0.0, 1.0))
			else:
				home.y += 2400.0 * _time * _time
				button.rotation = _time * (0.7 if i > 0 else -0.7)
			button.position = button.position.lerp(home, step) if on else home
		button.scale = button.scale.lerp(Vector2.ONE * to_scale, step)
		button.modulate = button.modulate.lerp(Color.WHITE if on else Color(other_shade, other_shade, other_shade), step)
		button.z_index = 1 if on else 0
		var edge := button.get_theme_stylebox(&"normal") as StyleBoxFlat
		edge.border_color = cursor_color if on else _edge_color(_offers[i])
		(button.get_node(^"Trouble") as Panel).visible = on and _offers[i].kind == WeekCard.Kind.TROUBLE


func _edge_color(card: WeekCard) -> Color:
	return trouble_color if card.kind == WeekCard.Kind.TROUBLE else outline_color


## Scales the sheet to the screen and centres it.
func _fit() -> void:
	var screen := get_viewport().get_visible_rect()
	var count := maxi(_offers.size(), 1)
	_sheet.size = Vector2(card_size.x * count + card_gap * (count - 1), TITLE_HEIGHT + card_size.y + TOMORROW_HEIGHT)
	_title.size.x = _sheet.size.x
	_tomorrow_row.position.y = _sheet.size.y - TOMORROW_HEIGHT + 20.0
	_tomorrow_row.size = Vector2(_sheet.size.x, TOMORROW_HEIGHT - 20.0)
	var room := screen.size * fit_margin
	_sheet.scale = Vector2.ONE * minf(1.0, minf(room.x / _sheet.size.x, room.y / _sheet.size.y))
	_sheet.position = screen.position + (screen.size - _sheet.size * _sheet.scale) * 0.5


func _build() -> void:
	_dim = ColorRect.new()
	_dim.name = "Dim"
	_dim.color = dim_color
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_sheet = Control.new()
	_sheet.name = "Sheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_title = _label("Title", title_font_size, title_color, true)
	_sheet.add_child(_title)
	_tomorrow_row = HBoxContainer.new()
	_tomorrow_row.name = "Tomorrow"
	_tomorrow_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tomorrow_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tomorrow_row.add_theme_constant_override("separation", 14)
	_tomorrow_picture = _picture_rect(100.0)
	_tomorrow_row.add_child(_tomorrow_picture)
	_tomorrow = _label("Words", tomorrow_font_size, text_color, true)
	_tomorrow_row.add_child(_tomorrow)
	_sheet.add_child(_tomorrow_row)


func _make_card(card: WeekCard) -> Button:
	var button := Button.new()
	button.name = "Card_%s" % card.id
	button.focus_mode = Control.FOCUS_NONE
	button.size = card_size
	button.pivot_offset = card_size * 0.5
	var paper := StyleBoxFlat.new()
	paper.bg_color = paper_color
	paper.border_color = _edge_color(card)
	paper.set_border_width_all(edge_width)
	paper.set_corner_radius_all(corner_radius)
	paper.shadow_color = Color(outline_color, 0.45)
	paper.shadow_size = 10
	paper.shadow_offset = Vector2(0, 6)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, paper)
	# A trouble stays edged in red under the cursor's own edge.
	var red := Panel.new()
	red.name = "Trouble"
	red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	red.position = Vector2.ONE * edge_width
	red.size = card_size - Vector2.ONE * edge_width * 2.0
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = trouble_color
	line.set_border_width_all(roundi(edge_width * 0.7))
	line.set_corner_radius_all(maxi(corner_radius - edge_width, 0))
	red.add_theme_stylebox_override("panel", line)
	button.add_child(red)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.position = Vector2(28.0, 22.0)
	box.size = card_size - box.position * 2.0
	box.add_theme_constant_override("separation", 6)
	button.add_child(box)
	var picture := _picture_rect(picture_size)
	picture.name = "Picture"
	picture.texture = ItemPicture.sticker_for(card.picture_now())
	box.add_child(picture)
	var title := _label("Name", name_font_size, ink_color, false)
	title.text = card.title
	box.add_child(title)
	var words := _label("Text", text_font_size, ink_color, false)
	words.text = card.text
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(words)
	if card.cash > 0:
		var cash := _label("Cash", cash_font_size, cash_color, false)
		cash.text = "+$%d now" % card.cash
		box.add_child(cash)
	return button


func _picture_rect(side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2.ONE * side
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return picture


func _label(label_name: String, font_size: int, color: Color, outlined: bool) -> Label:
	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if outlined:
		label.add_theme_color_override("font_outline_color", outline_color)
		label.add_theme_constant_override("outline_size", 16)
	return label
