class_name Evening
extends Node
## What happens between a passed day and the next one: which screen is up, and starting
## the next day.
##
## The results (DayResults) come first. Their "Next" brings the evening's two cards
## (CardPick, from CardDeck.offers()), and picking one puts it on the run
## (CardDeck.pick()). Then comes the shop (EveningShop, from Shop.offers()), which also says
## what tomorrow brings, and its Start button starts the next day: the boxes left standing
## are saved (group "box_keepers"), RunState moves on and the board reloads. After the last
## day or a lost one there's nothing here: the results' own button starts a new run.
##
## An evening with no cards goes straight to the next day. skip() is for the debug skip.

## The next day starts, just before the board reloads.
signal next_day

## The board's run and its results screen.
@export var run: Run
@export var results: DayResults
## Off in tests: the next day only emits next_day.
@export var reload_on_next_day := true

var _cards: CardPick
var _shop: EveningShop
var _done := false


func _ready() -> void:
	_cards = CardPick.new()
	_cards.name = "CardPick"
	_cards.picked.connect(_on_picked)
	_cards.finished.connect(_open_shop)
	add_child(_cards)
	_shop = EveningShop.new()
	_shop.name = "EveningShop"
	_shop.started.connect(_start_next_day)
	add_child(_shop)
	if results:
		results.next_pressed.connect(_on_results_done)


## The evening's cards (for tests).
func card_pick() -> CardPick:
	return _cards


## The evening's shop (for tests).
func shop() -> EveningShop:
	return _shop


## Whether one of the evening's own screens is up, after the results.
func is_showing() -> bool:
	return _cards.is_showing() or _shop.is_showing()


## Goes on from the screen that's up: takes the card under the cursor, or leaves the shop
## without buying. It's as deaf at first as to any other press.
func skip() -> void:
	if _cards.is_showing():
		_cards.press()
	elif _shop.is_showing():
		_shop.start()


func _on_results_done() -> void:
	var offers := CardDeck.offers(RunState.day_index)
	if offers.is_empty():
		_start_next_day()
	else:
		_cards.open(offers)


func _on_picked(card: WeekCard) -> void:
	CardDeck.pick(card.id)


## After the card, which decides what's sold and what tomorrow brings.
func _open_shop() -> void:
	var plan := run.plan if run else null
	var next := RunState.day_index + 1
	var next_name := plan.days[next].day_name if plan and next < plan.days.size() else ""
	_shop.open(Shop.offers(), run.tomorrows_favourite() if run else null, next_name)


func _start_next_day() -> void:
	if _done:
		return
	_done = true
	# Now, not as the day ended: elves can still move things behind these screens.
	get_tree().call_group(&"box_keepers", &"save_boxes")
	# For an evening whose cards were never picked from.
	CardDeck.auto_pick()
	RunState.advance()
	next_day.emit()
	if reload_on_next_day:
		get_tree().reload_current_scene()
