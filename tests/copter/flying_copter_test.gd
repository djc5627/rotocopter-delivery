extends GameTest
## The copter in the air (entities/copter/flying_copter.tscn): no trestles and nothing
## solid, the model for each part's level (a missing one as scrap), a propeller that turns
## clear of the crew's heads, and only who's aboard on it. Parts that come off stay behind
## in the world and come to rest on the ground, and falling apart leaves none in its place.

const COPTER := "res://entities/copter/flying_copter.tscn"
## The trestles' legs reach the ground; the lowest beam is above this (m).
const LEGS_BELOW := 0.35
## The propeller's stick and hub are within this of its middle (m): blades start outside.
const HUB := 0.22
## Blades and hats are compared in rings this wide round the propeller's middle (m).
const RING_WIDTH := 0.06
const PARTS: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]

var world: Node3D


func run() -> void:
	world = make_world()
	await _check_build()
	await _check_spin_and_flip()
	await _check_crew()
	await _check_heads()
	await _check_horn(RunState.PART_SCRAP)
	await _check_horn(RunState.PART_FINE)
	await _check_drop()
	await _check_fall_apart(RunState.PART_SCRAP)
	await _check_fall_apart(RunState.PART_FINE)


## Sounding the horn swings it, not too far however often, and it ends up where it was.
func _check_horn(level: int) -> void:
	var copter := _make(_all(level), [1])
	await wait_frames(2)
	var horn := copter.piece(&"horn")
	var rest := horn.transform
	await wait_frames(5)
	check("level %d: the horn hangs still" % level, horn.transform == rest)
	var most := 0.0
	for i in 60:
		if i % 7 == 0:
			copter.sound_horn()
		await process_frame
		most = maxf(most, horn.basis.get_rotation_quaternion().angle_to(rest.basis.get_rotation_quaternion()))
	check("level %d: it swings, and mashing doesn't throw it round" % level,
			most > 0.2 and most <= copter.horn_most + 0.01, "%.2f rad" % most)
	await wait_seconds(2.0)
	check("level %d: then it's back in its place" % level, horn.transform.is_equal_approx(rest), str(horn.transform))
	copter.free()


func _check_build() -> void:
	var mixed: Dictionary[StringName, int] = {&"wheels": RunState.PART_FINE, &"horn": RunState.PART_SCRAP,
			&"engine": RunState.PART_NONE}
	var copter := _make(mixed, [1, 2])
	await wait_frames(2)
	var frame := _points(copter.piece(FlyingCopter.FRAME))
	check("no trestles, in the joined mesh too", _low(frame) > LEGS_BELOW, "lowest %.2f" % _low(frame))
	check("the propeller is where the copter's own is", copter.piece(&"propeller").global_position
			.is_equal_approx(FlyingCopter.PROPELLER_AT), str(copter.piece(&"propeller").global_position))
	check("the mast reaches up to the propeller", _high(frame) > FlyingCopter.PROPELLER_AT.y - 0.2,
			"%.2f" % _high(frame))
	check("fine wheels, a scrap horn", _shows(copter, &"wheels", RunState.PART_FINE)
			and _shows(copter, &"horn", RunState.PART_SCRAP))
	check("missing ones are scrap", _shows(copter, &"engine", RunState.PART_SCRAP)
			and _shows(copter, &"propeller", RunState.PART_SCRAP))
	check("nothing solid", copter.find_children("*", "CollisionObject3D", true, false).is_empty())
	check("nobody aboard is a player", get_nodes_in_group(&"players").is_empty())
	copter.setup(_all(RunState.PART_FINE), [1])
	await wait_frames(1)
	check("set up again: a new copter", PARTS.all(func(id: StringName) -> bool:
			return _shows(copter, id, RunState.PART_FINE)) and _figures(copter).size() == 1)
	copter.free()


func _check_spin_and_flip() -> void:
	var copter := _make(_all(RunState.PART_SCRAP), [1, 2])
	await wait_frames(2)
	var others: Array[Node3D] = [copter.crew_figure(1), copter.crew_figure(2)]
	for id: StringName in [&"wheels", &"engine", &"horn", FlyingCopter.FRAME]:
		others.append(copter.piece(id))
	var before: Array[Transform3D] = []
	for node in others:
		before.append(node.global_transform)
	var propeller := copter.piece(&"propeller")
	var start := propeller.global_transform
	await wait_frames(5)
	check("no spin: the propeller is still", propeller.global_transform.is_equal_approx(start))
	copter.spin = 1.0
	await wait_seconds(0.25)
	var turned := absf(propeller.global_basis.x.signed_angle_to(start.basis.x, Vector3.UP))
	check("one turn a second: a quarter in 0.25 s", absf(turned - PI / 2.0) < 0.15, "%.2f" % turned)
	check("it stays in its place", propeller.global_position.is_equal_approx(start.origin))
	var same := true
	for i in others.size():
		same = same and others[i].global_transform.is_equal_approx(before[i])
	check("nothing else turns", same)

	copter.flip_umbrella(true)
	check("flipped: upside down, in its place", propeller.global_basis.y.y < -0.99
			and propeller.global_position.is_equal_approx(start.origin))
	copter.flip_umbrella(false)
	check("flipped back", propeller.global_basis.y.y > 0.99)
	copter.setup(_all(RunState.PART_FINE), [1])
	copter.flip_umbrella(true)
	check("a fine one doesn't flip", copter.piece(&"propeller").global_basis.y.y > 0.99)
	copter.free()


func _check_crew() -> void:
	var copter := _make(_all(RunState.PART_FINE), [2])
	await wait_frames(2)
	var alone := copter.crew_figure(2)
	check("alone: in the front seat, the tail empty", _figures(copter).size() == 1
			and alone.position.is_equal_approx(FlyingCopter.SEATS[0]))
	check("alone: in their own colour", _hat(alone).color == FlyingCopter.HATS[1])
	copter.hop(1)
	copter.pose(1, ElfFigure.Pose.UP)
	check("someone not aboard does nothing", not alone.is_hopping()
			and alone.current_pose() == ElfFigure.Pose.SIT)
	copter.free()

	# In the order they first played, not of their seats.
	copter = _make(_all(RunState.PART_FINE), [2, 1])
	await wait_frames(2)
	var first := copter.crew_figure(1)
	var second := copter.crew_figure(2)
	check("two: seat and tail", first.position.is_equal_approx(FlyingCopter.SEATS[0])
			and second.position.is_equal_approx(FlyingCopter.SEATS[1]))
	check("two: player 1's hat and player 2's", _hat(first).color == FlyingCopter.HATS[0]
			and _hat(second).color == FlyingCopter.HATS[1])
	check("sitting: hands down", _hands_up(first) == 0)
	copter.pose(1, ElfFigure.Pose.WAVE)
	check("waving: one hand up, only theirs", _hands_up(first) == 1 and _hands_up(second) == 0)
	copter.pose(1, ElfFigure.Pose.UP)
	check("both hands up", _hands_up(first) == 2)
	copter.pose(1, ElfFigure.Pose.WAVE)
	var hat := _hat(first).global_position.y
	copter.hop(1)
	await wait_seconds(first.hop_time * 0.5)
	check("a hop: up, with both hands up", _hat(first).global_position.y > hat + 0.2
			and _hands_up(first) == 2 and not second.is_hopping())
	await wait_seconds(first.hop_time * 0.5 + 0.05)
	check("down again, in the pose from before", absf(_hat(first).global_position.y - hat) < 0.001
			and _hands_up(first) == 1)

	copter.position = Vector3(3, 2, 0)
	copter.rotation.z = 0.2
	var place := first.global_transform
	var off := copter.take_crew_off()
	check("taken off: both, by player", off.size() == 2 and off[1] == first and off[2] == second)
	check("the copter's parent has them, where they were", first.get_parent() == world
			and first.global_transform.is_equal_approx(place))
	copter.position.x += 5.0
	check("they don't go with the copter", first.global_transform.is_equal_approx(place))
	copter.soot()
	check("sooty off the copter too", _is_sooty(first) and _is_sooty(second))
	var clean := ElfFigure.new()
	world.add_child(clean)
	check("another elf stays clean", not _is_sooty(clean))
	for figure: Node in [first, second, clean, copter]:
		figure.free()


## However the blades are turned, sitting and through a hop: each corner of a hat is under
## the lowest the propeller gets that far from its middle.
func _check_heads() -> void:
	for level: int in [RunState.PART_SCRAP, RunState.PART_FINE]:
		var copter := _make(_all(level), [1, 2])
		await wait_frames(2)
		var propeller := copter.piece(&"propeller")
		var middle := propeller.global_position
		for flipped: bool in [false, true]:
			copter.flip_umbrella(flipped)
			var blades: Dictionary[int, float] = {}
			for point in _points(propeller):
				var ring := _ring(point, middle)
				blades[ring] = minf(blades.get(ring, INF), point.y)
			_fill_gaps(blades)
			copter.hop(1)
			copter.hop(2)
			var room := INF
			for i in ceili(copter.crew_figure(1).hop_time * FPS):
				await wait_frames(1)
				for player: int in [1, 2]:
					for point in _points(_hat(copter.crew_figure(player))):
						var ring := _ring(point, middle)
						if ring * RING_WIDTH >= HUB and blades.has(ring):
							room = minf(room, blades[ring] - point.y)
			await wait_seconds(0.1)
			check("level %d%s: a hop stays under the blades" % [level, ", flipped" if flipped else ""],
					room > 0.0 and room < 1.0, "%.2f m to spare" % room)
		copter.free()


## A long flat blade has corners only near its ends: each ring between without any gets the
## lower of the nearest ones either side.
func _fill_gaps(blades: Dictionary[int, float]) -> void:
	var rings := blades.keys()
	rings.sort()
	for i in rings.size() - 1:
		for ring in range(rings[i] + 1, rings[i + 1]):
			blades[ring] = minf(blades[rings[i]], blades[rings[i + 1]])


func _check_drop() -> void:
	const GROUND := -1.5
	for id in PARTS:
		var copter := _make(_all(RunState.PART_SCRAP), [1])
		copter.ground_y = GROUND
		copter.position.y = 0.5
		copter.rotation.z = 0.3
		copter.flip_umbrella(true)
		copter.spin = 3.0
		await wait_frames(4)
		var model := copter.piece(id)
		var from := model.global_position
		copter.drop_part(id)
		check("%s: leaves from its place" % id, copter.is_loose(id)
				and model.global_position.distance_to(from) < 0.01)
		check("%s: only that one" % id, PARTS.all(func(other: StringName) -> bool:
				return copter.is_loose(other) == (other == id)))
		await wait_seconds(0.3)
		var flying := model.global_position
		copter.position.x -= 20.0
		await wait_frames(1)
		check("%s: stays behind when the copter flies on" % id,
				model.global_position.distance_to(flying) < 0.5)
		var lowest := INF
		for i in 5 * FPS:
			if copter.is_settled():
				break
			await wait_frames(1)
			lowest = minf(lowest, _low(_points(model)))
		check("%s: never under the ground" % id, lowest > GROUND - 0.01, "%.3f" % lowest)
		var at := model.global_transform
		copter.drop_part(id)
		await wait_seconds(0.3)
		check("%s: at rest on the ground" % id, copter.is_settled() and model.global_transform.is_equal_approx(at)
				and absf(_low(_points(model)) - GROUND) < 0.01, "%.3f" % _low(_points(model)))
		copter.free()


func _check_fall_apart(level: int) -> void:
	var copter := _make(_all(level), [])
	await wait_frames(2)
	copter.drop_part(&"horn")
	await wait_seconds(0.2)
	var horn := copter.piece(&"horn").global_position
	var all := PARTS.duplicate()
	all.append(FlyingCopter.FRAME)
	var places: Dictionary[StringName, Vector3] = {}
	for id in all:
		places[id] = copter.piece(id).global_position
	copter.fall_apart(1.35)
	check("level %d: one off already isn't thrown again" % level,
			copter.piece(&"horn").global_position.is_equal_approx(horn))
	check("level %d: it isn't settled at once" % level, not copter.is_settled())
	check("level %d: all of it comes to rest" % level, await until(copter.is_settled, 6.0))
	for id in all:
		var model := copter.piece(id)
		check("level %d: %s is out of its place, on the ground" % [level, id], copter.is_loose(id)
				and model.global_position.distance_to(places[id]) > 0.2
				and absf(_low(_points(model))) < 0.01, "moved %.2f, lowest %.3f" % [
				model.global_position.distance_to(places[id]), _low(_points(model))])
	copter.free()


func _make(levels: Dictionary[StringName, int], crew: Array[int]) -> FlyingCopter:
	var copter := add_scene(COPTER, Vector3.ZERO, world) as FlyingCopter
	copter.setup(levels, crew)
	return copter


func _all(level: int) -> Dictionary[StringName, int]:
	var levels: Dictionary[StringName, int] = {}
	for id in PARTS:
		levels[id] = level
	return levels


func _shows(copter: FlyingCopter, id: StringName, level: int) -> bool:
	return copter.piece(id).scene_file_path == CopterBook.book().part(id).model_at(level).resource_path


func _figures(copter: FlyingCopter) -> Array[Node]:
	return copter.get_children().filter(func(node: Node) -> bool: return node is ElfFigure)


func _hat(figure: ElfFigure) -> ToyPart:
	return figure.find_child("Hat", true, false) as ToyPart


func _hands_up(figure: ElfFigure) -> int:
	return ["HandL", "HandR"].filter(func(hand: String) -> bool:
			return (figure.find_child(hand, true, false) as Node3D).position.y > 1.0).size()


## Whether everything drawn of it is covered.
func _is_sooty(figure: ElfFigure) -> bool:
	return figure.find_children("*", "MeshInstance3D", true, false).all(func(mesh: MeshInstance3D) -> bool:
			return mesh.material_overlay != null)


## Every corner of what's drawn of [param node] and under it, in the world.
func _points(node: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh:
			var corners: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			points.append_array(mesh.global_transform * corners)
	return points


func _ring(point: Vector3, middle: Vector3) -> int:
	return floori(Vector2(point.x - middle.x, point.z - middle.z).length() / RING_WIDTH)


func _low(points: PackedVector3Array) -> float:
	var low := INF
	for point in points:
		low = minf(low, point.y)
	return low


func _high(points: PackedVector3Array) -> float:
	var high := -INF
	for point in points:
		high = maxf(high, point.y)
	return high
