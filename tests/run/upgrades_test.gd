extends GameTest
## What each upgrade from the evening's shop changes (RunBoosts, data/upgrades/), on the
## real board in the place it works in: only its own numbers, from the board's own, never
## piled up, and the same again on a new board. An elf has all its extra hearts as the day
## starts, and the raider's longer waits hold after Run has set the day's. Every board has
## an old tree, for the sharp axe, and slots, for the tape gun.

const SEED := 77
## Each upgrade's group and numbers, and what they become. (Two groups: see _factor().)
const CHANGES := {
	&"sharp_axe": [&"choppable_trees", [&"hits_per_log"], 2.0 / 3.0],
	&"good_bait": [&"fishing_spots", [&"haul_time", &"fish_time"], 0.5],
	&"scarecrow": [&"thief_spawners", [&"first_delay", &"interval"], 2.0],
	&"rich_soil": [&"item_bins", [&"regrow_time"], 0.5],
	&"soft_slippers": [&"fireflies", [&"dart_time"], 0.5],
}
## Each upgrade that turns something on: its group, and what's on.
const SWITCHES := {
	&"patient_net": [&"fishing_spots", &"fills_itself"],
	&"busy_saw": [&"tree_saws", &"active"],
}

var level: Node


func run() -> void:
	RunState.reset()
	for place in CardDeck.PLACES:
		RunState.forced_place = place
		await _load([])
		var plain := _numbers()
		check("setup: %s has one old tree" % place, get_nodes_in_group(&"old_trees").size() == 1
				and plain.has("old_trees 0 hits"))
		check("setup: %s's net and saw do nothing by themselves" % place, plain.get("fishing_spots 0 fills_itself") == 0.0
				and plain.get("tree_saws 0 active") == 0.0, str(plain))
		for id in Shop.UPGRADES:
			if Shop.upgrade(id).place in [&"", place]:
				await _test_upgrade(id, plain)
		await _test_all(plain)
	await _test_hearts()
	await _test_raider()
	level.free()
	RunState.forced_jobs = []
	RunState.reset()


func _test_upgrade(id: StringName, plain: Dictionary[String, float]) -> void:
	await _load([id])
	var now := _numbers()
	var wrong: Array[String] = []
	for key in plain:
		var wanted := 1.0 if _switched_by(id, key) else plain[key] * _factor(id, key)
		if key.ends_with("hits") or key.ends_with("hits_per_log"):
			# A whole number of whacks.
			wanted = roundf(wanted)
		if not is_equal_approx(now[key], wanted):
			wrong.append("%s: %.2f, wanted %.2f" % [key, now[key], wanted])
	check("%s in %s changes its own numbers only" % [id, RunState.forced_place], wrong.is_empty()
			and now.size() == plain.size(), str(wrong.slice(0, 4)))
	check("%s changes something" % id, now != plain or id == &"extra_heart")
	for i in 2:
		(level.find_children("*", "RunBoosts", true, false)[0] as RunBoosts).apply()
	check("%s never piles up" % id, _numbers() == now)


func _test_all(plain: Dictionary[String, float]) -> void:
	await _load(Shop.UPGRADES)
	var first := _numbers()
	await _load(Shop.UPGRADES)
	check("%s: all of them, the same on the next board" % RunState.forced_place, _numbers() == first and first != plain)


func _test_hearts() -> void:
	await _load([])
	var own := _elf().hearts().max_hearts
	await _load([&"extra_heart"])
	check("an extra heart, and it's full", _elf().hearts().max_hearts == own + 1
			and _elf().hearts().count() == own + 1, "%d of %d" % [_elf().hearts().count(), _elf().hearts().max_hearts])
	_elf().hearts().hit(1, Vector3.RIGHT)
	(level.find_children("*", "RunBoosts", true, false)[0] as RunBoosts).apply()
	check("a part won later doesn't heal", _elf().hearts().count() == own)


func _test_raider() -> void:
	RunState.forced_place = &"beetle_rocks"
	await _load([&"scarecrow"])
	var spawner := level.find_children("*", "ThiefSpawner", true, false)[0] as ThiefSpawner
	var today := RunState.day_plan((level.get_node(^"Run") as Run).plan)
	check("the raider's wait is twice the day's own", spawner.first_delay == today.thief_first_delay * 2.0
			and spawner.interval == today.thief_interval * 2.0 and spawner._wait > today.thief_first_delay,
			"%.1f s, %.1f s left" % [spawner.first_delay, spawner._wait])


## Whether the upgrade [param id] turns on what [param key] stands for.
func _switched_by(id: StringName, key: String) -> bool:
	return id in SWITCHES and key.begins_with(SWITCHES[id][0]) and key.ends_with(SWITCHES[id][1])


## What the number [param key] is multiplied by with the upgrade [param id].
func _factor(id: StringName, key: String) -> float:
	if id == &"tape_gun":
		return 0.5 if key.begins_with("item_slots") else 1.0
	if id == &"sharp_axe" and key.begins_with("old_trees"):
		return CHANGES[id][2]
	if id not in CHANGES:
		return 1.0
	var change: Array = CHANGES[id]
	return change[2] if key.begins_with(change[0]) else 1.0


## Every number an upgrade could change, by group, place in it and name.
func _numbers() -> Dictionary[String, float]:
	var found: Dictionary[String, float] = {}
	var groups := {&"item_slots": [&"seal_time"],
			&"old_trees": [&"hits"]}
	for id: StringName in CHANGES:
		groups[CHANGES[id][0]] = CHANGES[id][1]
	for group: StringName in groups:
		var nodes := get_nodes_in_group(group)
		for i in nodes.size():
			for property: StringName in groups[group]:
				found["%s %d %s" % [group, i, property]] = nodes[i].get(property)
	for id: StringName in SWITCHES:
		for node in get_nodes_in_group(SWITCHES[id][0]):
			found["%s 0 %s" % SWITCHES[id]] = float(node.get(SWITCHES[id][1]))
	return found


func _elf() -> Elf:
	return get_nodes_in_group(&"players")[0] as Elf


## A new board on Tuesday, in a run that owns [param owned].
func _load(owned: Array[StringName]) -> void:
	if is_instance_valid(level):
		level.free()
	RunState.start_new_run(SEED)
	RunState.day_index = 1
	RunState.upgrades.assign(owned)
	RunState.forced_jobs = [SideJob.GUARD, SideJob.OLD_TREE]
	level = load_level()
	await wait_frames(3)
