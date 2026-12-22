extends GameTest
## Fishing (FishingSpot, ElfGather): holding the button for cast_time at a
## free spot lands the bobber; after the wait it dips with a "!", and a press
## inside bite_window bags the spot's item. A press before the bite reels in
## empty, no press lets it get away, and walking out of reach (or picking
## something up) cancels it; each time the spot is free again. One elf at a
## time: a second can't cast while the first fishes. Carrying a box, or with
## a full bag, holding doesn't cast. Once fishing, a press reels in even with
## a beetle in whack reach. Fishing never touches the global random rolls.
##
## A bare world (no camera): the elf faces -Z with the real fishing spot
## scene 1 m in front (inside its reach). bite_min = bite_max = 1.0, so the
## bite comes 1.0 s after the bobber lands; cast_time and bite_window are
## read from the spot.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const FISHBOWL := "res://data/items/fishbowl.tres"
const BITE := 1.0
## Where the second elf waits when it isn't needed.
const PARKED := Vector3(8, 0, 8)
const RNG_SEED := 4242

var world: Node3D
var elf: Elf
var elf2: Elf
var bag: ElfBag
var spot: FishingSpot
var fishbowl: DeliveryItem
## Where the elf stands for every check.
var stand := Vector3.ZERO


func run() -> void:
	fishbowl = load(FISHBOWL) as DeliveryItem
	await wait_frames(1)
	world = make_world()
	elf = add_scene(ELF_SCENE, stand, world) as Elf
	bag = elf.bag()
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = PARKED
	world.add_child(elf2)
	await wait_frames(3)

	# The global rolls with no spot in the world, for _global_rng.
	seed(RNG_SEED)
	await wait_frames(_round_frames())
	var without_spot := randf()

	spot = add_scene(SPOT_SCENE, stand + Vector3(0, 0, -1.0), world) as FishingSpot
	await wait_frames(3)
	check("the spot is in group fishing_spots", spot.is_in_group(&"fishing_spots"))
	check("the spot's item is the fishbowl", spot.item == fishbowl, "item %s" % spot.item)
	check("setup: the elf is within the spot's reach", spot.in_reach(elf),
			"%.2f m, reach %.2f" % [flat(spot.global_position - elf.global_position).length(), spot.reach])
	spot.bite_min = BITE
	spot.bite_max = BITE

	await _catch()
	await _too_soon()
	await _got_away()
	await _walk_away()
	await _pick_up_cancels()
	await _one_at_a_time()
	await _carrying()
	await _full_bag()
	await _beetle()
	await _global_rng(without_spot)


## Hold for cast_time, then press in the middle of the bite window: the bag
## gains the fishbowl and the spot is free. The ring fills while casting, the
## bobber shows while waiting, and the "!" during the bite.
func _catch() -> void:
	await _reset()
	check("the marker is on the spot", elf.target_marker_target() == spot,
			"marker over %s" % elf.target_marker_target())
	Input.action_press("p1_use")
	await wait_seconds(spot.cast_time * 0.5)
	check("the cast ring fills while held", spot.cast_ring().visible and spot.phase() == FishingSpot.Phase.CASTING,
			"visible %s, phase %d" % [spot.cast_ring().visible, spot.phase()])
	check("the spot is busy while casting", spot.fisher() == elf, "fisher %s" % spot.fisher())
	await wait_seconds(spot.cast_time * 0.5)
	await wait_frames(3)
	Input.action_release("p1_use")
	var ball := spot.bobber().get_node("Ball") as Node3D
	var alert := spot.bobber().get_node("Alert") as Label3D
	check("after cast_time the bobber is out", spot.phase() == FishingSpot.Phase.WAITING and ball.visible
			and not alert.visible, "phase %d, ball %s, alert %s" % [spot.phase(), ball.visible, alert.visible])
	await wait_seconds(BITE + spot.bite_window * 0.5)
	check("at the bite it dips and shows a \"!\"", spot.phase() == FishingSpot.Phase.BITE and alert.visible,
			"phase %d, alert %s" % [spot.phase(), alert.visible])
	await _press()
	check("a press in the window bags the fishbowl", _bag_is_one_fish(),
			"bag %s" % [bag.items()])
	check("and the hands stay empty", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	check("and the spot is free, the bobber in", not spot.is_busy() and not ball.visible,
			"fisher %s, ball %s" % [spot.fisher(), ball.visible])


## A press 0.5 s into the wait reels in empty, and the spot is free.
func _too_soon() -> void:
	await _reset()
	await _cast()
	await wait_seconds(0.5)
	check("setup: still waiting at 0.5 s", spot.phase() == FishingSpot.Phase.WAITING, "phase %d" % spot.phase())
	await _press()
	check("a press before the bite frees the spot", not spot.is_busy(), "fisher %s" % spot.fisher())
	await wait_seconds(BITE + spot.bite_window)
	check("and catches nothing", bag.items().is_empty(), "bag %s" % [bag.items()])


## No press: the bite window passes, nothing is caught and the spot is free.
func _got_away() -> void:
	await _reset()
	await _cast()
	await wait_seconds(BITE + spot.bite_window * 0.5)
	check("setup: in the bite window", spot.phase() == FishingSpot.Phase.BITE and spot.is_busy(),
			"phase %d" % spot.phase())
	await wait_seconds(spot.bite_window)
	check("after bite_window the spot is free", not spot.is_busy() and spot.phase() == FishingSpot.Phase.IDLE,
			"phase %d, fisher %s" % [spot.phase(), spot.fisher()])
	check("and nothing was caught", bag.items().is_empty(), "bag %s" % [bag.items()])


## Walking out of reach mid-wait cancels it: the spot is free at once and
## nothing bites.
func _walk_away() -> void:
	await _reset()
	await _cast()
	await wait_seconds(0.3)
	elf.global_position = stand + Vector3(0, 0, spot.reach * 2.0)
	await wait_frames(3)
	check("walking out of reach frees the spot", not spot.is_busy() and spot.phase() == FishingSpot.Phase.IDLE,
			"phase %d, fisher %s" % [spot.phase(), spot.fisher()])
	elf.global_position = stand
	await wait_seconds(BITE)
	await _press()
	await wait_frames(3)
	check("and nothing is caught", bag.items().is_empty(), "bag %s" % [bag.items()])
	Input.action_release("p1_use")


## Picking a box up mid-wait (walking onto it) cancels the fishing.
func _pick_up_cancels() -> void:
	await _reset()
	await _cast()
	var box := add_scene(PACKAGE_SCENE, stand, world) as Package
	elf._pick_up(box)
	await wait_frames(3)
	check("picking something up mid-wait frees the spot", not spot.is_busy(), "fisher %s" % spot.fisher())
	_empty_hands()


## While the first elf fishes, the second can't cast here.
func _one_at_a_time() -> void:
	await _reset()
	elf2.global_position = stand + Vector3(0.7, 0, 0)
	elf2.rotation.y = 0.0
	await wait_frames(3)
	check("setup: the second elf is in reach", spot.in_reach(elf2))
	await _cast()
	Input.action_press("p2_use")
	await wait_seconds(spot.cast_time * 1.5)
	check("the second elf can't cast while the first fishes", spot.fisher() == elf
			and elf2.gather().fishing_spot() == null, "fisher %s" % spot.fisher())
	Input.action_release("p2_use")
	await wait_frames(2)
	elf2.global_position = PARKED
	spot.cancel()
	await wait_frames(2)


## Carrying a box, holding doesn't cast (the press lobs the box instead).
func _carrying() -> void:
	await _reset()
	var box := add_scene(PACKAGE_SCENE, stand, world) as Package
	elf._pick_up(box)
	await wait_frames(2)
	Input.action_press("p1_use")
	await wait_seconds(spot.cast_time * 1.5)
	check("carrying, holding doesn't cast", not spot.is_busy() and spot.phase() == FishingSpot.Phase.IDLE,
			"phase %d, fisher %s" % [spot.phase(), spot.fisher()])
	Input.action_release("p1_use")
	await wait_frames(2)
	_empty_hands()
	if is_instance_valid(box):
		box.queue_free()


## With a full bag the marker is off the spot and holding doesn't cast.
func _full_bag() -> void:
	await _reset()
	for i in elf.bag_size:
		bag.add(fishbowl)
	await wait_frames(2)
	check("with a full bag the marker is off the spot", elf.target_marker_target() != spot,
			"marker over %s" % elf.target_marker_target())
	Input.action_press("p1_use")
	await wait_seconds(spot.cast_time * 1.5)
	check("with a full bag holding doesn't cast", not spot.is_busy(), "fisher %s" % spot.fisher())
	Input.action_release("p1_use")
	await wait_frames(2)


## Once the bobber is out, a press in the bite window reels in even with a
## beetle in whack reach in front: it doesn't whack it.
func _beetle() -> void:
	await _reset()
	await _cast()
	var at := stand + Vector3(0.4, 0, -elf.whack_range * 0.5)
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	pest.drop_item = null
	world.add_child(pest)
	pest.start(PackedVector3Array([at]), PackedVector3Array())
	await wait_frames(2)
	pest.global_position = at
	var knocks := [0]
	pest.knocked_down.connect(func(_p: Vector3, _t: bool) -> void: knocks[0] += 1)
	await wait_seconds(BITE + spot.bite_window * 0.5 - 0.05)
	check("setup: in the bite window with a beetle in front", spot.phase() == FishingSpot.Phase.BITE
			and flat(pest.global_position - elf.global_position).length() <= elf.whack_range,
			"phase %d, beetle %.2f m" % [spot.phase(), flat(pest.global_position - elf.global_position).length()])
	await _press()
	check("fishing, the press reels in", _bag_is_one_fish(), "bag %s" % [bag.items()])
	check("and doesn't whack the beetle", knocks[0] == 0, "%d knocks" % knocks[0])
	pest.queue_free()
	await wait_frames(2)


## The same global roll after a whole round (cast, wait, catch) as after as
## many frames with no spot in the world.
func _global_rng(without_spot: float) -> void:
	await _reset()
	seed(RNG_SEED)
	var cast_frames := ceili(spot.cast_time * FPS) + 3
	Input.action_press("p1_use")
	await wait_frames(cast_frames)
	Input.action_release("p1_use")
	await wait_frames(_round_frames() - cast_frames - 2)
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	var with_spot := randf()
	check("setup: the round caught a fish", _bag_is_one_fish(), "bag %s" % [bag.items()])
	check("fishing doesn't change the global random rolls", with_spot == without_spot,
			"%f with a round, %f without a spot" % [with_spot, without_spot])


## Frames in _global_rng's round: the cast, the wait and half the window.
func _round_frames() -> int:
	return ceili(0.5 * FPS) + 3 + ceili((BITE + 0.3) * FPS)


## Holds for cast_time (and a few frames), then lets go: the bobber is out.
func _cast() -> void:
	Input.action_press("p1_use")
	await wait_seconds(spot.cast_time)
	await wait_frames(3)
	Input.action_release("p1_use")
	await wait_frames(1)
	check("setup: the cast landed", spot.phase() == FishingSpot.Phase.WAITING and spot.fisher() == elf,
			"phase %d, fisher %s" % [spot.phase(), spot.fisher()])


## A press and release of the elf's button.
func _press() -> void:
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await wait_frames(1)


func _empty_hands() -> void:
	if elf.is_carrying():
		elf._let_go().queue_free()


## Empty bag and hands, the spot free, the elf on its stand facing it, the
## buttons up.
func _reset() -> void:
	Input.action_release("p1_use")
	Input.action_release("p2_use")
	await wait_frames(2)
	_empty_hands()
	bag.clear()
	spot.cancel()
	elf.global_position = stand
	elf.rotation.y = 0.0
	elf.velocity = Vector3.ZERO
	await wait_frames(3)


## True if the bag holds exactly one fishbowl.
func _bag_is_one_fish() -> bool:
	return bag.items().size() == 1 and bag.items()[0] == fishbowl
