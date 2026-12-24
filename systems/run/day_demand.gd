class_name DayDemand
extends RefCounted
## What a day's customers want, worked out from its favourite item
## (RunState.favourite()): the day's recipe, the second and the quiet item, and the
## bag its single items are dealt from (CustomerSpawner.set_orders()).
## Static only: never instanced. Every pick has a generator of its own, seeded from the
## day's seed, so no other roll moves.

## The favourite's share of the single items, rounded up.
const FAVOURITE_SHARE := 0.6
## The quiet item's share, rounded down. The second item gets the rest.
const QUIET_SHARE := 0.1
## Keeps a share that comes out a hair off a whole number on it.
const ROUNDING := 0.0001


## The day's recipe: the RecipeBook's first with [param favourite] in it, or null if
## there's none.
static func recipe(favourite: DeliveryItem) -> DeliveryItem:
	if favourite == null:
		return null
	for each in RecipeBook.book().recipes:
		if _has(each.ingredients, favourite):
			return each
	return null


## The day's second item: what else goes in its recipe, if customers order that on its
## own (it's in [param items]), else one of the others, by [param day_seed]. Null if
## [param favourite] is all there is.
static func second_item(favourite: DeliveryItem, items: Array[DeliveryItem], day_seed: int) -> DeliveryItem:
	var others := _without(items, [favourite])
	if others.is_empty():
		return null
	var made := recipe(favourite)
	if made:
		for each in others:
			if _has(made.ingredients, each):
				return each
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([day_seed, "second"])
	return others[rng.randi_range(0, others.size() - 1)]


## The day's quiet item: the one of [param items] that's neither [param favourite] nor
## [param second] (the first of them, if there are more). Null if there's none.
static func quiet_item(favourite: DeliveryItem, second: DeliveryItem, items: Array[DeliveryItem]) -> DeliveryItem:
	var others := _without(items, [favourite, second])
	return others[0] if not others.is_empty() else null


## [param size] single items in the order they're dealt: exactly each one's share,
## shuffled by [param day_seed], with a [param favourite] among the first
## [param first_wave]. A null [param quiet] leaves its share to [param second], and a
## null [param second] to the favourite. Empty with no favourite.
static func bag(favourite: DeliveryItem, second: DeliveryItem, quiet: DeliveryItem, size: int,
		first_wave: int, day_seed: int) -> Array[DeliveryItem]:
	var dealt: Array[DeliveryItem] = []
	if favourite == null or size <= 0:
		return dealt
	var favourites := ceili(size * FAVOURITE_SHARE - ROUNDING) if second else size
	var quiets := floori(size * QUIET_SHARE + ROUNDING) if quiet else 0
	for i in size:
		if i < favourites:
			dealt.append(favourite)
		elif i < size - quiets:
			dealt.append(second)
		else:
			dealt.append(quiet)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([day_seed, "bag"])
	for i in range(size - 1, 0, -1):
		_swap(dealt, i, rng.randi_range(0, i))
	var first := mini(first_wave, size)
	if first > 0 and dealt.find(favourite) >= first:
		# Swapped in, so the shares stay as they are.
		var places := range(first, size).filter(func(i: int) -> bool: return dealt[i] == favourite)
		_swap(dealt, rng.randi_range(0, first - 1), places[rng.randi_range(0, places.size() - 1)])
	return dealt


static func _swap(list: Array[DeliveryItem], a: int, b: int) -> void:
	var item := list[a]
	list[a] = list[b]
	list[b] = item


static func _has(list: Array[DeliveryItem], item: DeliveryItem) -> bool:
	return list.any(func(each: DeliveryItem) -> bool: return DeliveryRules.same_item(each, item))


## [param items] without any of [param left_out].
static func _without(items: Array[DeliveryItem], left_out: Array[DeliveryItem]) -> Array[DeliveryItem]:
	return items.filter(func(each: DeliveryItem) -> bool: return not _has(left_out, each))
