class_name DayDemand
extends RefCounted
## What a day's customers want: the single items that are open, the favourite, the day's
## recipe, and the bag its single items are dealt from (CustomerSpawner.set_orders()).
## It comes from which day it is (counted like RunState.day_index, from 0) and the run's
## place on it (RunState.place_on()). Static only: never instanced. Every pick has a
## generator of its own, seeded from the run's or the day's seed, so no other roll moves.
##
## Two items are open all week, and a place brings one more, and a recipe. Monday's
## favourite is the fishbowl, Wednesday's and Thursday's are the two that are always open,
## in an order picked by the run's seed, and the other days' is the place's item: so
## it's never the same two days running.
##
## The run's cards for new orders (RunState.cards) count from the morning after they're
## picked: the three-part order takes over as the recipe on some days (recipe()), and some
## of each day's favourites become a "Surprise me!" (bag()).

const ITEM_PATH := "res://data/items/%s.tres"
## Open all week. The first is Monday's favourite.
const ALWAYS_OPEN: Array[StringName] = [&"fishbowl", &"firewood"]
## The recipe of the days that don't want the place's.
const USUAL_RECIPE := &"fish_stump"
## The cards that change the orders.
const THREE_PART_CARD := &"three_part"
const SURPRISE_CARD := &"surprise"
## Each place's three-part order.
const THREE_PARTS: Dictionary[StringName, StringName] = {
	&"beetle_rocks": &"mushroom_pond",
	&"firefly_glade": &"moonlit_pond",
}
## What a "Surprise me!" customer wants.
const SURPRISE := &"surprise"
## How many of a day's orders for the favourite become surprises.
const SURPRISES := 2

## The favourite's share of the single items, rounded up.
const FAVOURITE_SHARE := 0.6
## Keeps a share that comes out a hair off a whole number on it.
const ROUNDING := 0.0001


## The single items customers order on day [param index].
static func open_items(index: int) -> Array[DeliveryItem]:
	var items: Array[DeliveryItem] = []
	for id in ALWAYS_OPEN:
		items.append(_item(id))
	var place := _place(index)
	if place:
		items.append(place.item)
	return items


## The single item most customers want on day [param index], or null before day 0. With no
## place picked yet it's the fishbowl on a place's day.
static func favourite(index: int) -> DeliveryItem:
	if index < 0:
		return null
	match index:
		0:
			return _item(ALWAYS_OPEN[0])
		2, 3:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([RunState.run_seed, "favourites"])
			var first := rng.randi_range(0, 1)
			return _item(ALWAYS_OPEN[first if index == 2 else 1 - first])
	var place := _place(index)
	return place.item if place else _item(ALWAYS_OPEN[0])


## The recipe wanted on day [param index], by the gold customer too, or null before day 0.
## In the middle of the week it's the three-part order only on the day after its card was
## picked.
static func recipe(index: int) -> DeliveryItem:
	if index < 0:
		return null
	var three := three_part(index)
	if three and (index == 4 or index in [2, 3] and not _has_card(THREE_PART_CARD, index - 1)):
		return three
	var place := _place(index)
	return _item(USUAL_RECIPE) if place == null or index in [0, 2, 3] else place.recipe


## The three-part order the run has on day [param index]: its place's, from the morning
## after the card was picked. Null for none.
static func three_part(index: int) -> DeliveryItem:
	var place := RunState.place_on(index)
	return _item(THREE_PARTS[place]) if place in THREE_PARTS and _has_card(THREE_PART_CARD, index) else null


## Whether [param item] is a place's three-part order.
static func is_three_part(item: DeliveryItem) -> bool:
	return item != null and THREE_PARTS.values().has(item.id)


## [param size] single items in the order they're dealt, shuffled by [param day_seed],
## with a [param favourite] among the first [param first_wave]. The favourite has its
## share, and the rest is split evenly between [param others]: which of them has the odd
## one is up to the seed. Each of them has at least one, if need be out of the
## favourite's share, unless there are too few for that. Empty with no favourite.
##
## If the run has the card today, SURPRISES of the favourites are "Surprise me!" instead:
## none in the first wave, and never the last favourite. The rest of the bag is the same.
static func bag(favourite: DeliveryItem, others: Array[DeliveryItem], size: int, first_wave: int,
		day_seed: int) -> Array[DeliveryItem]:
	var dealt: Array[DeliveryItem] = []
	if favourite == null or size <= 0:
		return dealt
	var favourites := size
	if not others.is_empty():
		favourites = maxi(mini(ceili(size * FAVOURITE_SHARE - ROUNDING), size - others.size()), 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([day_seed, "others"])
	var turns := others.duplicate()
	_shuffle(turns, rng)
	for i in size:
		dealt.append(favourite if i < favourites else turns[(i - favourites) % turns.size()])
	rng.seed = hash([day_seed, "bag"])
	_shuffle(dealt, rng)
	var first := mini(first_wave, size)
	if first > 0 and dealt.find(favourite) >= first:
		# Swapped in, so the shares stay as they are.
		var places := range(first, size).filter(func(i: int) -> bool: return dealt[i] == favourite)
		_swap(dealt, rng.randi_range(0, first - 1), places[rng.randi_range(0, places.size() - 1)])
	if _has_card(SURPRISE_CARD, RunState.day_index):
		_add_surprises(dealt, favourite, first, day_seed)
	return dealt


## Turns SURPRISES of the [param favourite]s in [param dealt] after its first
## [param first] into surprises, picked by [param day_seed].
static func _add_surprises(dealt: Array[DeliveryItem], favourite: DeliveryItem, first: int, day_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([day_seed, "surprises"])
	var places := range(first, dealt.size()).filter(func(i: int) -> bool: return dealt[i] == favourite)
	for i in mini(SURPRISES, mini(places.size(), dealt.count(favourite) - 1)):
		dealt[places.pop_at(rng.randi_range(0, places.size() - 1))] = _item(SURPRISE)


static func _item(id: StringName) -> DeliveryItem:
	return load(ITEM_PATH % id) as DeliveryItem


## Whether the run's card [param id] counts on day [param index], as RunState.place_on()
## has it: only from the evenings before it, and never with no run going.
static func _has_card(id: StringName, index: int) -> bool:
	return RunState.running and id in RunState.cards.slice(0, maxi(index, 0))


## The card of the run's place on day [param index], or null for none.
static func _place(index: int) -> WeekCard:
	var id := RunState.place_on(index)
	return CardDeck.card(id) if id != &"" else null


static func _shuffle(list: Array[DeliveryItem], rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		_swap(list, i, rng.randi_range(0, i))


static func _swap(list: Array[DeliveryItem], a: int, b: int) -> void:
	var item := list[a]
	list[a] = list[b]
	list[b] = item
