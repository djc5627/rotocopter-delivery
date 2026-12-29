class_name Shop
extends RefCounted
## What the evening's shop sells, and buying it. No screen: that's EveningShop. Static
## only: never instanced.
##
## Evenings count like RunState.day_index. The offers come from the run's seed, the day
## and what the run owns, with a generator of their own, so no other roll moves.

## What Monday's evening always offers: one or the other to work by itself.
const FIRST_PAIR: Array[StringName] = [&"patient_net", &"busy_saw"]
## Every upgrade there is, in the order they're drawn from.
const UPGRADES: Array[StringName] = [&"patient_net", &"busy_saw", &"extra_heart", &"sharp_axe", &"good_bait", &"tape_gun",
		&"scarecrow", &"rich_soil", &"soft_slippers"]
const UPGRADE_PATH := "res://data/upgrades/%s.tres"
## How many an evening offers, while there are that many left.
const OFFERED := 2
## What each of them costs, in dollars, on Monday's to Thursday's evening. The week earns more
## as it goes, so these climb with it: about one upgrade an evening.
const PRICES: Array[int] = [80, 150, 220, 280]


## What tonight's shop offers: FIRST_PAIR on Monday, and after that OFFERED upgrades the run doesn't own that do something in
## its place, fewer if fewer are left. What last evening's shop offered and wasn't bought
## (RunState.passed_over) only comes back if there's nothing else. Empty on Friday, and with no run going. Ask once,
## after the evening's card is picked, and keep the answer: buying one changes it.
static func offers() -> Array[Upgrade]:
	var offered: Array[Upgrade] = []
	if not RunState.running or RunState.day_index >= CardDeck.EVENINGS:
		return offered
	if RunState.day_index == 0:
		for id in FIRST_PAIR:
			if not owns(id):
				offered.append(upgrade(id))
		return offered
	var left: Array[Upgrade] = []
	var passed: Array[Upgrade] = []
	for id in UPGRADES:
		var each := upgrade(id)
		if id not in RunState.upgrades and each.place in [&"", RunState.place()]:
			(passed if id in RunState.passed_over else left).append(each)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, "shop", RunState.day_index])
	for pool: Array[Upgrade] in [left, passed]:
		while offered.size() < OFFERED and not pool.is_empty():
			offered.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return offered


## The evening's shop is over: remembers which of [param offered] weren't bought.
static func close(offered: Array[Upgrade]) -> void:
	RunState.passed_over.clear()
	for each in offered:
		if not owns(each.id):
			RunState.passed_over.append(each.id)


## The upgrade called [param id].
static func upgrade(id: StringName) -> Upgrade:
	return load(UPGRADE_PATH % id) as Upgrade


static func owns(id: StringName) -> bool:
	return id in RunState.upgrades


## What each of tonight's upgrades costs, in dollars.
static func price() -> int:
	return PRICES[clampi(RunState.day_index, 0, PRICES.size() - 1)]


## Whether there's money for one of tonight's.
static func can_afford() -> bool:
	return RunState.run_total >= price()


## Buys [param wanted] with the run's money, for the rest of the run. Returns false, and
## does nothing, if it's owned already or tonight's price is more than there is.
static func buy(wanted: Upgrade) -> bool:
	if owns(wanted.id) or not can_afford():
		return false
	RunState.run_total -= price()
	RunState.upgrades.append(wanted.id)
	return true
