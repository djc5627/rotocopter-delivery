class_name RunBoosts
extends Node
## Gives the team what the run's copter parts do (RunState.parts, CopterPart.boost):
## every elf walks faster, carries faster or throws further, and the day is longer
## (Day.day_length, from the moment the horn is won). A part won in a version
## (RunState.versions) does none of that: it gives every elf what that version does instead
## (Elf.stack_size, runs_light, can_lob, winds_up). The upgrades it bought (Shop,
## RunState.upgrades) change the elves' hearts and the things on the board (CHANGES), or turn
## one of them on (SWITCHES).
##
## Set once the whole board is ready, again whenever a part is won
## (part_won, of PartOffers and PartCrates alike), and on any elf or Day that joins later. Each value is worked
## out from the elf's or the day's own, remembered on it before its first boost, so
## boosts never pile up. Between those times the values are left alone. A day that's
## over stays as long as it was.

## The meta that holds an elf's own values, as its scene has them, or a Day's own
## length, as Run set it.
const OWN_VALUES := &"own_values"
## The versions (PartVersion ids) that turn something on for every elf, and what.
const ABILITIES: Dictionary[StringName, StringName] = {
	&"light": &"runs_light",
	&"lob": &"can_lob",
	&"wind": &"winds_up",
}
## The version that lets every elf carry six_stack_size.
const CARRY_SIX := &"six"
## The upgrade that gives every elf Upgrade.amount more hearts.
const EXTRA_HEART := &"extra_heart"
## What the other upgrades multiply by their Upgrade.amount: the group, and its nodes'
## numbers. A ThiefSpawner's go through set_delays(), so the countdown knows.
const CHANGES: Dictionary[StringName, Array] = {
	&"sharp_axe": [[&"choppable_trees", &"hits_per_log"], [&"old_trees", &"hits"]],
	&"good_bait": [[&"fishing_spots", &"haul_time"], [&"fishing_spots", &"fish_time"]],
	&"tape_gun": [[&"item_slots", &"seal_time"]],
	&"scarecrow": [[&"thief_spawners", &"first_delay"], [&"thief_spawners", &"interval"]],
	# Only the spore rocks grow back.
	&"rich_soil": [[&"item_bins", &"regrow_time"]],
	&"soft_slippers": [[&"fireflies", &"dart_time"]],
}
## What the rest turn on: the group, and what's set to true on its nodes.
const SWITCHES: Dictionary[StringName, Array] = {
	&"patient_net": [&"fishing_spots", &"fills_itself"],
	&"busy_saw": [&"tree_saws", &"active"],
}

## Says when a part is won, besides everything in group "part_offers" that does, whenever it
## joins.
@export var offers: PartOffers
## The day the horn makes longer. Empty: the one in group "days", whenever it joins.
@export var day: Day
## Elf.stack_size with the version CARRY_SIX.
@export_range(1, 6) var six_stack_size := 6

## The group "players" when it was last looked at, to notice who's new.
var _in_play: Array[Node] = []


func _ready() -> void:
	# After the whole board is ready: Run may start a new run, which has no parts, and
	# sets the day's own length.
	apply.call_deferred()


func _physics_process(_delta: float) -> void:
	_find_nodes()
	var players := get_tree().get_nodes_in_group(&"players")
	for node in players:
		if node is Elf and not _in_play.has(node):
			_boost_elf(node as Elf)
	_in_play = players


## Sets every elf's values and the day's length from the parts the run has now, and what
## its upgrades change. Doing it again changes nothing.
func apply() -> void:
	if not is_inside_tree():
		return
	_find_nodes()
	_in_play = get_tree().get_nodes_in_group(&"players")
	for node in _in_play:
		if node is Elf:
			_boost_elf(node as Elf)
	_boost_day()
	_apply_upgrades()


## Listens to everything new that says a part is won, and finds the day if it isn't set or is
## gone.
func _find_nodes() -> void:
	if is_instance_valid(offers):
		_listen_to(offers)
	for node in get_tree().get_nodes_in_group(&"part_offers"):
		_listen_to(node)
	if not is_instance_valid(day):
		day = get_tree().get_first_node_in_group(&"days") as Day
		_boost_day()


func _listen_to(node: Node) -> void:
	if node.has_signal(&"part_won") and not node.is_connected(&"part_won", _on_part_won):
		node.connect(&"part_won", _on_part_won)


func _boost_elf(elf: Elf) -> void:
	if not elf.has_meta(OWN_VALUES):
		elf.set_meta(OWN_VALUES, {
			"walk": elf.walk_speed,
			"carry": elf.carry_speed_scale,
			"throw": elf.free_throw_distance,
			"hearts": elf.hearts().max_hearts,
			"stack": elf.stack_size,
		})
	var own: Dictionary = elf.get_meta(OWN_VALUES)
	var walk: float = own["walk"]
	var carry: float = own["carry"]
	var throw: float = own["throw"]
	for part in _parts_won():
		match part.boost:
			CopterPart.Boost.WALK:
				walk *= _amount(part)
			CopterPart.Boost.CARRY:
				carry = maxf(carry, _amount(part))
			CopterPart.Boost.THROW:
				throw += _amount(part)
	elf.walk_speed = walk
	elf.carry_speed_scale = carry
	elf.free_throw_distance = throw
	elf.stack_size = six_stack_size if RunState.has_version(CARRY_SIX) else own["stack"]
	for version in ABILITIES:
		elf.set(ABILITIES[version], RunState.has_version(version))
	var hearts: int = own["hearts"]
	if Shop.owns(EXTRA_HEART):
		hearts += roundi(Shop.upgrade(EXTRA_HEART).amount)
	if hearts != elf.hearts().max_hearts:
		elf.hearts().set_max_hearts(hearts)


func _boost_day() -> void:
	# Over: a horn won in its very last frame counts from tomorrow.
	if not is_instance_valid(day) or day.state == Day.State.OVER:
		return
	if not day.has_meta(OWN_VALUES):
		day.set_meta(OWN_VALUES, day.day_length)
	var length: float = day.get_meta(OWN_VALUES)
	for part in _parts_won():
		if part.boost == CopterPart.Boost.TIME:
			length += _amount(part)
	day.day_length = length


## Changes what the run's upgrades change on the board, from each node's own number, which
## it remembers.
func _apply_upgrades() -> void:
	for id in CHANGES:
		if not Shop.owns(id):
			continue
		var amount := Shop.upgrade(id).amount
		for change: Array in CHANGES[id]:
			for node in get_tree().get_nodes_in_group(change[0]):
				_multiply(node, change[1], amount)
	for id in SWITCHES:
		if Shop.owns(id):
			for node in get_tree().get_nodes_in_group(SWITCHES[id][0]):
				node.set(SWITCHES[id][1], true)


## Sets [param node]'s number [param property] to its own times [param amount]. A whole
## number stays one, 1 or more.
func _multiply(node: Node, property: StringName, amount: float) -> void:
	var meta := StringName("own_%s" % property)
	if not node.has_meta(meta):
		node.set_meta(meta, node.get(property))
	var own: Variant = node.get_meta(meta)
	var now: Variant = maxi(roundi(own * amount), 1) if own is int else own * amount
	if node.get(property) == now:
		return
	node.set(property, now)
	var raiders := node as ThiefSpawner
	if raiders:
		raiders.set_delays(raiders.first_delay, raiders.interval)


## The parts the run has, fine or scrap, that help the old way: not those it won in a version.
func _parts_won() -> Array[CopterPart]:
	var won: Array[CopterPart] = []
	for part in CopterBook.book().parts:
		if RunState.part_level(part.id) != RunState.PART_NONE and not RunState.versions.has(part.id):
			won.append(part)
	return won


## How much [param part] helps, as good as the run has it.
func _amount(part: CopterPart) -> float:
	return part.fine_amount if RunState.part_level(part.id) == RunState.PART_FINE else part.scrap_amount


## What part_won brings along isn't the same for all who send it, and RunState knows it all.
func _on_part_won(_part: Variant, _more: Variant) -> void:
	apply()
