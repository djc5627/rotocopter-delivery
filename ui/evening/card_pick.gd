class_name CardPick
extends CanvasLayer
## The evening's two cards, side by side (PaperCard). A trouble's is edged in red, with the cash
## it pays under the line.
##
## All players share one cursor: left and right move it (MenuPush), and Grab, Enter or A
## takes the card it's on, or a tap takes the one it lands on. Nothing is heard for the
## first arm_delay, so a press meant for the screen before doesn't pick one. The card
## taken pops and the other drops away (picked), and picked_time later it's finished.
##
## Built in code and scaled down (never up) to fit the screen, as DayResults is. It's in
## the group "touch_blockers", so a tap here doesn't also act an elf.

## A card was taken (once per open()).
signal picked(card: WeekCard)
## The card's pop has been seen: on to what's next.
signal finished

## Seconds after it appears before anything is heard.
@export_range(0.0, 5.0, 0.05) var arm_delay := 0.8
## Seconds between a card being taken and the end of it.
@export_range(0.0, 5.0, 0.05) var picked_time := 0.8
## The share of the visible width and height it may fill at most.
@export_range(0.1, 1.0, 0.01) var fit_margin := 0.92

@export_group("Look")
@export var dim_color := Color(0.05, 0.04, 0.08, 0.74)
@export var card_size := Vector2(430.0, 560.0)
@export_range(0.0, 200.0, 1.0) var card_gap := 64.0
@export var outline_color := Color(0.15, 0.12, 0.18)
@export var trouble_color := Color(0.85, 0.2, 0.18)
@export var cash_color := Color(0.12, 0.5, 0.2)
## The edge of the card the cursor is on.
@export var cursor_color := Color(1.0, 0.8, 0.2)
@export var title_color := Color(1.0, 0.85, 0.3)
@export_range(8, 256, 1) var title_font_size := 84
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

var _push := MenuPush.new()
var _offers: Array[WeekCard] = []
var _buttons: Array[PaperCard] = []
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


func _ready() -> void:
	layer = 10
	visible = false
	add_to_group(&"touch_blockers")
	add_to_group(&"evening_screens")
	_build()
	get_viewport().size_changed.connect(_fit)


func _process(delta: float) -> void:
	if not visible or _finished:
		return
	_time += delta
	_update_look(delta)
	if _taken >= 0:
		if _time >= picked_time:
			_finish()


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
	elif push.x != 0 and _taken < 0 and _time >= arm_delay:
		_cursor = clampi(_cursor + push.x, 0, _offers.size() - 1)


## Shows [param offers], with the cursor on the first.
func open(offers: Array[WeekCard]) -> void:
	_offers = offers
	_cursor = 0
	_taken = -1
	_time = 0.0
	_finished = false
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


## A card's rect on screen, and the whole sheet's (for tests).
func card_rect(i: int) -> Rect2:
	return _buttons[i].get_global_rect()


func sheet_rect() -> Rect2:
	return _sheet.get_global_rect()


## True anywhere while it shows, so no tap reaches an elf.
func blocks_touch(_point: Vector2) -> bool:
	return visible


## A press from any player: takes the card the cursor is on.
func press() -> void:
	if visible and _taken < 0:
		_take(_cursor)


func _on_tapped(i: int) -> void:
	if _taken < 0:
		_take(i)


func _take(i: int) -> void:
	if _time < arm_delay:
		return
	_cursor = i
	_taken = i
	_time = 0.0
	picked.emit(_offers[i])


func _finish() -> void:
	_finished = true
	visible = false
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
		button.set_edge(cursor_color if on else _edge_color(_offers[i]))
		# A trouble stays edged in red under the cursor's own edge.
		button.set_inner_edge(on and _offers[i].kind == WeekCard.Kind.TROUBLE, trouble_color)


func _edge_color(card: WeekCard) -> Color:
	return trouble_color if card.kind == WeekCard.Kind.TROUBLE else outline_color


## Scales the sheet to the screen and centres it.
func _fit() -> void:
	var screen := get_viewport().get_visible_rect()
	var count := maxi(_offers.size(), 1)
	_sheet.size = Vector2(card_size.x * count + card_gap * (count - 1), TITLE_HEIGHT + card_size.y)
	_title.size.x = _sheet.size.x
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
	_title = Label.new()
	_title.name = "Title"
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", title_font_size)
	_title.add_theme_color_override("font_color", title_color)
	_title.add_theme_color_override("font_outline_color", outline_color)
	_title.add_theme_constant_override("outline_size", 16)
	_sheet.add_child(_title)


func _make_card(card: WeekCard) -> PaperCard:
	var button := PaperCard.new()
	button.name = "Card_%s" % card.id
	button.fill(card_size, card.picture_now(), card.title, card.text)
	if card.cash > 0:
		button.set_money("+$%d now" % card.cash, cash_color)
	return button
