class_name RunBoosts
extends Node
## Gives the team what the run's copter parts do: every elf gets what the versions it won
## do (RunState.versions; Elf.stack_size, runs_light, can_lob, winds_up,
## packs_anywhere), and with ROLLS_HOME a RollHome of its own rolls what lies about to its bin.
## Scrap parts do nothing. The upgrades it bought (Shop,
## RunState.upgrades) change the elves' hearts and the things on the board (CHANGES), or turn
## one of them on (SWITCHES).
##
## Set once the whole board is ready, again whenever a part is won
## (part_won, of PartCrates), and on any elf that joins later. Each value is worked
## out from the elf's own, remembered on it before its first boost, so
## boosts never pile up. Between those times the values are left alone.

## The meta that holds an elf's own values, as its scene has them.
const OWN_VALUES := &"own_values"
## The versions (PartVersion ids) that turn something on for every elf, and what.
const ABILITIES: Dictionary[StringName, StringName] = {
	&"light": &"runs_light",
	&"lob": &"can_lob",
	&"wind": &"winds_up",
	&"pack": &"packs_anywhere",
}
## The version that lets every elf carry six_stack_size.
const CARRY_SIX := &"six"
## The version that has a RollHome at work.
const ROLLS_HOME := &"roll"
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

## Elf.stack_size with the version CARRY_SIX.
@export_range(1, 6) var six_stack_size := 6

## The group "players" when it was last looked at, to notice who's new.
var _in_play: Array[Node] = []
## What rolls things home, while the run has the version for it.
var _roll_home: RollHome


func _ready() -> void:
	# After the whole board is ready: Run may start a new run, which has no versions.
	apply.call_deferred()


func _physics_process(_delta: float) -> void:
	_find_offers()
	var players := get_tree().get_nodes_in_group(&"players")
	for node in players:
		if node is Elf and not _in_play.has(node):
			_boost_elf(node as Elf)
	_in_play = players


## Sets every elf's values from the parts the run has now, and what
## its upgrades change. Doing it again changes nothing.
func apply() -> void:
	if not is_inside_tree():
		return
	_find_offers()
	_in_play = get_tree().get_nodes_in_group(&"players")
	for node in _in_play:
		if node is Elf:
			_boost_elf(node as Elf)
	_set_roll_home(RunState.has_version(ROLLS_HOME))
	_apply_upgrades()


## Has the one RollHome there, or none.
func _set_roll_home(wanted: bool) -> void:
	if wanted and _roll_home == null:
		_roll_home = RollHome.new()
		_roll_home.name = "RollHome"
		add_child(_roll_home)
	elif not wanted and _roll_home:
		_roll_home.queue_free()
		_roll_home = null


## Listens to everything new that says a part is won.
func _find_offers() -> void:
	for node in get_tree().get_nodes_in_group(&"crate_droppers"):
		_listen_to(node)


func _listen_to(node: Node) -> void:
	if node.has_signal(&"part_won") and not node.is_connected(&"part_won", _on_part_won):
		node.connect(&"part_won", _on_part_won)


func _boost_elf(elf: Elf) -> void:
	if not elf.has_meta(OWN_VALUES):
		elf.set_meta(OWN_VALUES, {
			"hearts": elf.hearts().max_hearts,
			"stack": elf.stack_size,
		})
	var own: Dictionary = elf.get_meta(OWN_VALUES)
	elf.stack_size = six_stack_size if RunState.has_version(CARRY_SIX) else own["stack"]
	for version in ABILITIES:
		elf.set(ABILITIES[version], RunState.has_version(version))
	var hearts: int = own["hearts"]
	if Shop.owns(EXTRA_HEART):
		hearts += roundi(Shop.upgrade(EXTRA_HEART).amount)
	if hearts != elf.hearts().max_hearts:
		elf.hearts().set_max_hearts(hearts)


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


## RunState knows it all.
func _on_part_won(_part: CopterPart, _version: PartVersion) -> void:
	apply()
