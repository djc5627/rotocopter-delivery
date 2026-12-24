class_name CardDeck
extends RefCounted
## The week's cards: which two each evening offers, and picking one for the run
## (RunState.cards). Static only: never instanced.
##
## Evenings count like RunState.day_index: 0 is Monday's. The first EVENINGS have cards,
## and RunState.cards holds one pick for each, in order. What's offered comes from the
## run's seed and the earlier picks only, with a generator of its own, so no other roll
## moves and an evening offers the same before and after its pick.

## The places. The first is Monday's first card, unless debug_place says otherwise.
const PLACES: Array[StringName] = [&"beetle_rocks", &"firefly_glade"]
## Tuesday offers fragile boxes and one of the other two, Wednesday the two left.
const FRAGILE := &"fragile"
const NEW_ORDERS: Array[StringName] = [&"three_part", &"surprise"]
## Friday's troubles. Thursday offers two.
const TROUBLES: Array[StringName] = [&"more_enemies", &"rush_hour", &"short_day"]
## How many evenings offer cards: Monday to Thursday.
const EVENINGS := 4

const CARD_PATH := "res://data/cards/%s.tres"

## For playtests: the place that's Monday's first card. Anything not in PLACES counts
## as not set. A new run keeps it (RunDebugSkip sets it).
static var debug_place: StringName = &""


## The two cards [param evening] offers this run, the one auto_pick() takes first.
## Empty after the last evening with cards, and on Wednesday before Tuesday's pick.
static func offers(evening: int) -> Array[WeekCard]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, "cards", evening])
	var ids: Array[StringName] = []
	match evening:
		0:
			ids.append(debug_place if debug_place in PLACES else PLACES[0])
			ids.append_array(PLACES.filter(func(id: StringName) -> bool: return id != ids[0]))
		1:
			ids.append(FRAGILE)
			ids.append(NEW_ORDERS[rng.randi_range(0, NEW_ORDERS.size() - 1)])
			ids = _two_of(ids, rng)
		2:
			if RunState.cards.size() > 1:
				ids.append(FRAGILE)
				ids.append_array(NEW_ORDERS)
				ids.erase(RunState.cards[1])
				ids = _two_of(ids, rng)
		3:
			ids = _two_of(TROUBLES, rng)
	var cards: Array[WeekCard] = []
	for id in ids:
		cards.append(card(id))
	return cards


## The card called [param id], or null if there's none.
static func card(id: StringName) -> WeekCard:
	var path := CARD_PATH % id
	return load(path) as WeekCard if ResourceLoader.exists(path) else null


## Picks [param id] as today's evening's card, and pays its cash. Does nothing if this
## evening has its pick already or doesn't offer that card.
static func pick(id: StringName) -> void:
	_fill(RunState.day_index)
	if RunState.cards.size() != RunState.day_index:
		return
	for each in offers(RunState.day_index):
		if each.id == id:
			_take(each)
			return


## Takes the first card for today's evening, and for any before it that has no pick yet.
## A pick already made stays.
static func auto_pick() -> void:
	_fill(RunState.day_index + 1)


## Takes the first card for each of the first [param evenings] that has no pick yet.
static func _fill(evenings: int) -> void:
	while RunState.cards.size() < mini(evenings, EVENINGS):
		_take(offers(RunState.cards.size())[0])


static func _take(taken: WeekCard) -> void:
	RunState.cards.append(taken.id)
	RunState.run_total += taken.cash


## Two of [param ids], picked and put in order by [param rng].
static func _two_of(ids: Array[StringName], rng: RandomNumberGenerator) -> Array[StringName]:
	var left := ids.duplicate()
	var two: Array[StringName] = []
	while two.size() < 2:
		two.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	return two
