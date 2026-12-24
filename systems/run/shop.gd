class_name Shop
extends RefCounted
## What the evening's shop sells, and buying it. No screen: that's EveningShop. Static
## only: never instanced.
##
## Evenings count like RunState.day_index. The offers come from the run's seed, the day
## and what the run owns, with a generator of their own, so no other roll moves.

## Every upgrade there is, in the order they're drawn from.
const UPGRADES: Array[StringName] = [&"extra_heart", &"sharp_axe", &"good_bait", &"tape_gun",
		&"scarecrow", &"rich_soil", &"soft_slippers"]
const UPGRADE_PATH := "res://data/upgrades/%s.tres"
## How many an evening offers, while there are that many left.
const OFFERED := 2


## What tonight's shop offers: OFFERED upgrades the run doesn't own that do something in
## its place, fewer if fewer are left. Empty on Friday, and with no run going. Ask once,
## after the evening's card is picked, and keep the answer: buying one changes it.
static func offers() -> Array[Upgrade]:
	var offered: Array[Upgrade] = []
	if not RunState.running or RunState.day_index >= CardDeck.EVENINGS:
		return offered
	var left: Array[Upgrade] = []
	for id in UPGRADES:
		var each := upgrade(id)
		if id not in RunState.upgrades and each.place in [&"", RunState.place()]:
			left.append(each)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, "shop", RunState.day_index])
	while offered.size() < OFFERED and not left.is_empty():
		offered.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	return offered


## The upgrade called [param id].
static func upgrade(id: StringName) -> Upgrade:
	return load(UPGRADE_PATH % id) as Upgrade


static func owns(id: StringName) -> bool:
	return id in RunState.upgrades


static func can_afford(wanted: Upgrade) -> bool:
	return RunState.run_total >= wanted.price


## Buys [param wanted] with the run's money, for the rest of the run. Returns false, and
## does nothing, if it's owned already or costs more than there is.
static func buy(wanted: Upgrade) -> bool:
	if owns(wanted.id) or not can_afford(wanted):
		return false
	RunState.run_total -= wanted.price
	RunState.upgrades.append(wanted.id)
	return true
