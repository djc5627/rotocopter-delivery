extends GameTest
## The net at the fishing spot (FishingSpot, ElfGather, ElfGrab). A press of Use throws it
## in, and it fills by itself: a fish every fish_time, up to net_size. An elf holding Use
## there makes it twice as fast, and two three times. Full, it keeps for full_time, thrashing
## at the end, and then it's empty and back on the jetty. Grab pulls it in with a fish in it:
## into the arms, as many as fit on what's there, or into an open box. With a package in the
## arms the net is left alone. None of it touches the global random rolls.
##
## A bare world (no camera): the elf faces -Z with the real spot 1 m in front, inside its
## reach, and quicker than the game's. The buttons are touch_grab and touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const BOWL := preload("res://data/items/fishbowl.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const AT_SPOT := Vector3(0, 0, -1)
const AWAY := Vector3(8, 0, 8)
const PARKED := Vector3(20, 0, 20)
const RNG_SEED := 4242

var world: Node3D
var elf: Elf
var elf2: Elf
var spot: FishingSpot


func run() -> void:
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = AWAY
	world.add_child(elf2)
	await _throw_in()
	await _fills_alone()
	await _hauled()
	await _goes_off()
	await _just_in_time()
	await _one_in_the_arms()
	await _on_top()
	await _into_a_box()
	await _box_with_little_room()
	await _arms_full()
	await _beetle_first()
	await _global_rng()


## One press, out of reach none.
func _throw_in() -> void:
	await _reset()
	check("on the jetty: Use is for it, Grab isn't", elf.shown_use_target() == spot and elf.grab_target() == null)
	elf.global_position = AT_SPOT + Vector3(0, 0, spot.reach + 0.1)
	await _tap_use()
	check("out of reach a press leaves it", spot.state() == FishingSpot.State.IDLE and not _net_out())
	# That was a swing: let its hop end.
	await wait_seconds(elf.whack_cooldown)
	elf.global_position = Vector3.ZERO
	await _tap_use()
	check("a press throws it in", spot.state() == FishingSpot.State.OUT and spot.count() == 0 and _net_out())
	check("and isn't a swing", elf.global_position.length() < 0.02, "moved %s" % elf.global_position)


## With nobody there: three in three times fish_time, and no more.
func _fills_alone() -> void:
	await _reset()
	await _tap_use()
	elf.global_position = AWAY
	await wait_seconds(spot.fish_time - 0.2)
	check("alone: none just before fish_time", spot.count() == 0 and spot.progress() > 0.9, "%d" % spot.count())
	await wait_seconds(0.4)
	check("alone: one after it", spot.count() == 1, "%d" % spot.count())
	await wait_seconds(spot.fish_time * 2.0 - 0.4)
	check("alone: two just before the third", spot.count() == 2 and not spot.is_full(), "%d" % spot.count())
	await wait_seconds(0.4)
	check("alone: full after three times fish_time", spot.count() == spot.net_size and spot.is_full()
			and spot.net_size == 3, "%d" % spot.count())
	await wait_seconds(spot.fish_time + 0.2)
	check("alone: and no more", spot.count() == spot.net_size, "%d" % spot.count())


## Each elf holding Use adds the same rate again. Letting go, or walking off, ends that.
func _hauled() -> void:
	for haulers: int in [1, 2]:
		await _reset()
		if haulers == 2:
			elf2.global_position = AT_SPOT + Vector3(0.9, 0, 0)
		await wait_frames(2)
		elf.touch_use = true
		await wait_frames(2)
		elf2.touch_use = haulers == 2
		var frames := 0
		while not spot.is_full() and frames < 60 * FPS:
			await wait_frames(1)
			frames += 1
		var wanted := spot.fish_time * spot.net_size / (haulers + 1.0)
		check("%d hauling: full in 1/%d of the time" % [haulers, haulers + 1], absf(frames / float(FPS) - wanted) < 0.12,
				"%.2f s, wanted %.2f" % [frames / float(FPS), wanted])
		elf.touch_use = false
		elf2.touch_use = false
	await _reset()
	elf.touch_use = true
	await wait_seconds(0.4)
	elf.global_position = AWAY
	await wait_frames(2)
	var before := spot.progress()
	await wait_seconds(0.4)
	check("walking off, still holding, it's back to the net's own rate",
			absf(spot.progress() - before - 0.4 / spot.fish_time) < 0.02, "%.3f" % (spot.progress() - before))
	elf.global_position = Vector3.ZERO
	await wait_seconds(0.2)
	check("and coming back takes a new press", elf.gather().hauling_spot() == null)


## Full for full_time: it thrashes at the end, then it's empty on the jetty.
func _goes_off() -> void:
	await _reset()
	await _fill()
	elf.global_position = AWAY
	await wait_seconds(spot.full_time - spot.thrash_time - 0.3)
	check("full, it isn't thrashing yet", not spot.is_thrashing() and spot.is_full())
	await wait_seconds(0.5)
	check("for the last thrash_time it is", spot.is_thrashing())
	await wait_seconds(spot.thrash_time - 0.4)
	check("just before full_time all are still there", spot.count() == spot.net_size)
	await wait_seconds(0.4)
	check("after it they're gone, and the net is on the jetty", spot.count() == 0
			and spot.state() == FishingSpot.State.IDLE and not _net_out() and _loose().is_empty())
	check("and it says so", _popups() == ["Got away!"], str(_popups()))
	await wait_seconds(spot.fish_time + 0.5)
	check("nothing swims into a net on the jetty", spot.count() == 0)


func _just_in_time() -> void:
	await _reset()
	await _fill()
	await wait_seconds(spot.full_time - 1.0)
	await _tap_grab()
	check("a second before that, Grab gets them all, in the arms", elf.carried_packages().size() == spot.net_size
			and elf.carried_packages().all(func(each: Package) -> bool: return each.is_item() and each.item == BOWL)
			and spot.state() == FishingSpot.State.IDLE and _loose().is_empty(), "%d" % elf.carried_packages().size())


## Two items in the arms: one fish goes on top, and two stay in the net, which stays out.
func _on_top() -> void:
	await _reset()
	await _fill()
	for i in 2:
		_hold(JAR, false)
	await wait_frames(2)
	check("with items in the arms Grab is for the net", elf.shown_grab_target() == spot, str(elf.shown_grab_target()))
	await _tap_grab()
	check("one fish goes on top, two stay in the net", elf.carried_packages().size() == 3
			and elf.carried_package().item == BOWL and spot.count() == 2 and spot.state() == FishingSpot.State.OUT,
			"%d in the arms, %d in the net" % [elf.carried_packages().size(), spot.count()])
	await _tap_grab()
	check("with three it isn't for the net", elf.carried_packages().size() == 2 and spot.count() == 2)


## Grab with one fish gives one, and the net has to be thrown in again.
func _one_in_the_arms() -> void:
	await _reset()
	await _tap_use()
	await _tap_grab()
	check("with none in it Grab leaves it out", spot.state() == FishingSpot.State.OUT and not elf.is_carrying())
	await until(func() -> bool: return spot.count() == 1, spot.fish_time + 1.0)
	await wait_frames(2)
	check("with one, Grab is for it", elf.shown_grab_target() == spot and elf.outline().targets().has(spot))
	await _tap_grab()
	check("one fish in the arms, and none on the bank", elf.carried_packages().size() == 1
			and elf.carried_package().item == BOWL and _loose().is_empty(), "%d" % elf.carried_packages().size())
	check("and the net is on the jetty", spot.state() == FishingSpot.State.IDLE and not _net_out())


## Three into an empty box in the arms, with one press.
func _into_a_box() -> void:
	await _reset()
	await _fill()
	var box := make_open_box(null, 0, PARKED, world)
	elf._pick_up(box)
	await wait_frames(2)
	check("with a box, Grab is for the net and Use isn't", elf.shown_grab_target() == spot and elf.use_target() == null)
	await _tap_grab()
	check("one press fills the box, still in the arms", elf.carried_package() == box and box.count == 3
			and box.contents().all(func(item: DeliveryItem) -> bool: return item == BOWL), "%d in it" % box.count)
	check("and nothing is left over", _loose().is_empty() and spot.state() == FishingSpot.State.IDLE)
	await _tap_grab()
	check("a full box is set down there instead", not elf.is_carrying() and box.count == 3)


## Room for two: one stays in the net, which stays out and fills up again.
func _box_with_little_room() -> void:
	await _reset()
	await _fill()
	await wait_seconds(spot.full_time - 1.0)
	var box := make_open_box(JAR, 1, PARKED, world)
	elf._pick_up(box)
	await wait_frames(2)
	await _tap_grab()
	check("room for two: two go in, one stays", box.count == 3 and spot.count() == 1
			and spot.state() == FishingSpot.State.OUT and _net_out(), "%d in it, %d left" % [box.count, spot.count()])
	elf.global_position = AWAY
	await wait_seconds(spot.fish_time * 2.0 + 0.3)
	check("and it fills up again", spot.is_full(), "%d" % spot.count())
	await wait_seconds(spot.full_time - 1.0)
	check("for its whole time", spot.count() == spot.net_size)


## A package in the arms, or three items: neither button is for the net.
func _arms_full() -> void:
	for kind: String in ["a package", "three items"]:
		for thrown: bool in [false, true]:
			await _reset()
			if thrown:
				await _fill()
			var label := "%s, the net %s" % [kind, "full" if thrown else "on the jetty"]
			var state := spot.state()
			for button: String in ["Grab", "Use"]:
				var count := 1 if kind == "a package" else 3
				for i in count:
					_hold(JAR, kind == "a package")
				await wait_frames(2)
				check("%s: nothing is for it" % label, elf.shown_grab_target() != spot and elf.shown_use_target() != spot)
				if button == "Grab":
					await _tap_grab()
				else:
					await _tap_use()
				check("%s: %s leaves it alone" % [label, button], elf.carried_packages().size() == count - 1
						and spot.state() == state and spot.count() == (spot.net_size if thrown else 0))
				for node in get_nodes_in_group(&"packages"):
					node.free()
				elf.global_position = Vector3.ZERO


## A beetle in whack reach comes first, for a press.
func _beetle_first() -> void:
	await _reset()
	var pest := add_scene(PEST_SCENE, Vector3(0.6, 0, -1.0), world) as Pest
	pest.start(PackedVector3Array([pest.position]), PackedVector3Array())
	pest.set_physics_process(false)
	await wait_frames(2)
	await _tap_use()
	check("with a beetle in reach a press isn't for the net", spot.state() == FishingSpot.State.IDLE
			and pest.health() < pest.max_health)
	pest.free()


func _global_rng() -> void:
	await _reset()
	var rolls: Array[float] = []
	for fishing: bool in [false, true]:
		elf.global_position = Vector3.ZERO if fishing else AWAY
		await wait_frames(2)
		seed(RNG_SEED)
		await _tap_use() if fishing else await wait_frames(4)
		await wait_seconds(spot.fish_time + 0.5)
		rolls.append(randf())
	check("setup: it fished", spot.count() == 1)
	check("fishing doesn't shift the global rolls", rolls[0] == rolls[1], str(rolls))


## A net on the jetty, nothing lying about, and the first elf at it with empty hands.
func _reset() -> void:
	for each: Elf in [elf, elf2]:
		each.touch_use = false
		each.touch_grab = false
		for held in each.carried_packages():
			held.free()
		each.velocity = Vector3.ZERO
		each.rotation.y = 0.0
	for node in get_nodes_in_group(&"packages"):
		node.free()
	if spot:
		spot.free()
	elf.global_position = Vector3.ZERO
	elf2.global_position = AWAY
	await wait_seconds(elf.whack_cooldown)
	elf.global_position = Vector3.ZERO
	spot = add_scene(SPOT_SCENE, AT_SPOT, world) as FishingSpot
	spot.fish_time = 1.5
	spot.full_time = 4.0
	spot.thrash_time = 2.0
	await wait_frames(3)


## Throws the net in and waits for it to be full.
func _fill() -> void:
	await _tap_use()
	await until(spot.is_full, spot.fish_time * spot.net_size + 1.0)
	check("setup: it's full", spot.is_full())


## Puts a loose [param item], or a package of it, in the elf's arms.
func _hold(item: DeliveryItem, sealed: bool) -> void:
	var thing := ItemBin.make_item(item, load(PACKAGE_SCENE) as PackedScene, 0.0)
	thing.packed = sealed
	world.add_child(thing)
	elf._pick_up(thing)


func _net_out() -> bool:
	return (spot.net().get_node(^"Model") as Node3D).visible


func _loose() -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		if (node as Package).is_item() and (node as Package).item == BOWL and not (node as Package).in_arms:
			found.append(node)
	return found


func _popups() -> Array:
	return spot.get_children().filter(func(node: Node) -> bool: return node is Label3D).map(
			func(node: Node) -> String: return (node as Label3D).text)


func _tap_use() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


func _tap_grab() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)
