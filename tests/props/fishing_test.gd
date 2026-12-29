extends GameTest
## The net at the fishing spot (FishingSpot, ElfGather, ElfGrab). A press of Use throws it
## in, and it fills only while an elf holds Use there: a fish every haul_time, up to net_size,
## and twice as fast with two. Letting go keeps the progress. With fills_itself one also swims
## in every fish_time, with nobody there or on top of the hauling. Full, it keeps for
## full_time, thrashing at the end, and then it's empty and back on the jetty. Grab pulls it in with a fish in it:
## into the arms, as many as fit on what's there. With a package in the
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
	await _nobody_there()
	await _let_go()
	await _fills_alone()
	await _hauled()
	await _goes_off()
	await _just_in_time()
	await _one_in_the_arms()
	await _on_top()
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


## Thrown in and left, as the game has it at first: nothing comes.
func _nobody_there() -> void:
	await _reset()
	await _tap_use()
	elf.global_position = AWAY
	await wait_frames(2)
	var before := spot.progress()
	await wait_seconds(20.0)
	check("nobody there: nothing swims in in 20 s", spot.state() == FishingSpot.State.OUT and spot.count() == 0
			and spot.progress() == before, "%d, %.2f" % [spot.count(), spot.progress()])


## Letting go half way to the second fish keeps the first and the progress.
func _let_go() -> void:
	await _reset()
	elf.touch_use = true
	await until(func() -> bool: return spot.count() == 1 and spot.progress() >= 0.5, spot.haul_time * 2.0)
	elf.touch_use = false
	await wait_frames(2)
	var before := spot.progress()
	await wait_seconds(spot.haul_time)
	check("let go: the fish and the progress stay, and no more", spot.count() == 1 and before >= 0.5
			and spot.progress() == before, "%d, %.2f then %.2f" % [spot.count(), before, spot.progress()])
	elf.touch_use = true
	var frames := 0
	while spot.count() < 2 and frames < 10 * FPS:
		await wait_frames(1)
		frames += 1
	elf.touch_use = false
	check("back at it, only the rest is left", absf(frames / float(FPS) - spot.haul_time * (1.0 - before)) < 0.06,
			"%.2f s" % (frames / float(FPS)))


## With fills_itself and nobody there: three in three times fish_time, and no more.
func _fills_alone() -> void:
	await _reset()
	spot.fills_itself = true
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


## Each elf holding Use adds a fish every haul_time, on top of what swims in by itself.
## Walking off ends that.
func _hauled() -> void:
	for how: Array in [[1, false], [2, false], [1, true]]:
		var haulers: int = how[0]
		await _reset()
		spot.fills_itself = how[1]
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
		var rate := haulers / spot.haul_time + (1.0 / spot.fish_time if spot.fills_itself else 0.0)
		var wanted := spot.net_size / rate
		check("%d hauling%s: full in time" % [haulers, ", and by itself" if spot.fills_itself else ""], absf(frames / float(FPS) - wanted) < 0.12,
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
	check("walking off, still holding, nothing more comes", before > 0.0 and spot.progress() == before,
			"%.3f, then %.3f" % [before, spot.progress()])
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
	spot.fills_itself = true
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
	elf.global_position = AWAY
	spot.fills_itself = true
	await wait_seconds(spot.fish_time + 0.3)
	check("and it fills up again", spot.is_full(), "%d" % spot.count())
	elf.global_position = Vector3.ZERO
	await _tap_grab()
	check("with three it isn't for the net", not elf.is_carrying() and spot.count() == 3)


## Grab with one fish gives one, and the net has to be thrown in again.
func _one_in_the_arms() -> void:
	await _reset()
	await _tap_use()
	await _tap_grab()
	check("with none in it Grab leaves it out", spot.state() == FishingSpot.State.OUT and not elf.is_carrying())
	await _haul_until(func() -> bool: return spot.count() == 1)
	check("with one, Grab is for it", elf.shown_grab_target() == spot and elf.outline().targets().has(spot))
	await _tap_grab()
	check("one fish in the arms, and none on the bank", elf.carried_packages().size() == 1
			and elf.carried_package().item == BOWL and _loose().is_empty(), "%d" % elf.carried_packages().size())
	check("and the net is on the jetty", spot.state() == FishingSpot.State.IDLE and not _net_out())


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
				check("%s: %s leaves it alone" % [label, button], elf.carried_packages().size() == (0 if button == "Grab" else count - 1)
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
		elf.touch_use = fishing
		await wait_seconds(spot.haul_time * 1.5)
		elf.touch_use = false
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
	spot.haul_time = 0.75
	spot.fish_time = 1.5
	spot.full_time = 4.0
	spot.thrash_time = 2.0
	await wait_frames(3)


## Throws the net in and hauls until it's full.
func _fill() -> void:
	await _haul_until(spot.is_full)
	check("setup: it's full", spot.is_full())


## Holds Use at the net until [param done].
func _haul_until(done: Callable) -> void:
	elf.touch_use = true
	await until(done, spot.haul_time * spot.net_size + 1.0)
	elf.touch_use = false
	await wait_frames(2)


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
	await after_grab()
