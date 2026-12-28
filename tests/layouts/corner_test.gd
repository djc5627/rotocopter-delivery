extends GameTest
## What stands behind Wild's creek (BoardCorner), by the run's place. With none, as on
## Monday, brambles fill it: no pests, guard or spore patches come with it, an elf walking
## at either bridge or through the creek stays out, and an item thrown at it comes back.
## With beetle rocks the danger zone is there, with its beetles by day and the guard, and a
## beaten beetle drops nothing. A lost run's place is gone for the next one. The ground is
## drawn with the corner's own patch.

const PACKAGE := "res://entities/package/package.tscn"
const FISHBOWL := "res://data/items/fishbowl.tres"
## Beetles out each day once the rocks are open, Tuesday to Friday.
const BEETLES := [2, 3, 3, 4]
## Everything on the far side of this is the corner (x, z).
const CORNER_FROM := Vector2(4.4, -2.7)
## Where an elf walks at it from: over each bridge, and through the creek beside them.
const WAYS_IN := {
	"the side bridge": [Vector3(1.6, 0, -4.9), KEY_D],
	"the front bridge": [Vector3(6, 0, -0.2), KEY_W],
	"the creek at the side": [Vector3(1.6, 0, -8), KEY_D],
	"the creek at the front": [Vector3(8.6, 0, -0.2), KEY_W],
	"beside the end of the creek": [Vector3(12.8, 0, -0.6), KEY_W],
}
const THROWS := {
	"over the side bridge": [Vector3(1.9, 0, -4.9), Vector3.RIGHT],
	"over the front bridge": [Vector3(6, 0, 0.2), Vector3.FORWARD],
	"right up against it": [Vector3(8, 0, -2.05), Vector3.FORWARD],
}

var level: Node


func run() -> void:
	RunState.reset()
	# The place the cards pick, not the tests' own.
	RunState.forced_place = &""
	await _load()
	_overgrown("Monday")
	await _nobody_gets_in()
	await _throws_come_back()

	CardDeck.pick(&"beetle_rocks")
	for i in BEETLES.size():
		RunState.advance()
		await _load()
		_rocks(["Tuesday", "Wednesday", "Thursday", "Friday"][i], BEETLES[i])
	await _beaten()

	# A lost run's cards are still there when the next board loads.
	RunState.running = false
	await _load()
	check("setup: the board started a new run", RunState.running and RunState.day_index == 0)
	_overgrown("after a loss")
	RunState.reset()


func _load() -> void:
	if is_instance_valid(level):
		level.free()
	level = load_level()
	await wait_frames(3)
	(level.get_node(^"ThiefSpawner") as ThiefSpawner).set_physics_process(false)
	(level.get_node(^"Day") as Day).start_now()
	await wait_frames(2)


func _corner() -> BoardCorner:
	return (level.get_node(^"LayoutLoader") as LayoutLoader).current().corner()


func _spawner() -> PestSpawner:
	return level.find_children("*", "PestSpawner", true, false)[0] as PestSpawner


func _patches() -> int:
	return level.find_children("SporePatch*", "ItemBin", true, false).size()


func _zones() -> PackedColorArray:
	return (level.find_children("*", "BoardGround", true, false)[0] as BoardGround).plan.zone_colors


func _overgrown(when: String) -> void:
	check("%s: the corner is overgrown" % when, _corner() != null and _corner().name == &"Overgrown")
	check("%s: no pests, guard or spore patches" % when, _spawner().pests().is_empty()
			and _spawner().guard() == null and _patches() == 0,
			"%d pests, %d patches" % [_spawner().pests().size(), _patches()])
	check("%s: its own ground is drawn" % when,
			(_corner().get_node(^"BrambleGround") as GroundPatch).color in _zones() and _zones().size() == 2)


func _rocks(when: String, beetles: int) -> void:
	var pests := _spawner().pests()
	check("%s: the beetle rocks, with two spore patches" % when, _corner().name == &"BeetleRocks" and _patches() == 2)
	check("%s: %d beetles and the guard" % [when, beetles], _spawner().guard() != null
			and pests.size() == beetles + 1, "%d with the guard" % pests.size())
	check("%s: their ground is drawn" % when,
			(_corner().get_node(^"DangerGround") as GroundPatch).color in _zones() and _zones().size() == 2)


## Walking at it for long enough to cross the creek twice, an elf is never past the bank.
func _nobody_gets_in() -> void:
	var elf := get_first_node_in_group(&"players") as Elf
	for way: String in WAYS_IN:
		elf.global_position = WAYS_IN[way][0]
		elf.velocity = Vector3.ZERO
		var from := elf.global_position
		_key(WAYS_IN[way][1], true)
		var got_in := false
		for i in 3 * FPS:
			await physics_frame
			got_in = got_in or _is_in(elf.global_position)
		_key(WAYS_IN[way][1], false)
		check("by %s an elf stays out" % way, not got_in, "at %s" % elf.global_position)
		check("setup: and it walked up to it", flat(elf.global_position - from).length() > 1.0,
				"%.1f m" % flat(elf.global_position - from).length())
		await wait_frames(20)


## As hard and as high as an elf throws one.
func _throws_come_back() -> void:
	var elf := get_first_node_in_group(&"players") as Elf
	for way: String in THROWS:
		elf.global_position = THROWS[way][0]
		elf.velocity = Vector3.ZERO
		var toward: Vector3 = THROWS[way][1]
		elf.rotation.y = atan2(-toward.x, -toward.z)
		var item := ItemBin.make_item(load(FISHBOWL) as DeliveryItem, load(PACKAGE) as PackedScene, 0.0)
		# Or it would go to its bin where the elf stands in the post office's zone.
		item.came_from = Package.From.BIN
		level.add_child(item)
		elf._pick_up(item)
		await wait_frames(2)
		Input.action_press(&"p1_use")
		await wait_frames(6)
		Input.action_release(&"p1_use")
		check("setup: it's thrown (%s)" % way, not elf.is_carrying())
		var highest := 0.0
		var got_in := false
		for i in 2 * FPS:
			await physics_frame
			if not is_instance_valid(item):
				break
			highest = maxf(highest, item.global_position.y)
			got_in = got_in or _is_in(item.global_position)
		check("an item thrown %s comes back" % way, not got_in and highest > 0.6, "%.1f m high, now %s" % [highest,
				item.global_position if is_instance_valid(item) else "gone"])
		if is_instance_valid(item):
			item.free()


## A beaten beetle leaves nothing behind.
func _beaten() -> void:
	var beetle := _spawner().pests()[0]
	var loose := get_nodes_in_group(&"packages").size()
	check("setup: a beetle is beaten", beetle.knock_down(Vector3.FORWARD))
	await wait_seconds(beetle.fall_time + Pest.BURST_DELAY + 0.5)
	check("a beaten beetle drops nothing", not is_instance_valid(beetle)
			and get_nodes_in_group(&"packages").size() == loose)


func _is_in(at: Vector3) -> bool:
	return at.x > CORNER_FROM.x and at.z < CORNER_FROM.y


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
