extends GameTest
## A pest leaves everything on the ground alone (Pest.eats_boxes off, the
## default): a package and a filled open box lying in its sight are never its
## target, for longer than it would take to walk up and eat them. With
## eats_boxes on, the same set-up ends with the package eaten (and the open box
## still whole). It still goes for an elf carrying an open box: it chases,
## lunges and takes a heart, and the box stays in its arms; knocked loose, it
## lands upright with everything in it, and is then left alone too.
##
## Each part builds its own bare world (a floor, no safe zones), with the pest
## on a one-point route, with what it should or shouldn't notice in spot_range.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const LAMP := "res://data/items/lamp.tres"
## The package and the open box, a little either side of the way the pest
## (at the origin) faces, east.
const PACKAGE_AT := Vector3(2.5, 0.3, -0.6)
const BOX_AT := Vector3(2.5, 0.3, 0.6)
## Items in the open box.
const HELD := 2

var world: Node3D
var pest: Pest


func run() -> void:
	# Nodes added before the first frame are not ready until it starts.
	await wait_frames(1)
	await _on_the_ground(false)
	await _on_the_ground(true)
	await _carried()


## A package and an open box in its sight: left alone, or with [param eats] the
## package is eaten in the same time.
func _on_the_ground(eats: bool) -> void:
	await _build_world()
	if eats:
		pest.eats_boxes = true
	else:
		check("a pest doesn't eat boxes by default", not pest.eats_boxes)
	var package := _add_package(PACKAGE_AT)
	package.release()
	var box := _add_open_box(BOX_AT)
	box.release()
	await wait_frames(1)
	for each: Package in [package, box]:
		check("setup: it's in its sight, outside any safe zone", flat(each.global_position - pest.global_position).length() < pest.spot_range
				and not SafeZones.contains(self, each.global_position), "at %s" % each.global_position)
	check("setup: the package is one a pest could eat", Pest.loose_packages(self).has(package))
	var walk := PACKAGE_AT.length() / pest.chase_speed
	var noticed := 0
	var frames := ceili((pest.alert_time + walk + pest.eat_time + package.shrink_time + 1.0) * FPS)
	for i in frames:
		await wait_frames(1)
		if pest.target() != null or pest.state() != Pest.State.PATROLLING:
			noticed += 1
	if eats:
		check("with eats_boxes, the package is eaten in that time", not is_instance_valid(package),
				"noticed for %d frames" % noticed)
	else:
		check("it never notices either, still patrolling", noticed == 0,
				"%d of %d frames, state %d" % [noticed, frames, pest.state()])
		check("the package is whole", is_instance_valid(package) and package.eat_progress() == 0.0
				and package.loose_time() > 0.0)
	check("%s, the open box is whole" % ("eating" if eats else "not eating"), _is_whole(box), _says(box))


## An elf carrying an open box in its sight, past lunge_range: chased, lunged at
## and hit, it loses hearts and keeps the box. Then the box is knocked out of its
## arms: it lands loose and upright with its items, and the pest doesn't go
## after it.
func _carried() -> void:
	await _build_world()
	var gap := (pest.lunge_range + pest.spot_range) * 0.5
	var elf := add_scene(ELF_SCENE, Vector3(gap, 0, 0), world) as Elf
	await wait_frames(1)
	var box := _add_open_box(Vector3(gap, 0.3, 0))
	elf._pick_up(box)
	check("setup: the elf carries the open box", elf.carried_package() == box and _is_whole(box), _says(box))
	var seen := {}
	var hurt := await until(func() -> bool:
		seen[pest.state()] = true
		return elf.hearts().count() < elf.hearts().max_hearts,
		pest.alert_time + gap / pest.chase_speed + pest.windup_time + 2.0)
	check("it chases the carrier and lunges", seen.has(Pest.State.CHASING) and seen.has(Pest.State.LUNGING),
			"states %s" % [seen.keys()])
	check("and takes lunge_damage hearts", hurt
			and elf.hearts().count() == elf.hearts().max_hearts - pest.lunge_damage, "%d left" % elf.hearts().count())
	await wait_seconds(pest.lunge_recover_time * 0.5)
	check("the box stays in its arms, with its items", elf.carried_package() == box and _is_whole(box), _says(box))
	elf.knock_carried_loose(Vector3.RIGHT, 1.5)
	# Well away, so nobody picks the box up again.
	elf.global_position = Vector3(0, 0, 15)
	await until(func() -> bool: return is_instance_valid(box) and box.loose_time() > 0.5, 3.0)
	check("it lands loose with its items", _is_whole(box) and box.loose_time() > 0.5
			and box.get_parent() == world, _says(box))
	check("upright", is_instance_valid(box) and box.global_basis.y.normalized().dot(Vector3.UP) > 0.99)
	await until(func() -> bool: return pest.state() == Pest.State.PATROLLING, pest.lunge_recover_time + 1.0)
	var package := _add_package(box.global_position + Vector3(0, 0, 0.6))
	package.release()
	# Right beside them, so only eats_boxes keeps it off them.
	pest.global_position = flat(box.global_position) + Vector3(-1.0, 0, 0)
	var noticed := 0
	var in_sight := 0
	for i in FPS:
		await wait_frames(1)
		if pest.target() != null:
			noticed += 1
		in_sight += int(flat(box.global_position - pest.global_position).length() < pest.spot_range)
	check("setup: the box was in its sight all the while", in_sight == FPS, "%d frames" % in_sight)
	check("then it leaves the box, and a package beside it, alone", noticed == 0 and _is_whole(box),
			"noticed for %d frames, state %d" % [noticed, pest.state()])


func _is_whole(box: Package) -> bool:
	return is_instance_valid(box) and box.is_open_box() and box.count == HELD \
			and box.item == load(LAMP) and box.eat_progress() == 0.0


func _says(box: Package) -> String:
	if not is_instance_valid(box):
		return "gone"
	return "open %s, %d of %s, loose %.2f s" % [box.is_open_box(), box.count, box.item, box.loose_time()]


## Clears the last world and builds a new one with a pest at the origin,
## facing east.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	world = make_world()
	pest = add_scene(PEST_SCENE, Vector3.ZERO, world) as Pest
	pest.start(PackedVector3Array([Vector3.ZERO]), PackedVector3Array(), true)
	pest.global_rotation = Vector3(0, atan2(-1.0, 0.0), 0)
	await wait_frames(2)


func _add_package(at: Vector3) -> Package:
	var package := add_scene(PACKAGE_SCENE, at, world) as Package
	package.lifetime = 0.0
	return package


## An open box holding HELD lamps.
func _add_open_box(at: Vector3) -> Package:
	var box := _add_package(at)
	box.open = true
	for i in HELD:
		box.take_in(load(LAMP) as DeliveryItem)
	return box
