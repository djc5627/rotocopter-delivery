extends GameTest
## A pest on the greybox board (its first layout, Split): it patrols a square
## route point by point; spots an elf carrying a package within spot_range but
## never an empty-handed one; prefers a loose box over a carrier at the same
## distance (bait_bonus); loses track when its carrier walks into the post
## office and walks back to its route; and never steps into a safe zone grown
## by safe_margin, even chasing a carrier whose straight line crosses a yard.
##
## The day is held in its countdown (BoardDay off) and the thief spawner is
## off, so no customers or thieves come. The board's elves are borrowed: Elf1
## as the carrier, Elf2 left empty-handed in the post office.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## Open street on Split, between the post office's front and the creeks.
const SQUARE: Array[Vector3] = [Vector3(-2.5, 0, -2.3), Vector3(1.5, 0, -2.3),
		Vector3(1.5, 0, -0.6), Vector3(-2.5, 0, -0.6)]
## Inside the post office room.
const INSIDE := Vector3(0, 0, -6)
## The distance, in m, the spotting tests put targets at.
const NEAR := 4.0

var level: Node
var elf: Elf
var other_elf: Elf
var pest: Pest


func run() -> void:
	RunState.reset()
	level = load_level(LEVEL)
	remove_thieves()
	await wait_frames(3)
	for node in level.find_children("*", "BoardDay", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node in level.find_children("*", "ThiefSpawner", true, false):
		(node as ThiefSpawner).enabled = false
	var elves: Array[Elf] = []
	for node in get_nodes_in_group(&"players"):
		if node is Elf:
			elves.append(node)
	elves.sort_custom(func(a: Elf, b: Elf) -> bool: return a.player_index < b.player_index)
	check("the board has two elves", elves.size() == 2, "found %d" % elves.size())
	if elves.size() < 2:
		return
	elf = elves[0]
	other_elf = elves[1]
	other_elf.global_position = INSIDE + Vector3(2, 0, 0)

	_scene_parts()
	await _patrol()
	await _empty_hands()
	await _bait()
	await _lose_track()
	await _safe_edge()
	await _leave()


func _scene_parts() -> void:
	var fresh: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	var zone := fresh.get_node_or_null("BonkZone") as Area3D
	check("its BonkZone is on layer 16 and hits nothing itself", zone != null
			and zone.collision_layer == Character.CHARACTER_LAYER and zone.collision_mask == 0)
	check("from_collider finds it from its BonkZone or itself", Pest.from_collider(zone) == fresh
			and Pest.from_collider(fresh) == fresh and Pest.from_collider(elf) == null)
	check("it has the parts the later steps use", fresh.get_node_or_null("Visual/HeldPackage") != null
			and fresh.get_node_or_null("Shout") is Label3D and fresh.get_node_or_null("Visual/EyeLeft") != null)
	fresh.free()


## Walks the square from its first point: every point is reached, in order,
## and round again to the first.
func _patrol() -> void:
	var route := PackedVector3Array(SQUARE)
	for point in route:
		check("route point %s is clear of safe zones" % point, not SafeZones.contains(self, point, 0.5))
	_start_pest(route, PackedVector3Array([route[0]]))
	await wait_frames(2)
	check("it starts at its edge and patrols", pest.global_position.distance_to(route[0]) < 0.3
			and pest.is_active() and pest.state() == Pest.State.PATROLLING, "state %d at %s"
			% [pest.state(), pest.global_position])
	var visits: Array[int] = []
	var perimeter := 0.0
	for i in route.size():
		perimeter += route[i].distance_to(route[(i + 1) % route.size()])
	# Round once and back to the first point, but not on to the second.
	var frames := ceili((perimeter / pest.patrol_speed + 1.0) * FPS)
	var last := pest.global_position
	var still := 0
	for i in frames:
		await wait_frames(1)
		for p in route.size():
			if _flat(pest.global_position - route[p]).length() < 0.05 and (visits.is_empty() or visits[-1] != p):
				visits.append(p)
		still = still + 1 if pest.global_position.is_equal_approx(last) else 0
		last = pest.global_position
		if still > 10:
			break
	check("visits every point in order, then the first again", visits == [0, 1, 2, 3, 0]
			or visits == [1, 2, 3, 0], "visited %s" % [visits])
	check("never stops on the way", still <= 10, "still for %d frames" % still)
	check("never had a target", pest.target() == null)


## An empty-handed elf at NEAR m isn't a target; the same elf carrying is.
func _empty_hands() -> void:
	_start_pest(PackedVector3Array([Vector3(1.5, 0, -1.5), Vector3(2.5, 0, -1.5)]), PackedVector3Array())
	await wait_frames(2)
	pest.global_position = Vector3(1.5, 0, -1.5)
	elf.global_position = Vector3(1.5 - NEAR, 0, -1.5)
	await wait_frames(5)
	var gap := _flat(elf.global_position - pest.global_position).length()
	check("an empty-handed elf within spot_range isn't a target", pest.target() == null
			and gap < pest.spot_range, "target %s, %.2f m away" % [pest.target(), gap])
	var box := _add_package()
	elf._pick_up(box)
	await wait_frames(3)
	check("the same elf carrying a box is", pest.target() == elf
			and pest.state() == Pest.State.CHASING, "target %s, state %d" % [pest.target(), pest.state()])
	var before := _flat(elf.global_position - pest.global_position).length()
	await wait_seconds(0.5)
	var after := _flat(elf.global_position - pest.global_position).length()
	check("and it goes after it at chase_speed", absf(before - after - pest.chase_speed * 0.5) < 0.15,
			"%.2f m closer in 0.5 s" % (before - after))


## A carrier 0.5 m nearer than NEAR and a loose box 0.5 m farther, on opposite
## sides: within bait_bonus of each other, so the box wins.
func _bait() -> void:
	_start_pest(PackedVector3Array([Vector3(-0.5, 0, -1.5)]), PackedVector3Array())
	await wait_frames(2)
	pest.global_position = Vector3(-0.5, 0, -1.5)
	_carry()
	elf.global_position = pest.global_position + Vector3(NEAR - 0.5, 0, 0)
	var loose := _add_loose(pest.global_position + Vector3(-NEAR - 0.5, 0.3, 0))
	await wait_frames(3)
	check("the carrier would be a target", elf.is_carrying() and elf.carried_package() != loose)
	check("with a loose box as near, it goes for the box", pest.target() == loose,
			"target %s" % pest.target())
	loose.free()
	await wait_frames(2)
	check("with the box gone, it goes for the carrier", pest.target() == elf, "target %s" % pest.target())


## Chasing a carrier, which is then put inside the post office: it loses track
## and heads back to its route.
func _lose_track() -> void:
	# Clear of Bystander2, at (4, -1.8), by more than avoid_range.
	var route := PackedVector3Array([Vector3(3.0, 0, -0.8), Vector3(5.0, 0, -0.8)])
	_start_pest(route, PackedVector3Array())
	await wait_frames(2)
	_carry()
	elf.global_position = route[0] + Vector3(-NEAR, 0, 0)
	await wait_frames(3)
	check("it chases the carrier", pest.target() == elf and pest.state() == Pest.State.CHASING,
			"state %d" % pest.state())
	await wait_seconds(0.8)
	var off_route := _to_route(route)
	check("and has left its route", off_route > 0.5, "%.2f m from it" % off_route)
	elf.global_position = INSIDE
	await wait_frames(3)
	check("its carrier in the post office, it loses track", pest.target() == null
			and pest.state() == Pest.State.PATROLLING, "target %s, state %d" % [pest.target(), pest.state()])
	await wait_seconds(0.5)
	var back := _to_route(route)
	check("and walks back toward its route", off_route - back > pest.patrol_speed * 0.4,
			"%.2f m from it, was %.2f m" % [back, off_route])


## A carrier beside a yard, the pest on the other side of it: the straight line
## crosses the yard, so it presses up against the yard's edge and never in.
func _safe_edge() -> void:
	var home := level.find_child("Home1", true, false) as GreyboxHome
	check("Split has Home1 with a yard", home != null and home.has_yard)
	if home == null:
		return
	var side := home.global_basis.x.normalized()
	var facing := home.global_basis.z.normalized()
	var mid := home.global_position + facing * home.yard_depth * 0.5
	var half := home.width * 0.5
	var fresh: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	var spot_range := fresh.spot_range
	var lunge_range := fresh.lunge_range
	fresh.free()
	# Far enough past the yard that the pest's stopping point (lunge_range short
	# of the carrier) is past it too, so its straight line runs through it.
	var carrier_out := half + lunge_range + 0.4
	var carrier_at := mid - side * carrier_out
	var pest_at := mid + side * (spot_range - 0.3 - carrier_out)
	check("the carrier stands outside the yard", not SafeZones.contains(self, carrier_at), "at %s" % carrier_at)
	check("the pest starts clear of it", not SafeZones.contains(self, pest_at, 0.5), "at %s" % pest_at)
	_start_pest(PackedVector3Array([pest_at]), PackedVector3Array())
	await wait_frames(2)
	_carry()
	elf.global_position = carrier_at
	await wait_frames(2)
	check("it goes after the carrier", pest.target() == elf, "target %s" % pest.target())
	var entered := 0
	var nearest := INF
	for i in 3 * FPS:
		await wait_frames(1)
		if SafeZones.contains(self, pest.global_position):
			entered += 1
		nearest = minf(nearest, _flat(pest.global_position - mid).length() - half)
	check("it never ends a frame in the yard", entered == 0, "%d frames in it" % entered)
	check("it gets right up to the yard's edge", nearest < pest.safe_margin + 0.15,
			"%.2f m from the fence" % nearest)
	check("and stays out of its safe margin", nearest > pest.safe_margin - 0.05, "%.2f m" % nearest)
	# It slides along the yard's edge and round it rather than stalling there.
	var reached := false
	for i in 6 * FPS:
		await wait_frames(1)
		if not is_instance_valid(pest) or SafeZones.contains(self, pest.global_position):
			break
		if _flat(pest.global_position - elf.global_position).length() <= lunge_range + 0.3:
			reached = true
			break
	check("it slides round the yard to the carrier", reached,
			"%.2f m off" % _flat(pest.global_position - elf.global_position).length())


## Told to leave, it walks to its nearest edge, not the one it came from, and
## is freed there.
func _leave() -> void:
	var edges := PackedVector3Array([Vector3(-1.5, 0, -0.8), Vector3(3.0, 0, -0.8)])
	_start_pest(PackedVector3Array([Vector3(-0.5, 0, -0.8), Vector3(1.8, 0, -0.8)]), edges)
	var gones := [0]
	pest.gone.connect(func() -> void: gones[0] += 1)
	await wait_seconds(1.5)
	check("patrolling before it's told to leave", pest.state() == Pest.State.PATROLLING and pest.is_active(),
			"state %d" % pest.state())
	pest.leave()
	check("leaving, it isn't active", pest.state() == Pest.State.LEAVING and not pest.is_active())
	var last := pest.global_position
	for i in 5 * FPS:
		if gones[0] > 0:
			break
		last = pest.global_position
		await wait_frames(1)
	await wait_frames(2)
	check("gone once, at its nearest edge", gones[0] == 1 and _flat(last - edges[1]).length() < 0.1,
			"%d gone, last at %s" % [gones[0], last])
	check("and freed", not is_instance_valid(pest))


## Frees the last pest and starts a new one on [param route].
func _start_pest(route: PackedVector3Array, edges: PackedVector3Array) -> void:
	if is_instance_valid(pest):
		pest.free()
	_empty_elf()
	pest = (load(PEST_SCENE) as PackedScene).instantiate()
	level.add_child(pest)
	pest.start(route, edges)


## Gives Elf1 a fresh box (freeing any it had).
func _carry() -> void:
	_empty_elf()
	elf._pick_up(_add_package())


## Frees whatever Elf1 carries and parks it in the post office.
func _empty_elf() -> void:
	if elf.is_carrying():
		elf.carried_package().free()
	elf.global_position = INSIDE + Vector3(-2, 0, 0)


func _add_package() -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	level.add_child(package)
	return package


## A package let go at [param at], as if it had just landed there.
func _add_loose(at: Vector3) -> Package:
	var package := _add_package()
	package.global_position = at
	package.release()
	return package


## The pest's flat distance to the nearest point of [param route].
func _to_route(route: PackedVector3Array) -> float:
	var best := INF
	for point in route:
		best = minf(best, _flat(point - pest.global_position).length())
	return best


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
