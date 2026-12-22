extends GameTest
## Customers' looks (CustomerLook): the spawner hands the three out in turn
## without the global generator; head_top() is just over everything they wear;
## the arms reach the hands whatever those are doing; being knocked over and
## getting up puts every part back; a hugged package is held in both hands. A
## bystander keeps its plain body.

const CHARACTER := "res://entities/characters/character.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LOOKS: Array[Character.Look] = [Character.Look.SPROUTS, Character.Look.HAIR, Character.Look.BOWLER]
## The furthest an arm's end may be from its fist, in m.
const REACH_GAP := 0.05
## The most head_top() may be above the highest thing, in m.
const HEAD_ROOM := 0.12

var world: Node3D


func run() -> void:
	world = make_world()
	await wait_frames(1)
	await _check_spawner()
	for look in LOOKS:
		await _check_look(look)
	_check_bystander()


func _check_spawner() -> void:
	for i in 3:
		add_scene(HOME_SCENE, Vector3(-20.0 + i * 20.0, 0, 20), world)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = 2468
	spawner.auto_start = false
	world.add_child(spawner)
	await wait_frames(3)
	var seen := {}
	for customer in spawner.waiting_customers():
		seen[customer.resolved_look()] = true
	check("setup: nobody has come out yet", seen.is_empty())
	spawner.start()
	var customers := spawner.waiting_customers()
	for customer in customers:
		seen[customer.resolved_look()] = true
	check("three customers in a row have three looks", customers.size() == 3 and seen.size() == 3, "%s" % [seen.keys()])

	# The look itself rolls nothing (the Character's own walk and wave do).
	var visual := ((load(CHARACTER) as PackedScene).instantiate() as Character)
	seed(99)
	var expected := randi()
	seed(99)
	CustomerLook.dress(visual.get_node("Visual") as Node3D, Character.Look.HAIR)
	check("dressing leaves the global generator alone", randi() == expected)
	visual.free()
	spawner.free()
	for customer in customers:
		customer.free()


func _check_look(look: Character.Look) -> void:
	var label: String = Character.Look.keys()[look]
	var folk := (load(CHARACTER) as PackedScene).instantiate() as Character
	folk.is_customer = true
	folk.look = look
	folk.routine = Character.Routine.STAND
	world.add_child(folk)
	await wait_seconds(0.5)
	var visual := folk.get_node("Visual") as Node3D
	var worn := folk.get_node("Visual/Body/Look") as CustomerLook

	var highest := _highest(worn)
	var over := folk.head_top().y - highest
	check("%s: head_top() is just over what it wears" % label, over > 0.0 and over < HEAD_ROOM,
			"%.2f m, highest %.2f" % [folk.head_top().y, highest])
	check("%s: its feet are on the ground" % label, absf(_lowest(visual)) < 0.05, "%.3f m" % _lowest(visual))
	check("%s: the arms reach the waving hands" % label, _arm_gap(folk) < REACH_GAP, "%.3f m off" % _arm_gap(folk))
	check("%s: its plain face is gone" % label, not (visual.get_node("EyeL") as Node3D).visible
			and not (visual.get_node("Grin") as Node3D).visible)

	# Down, and up again.
	var before := _places(visual)
	folk.bonk(null, folk.global_position + Vector3.UP, Vector3(6, 0, 0))
	check("%s: setup: knocked down" % label, folk.state == Character.State.DOWN)
	var tilted := false
	var widest := 0.0
	while folk.state == Character.State.DOWN:
		await wait_frames(1)
		if folk.state == Character.State.DOWN:
			tilted = tilted or worn.global_basis.y.angle_to(Vector3.UP) > 0.7
			widest = maxf(widest, _arm_gap(folk))
	check("%s: the whole look tumbles with it" % label, tilted)
	check("%s: the arms stay on while it tumbles" % label, widest < REACH_GAP, "%.3f m off" % widest)
	var up := await until(func() -> bool: return folk.state in [Character.State.RETURNING, Character.State.WALKING], 12.0)
	await wait_seconds(0.5)
	var after := _places(visual)
	var moved := []
	for path: NodePath in before:
		if not after.has(path) or not (after[path] as Transform3D).is_equal_approx(before[path]):
			moved.append(path)
	check("%s: every part is back where it was" % label, moved.is_empty() and up,
			"%s, state %d" % [moved, folk.state])

	# Given its package.
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	world.add_child(package)
	folk.catch(package, folk.global_position + Vector3.UP, Vector3(0, 0, -4))
	await wait_frames(2)
	check("%s: both hands hold the package" % label, _holds(folk, package), _hold_detail(folk, package))
	check("%s: and the arms reach them" % label, _arm_gap(folk) < REACH_GAP, "%.3f m off" % _arm_gap(folk))
	var lifted := await until(func() -> bool: return folk.state == Character.State.LIFTING, 4.0)
	await wait_frames(20)
	check("%s: it still holds it going up on the balloon" % label, lifted and _holds(folk, package), _hold_detail(folk, package))
	check("%s: and its arms still reach" % label, _arm_gap(folk) < REACH_GAP, "%.3f m off" % _arm_gap(folk))
	if is_instance_valid(folk.balloon):
		folk.balloon.free()
	folk.free()
	if is_instance_valid(package):
		package.free()


func _check_bystander() -> void:
	var folk := add_scene(CHARACTER, Vector3.ZERO, world) as Character
	var body := folk.get_node("Visual/Body") as MeshInstance3D
	check("a bystander keeps its plain body and face", body.mesh is CapsuleMesh and body.get_child_count() == 0
			and (folk.get_node("Visual/EyeL") as Node3D).visible and not (folk.get_node("Visual/Fist") as Node3D).visible)


## The part of the character called [param part], wherever its ragdoll has it.
func _part(folk: Character, part: String) -> Node3D:
	return folk.find_child(part, true, false) as Node3D


## How far the worse arm's end is from its fist, in m.
func _arm_gap(folk: Character) -> float:
	var worst := 0.0
	for i in 2:
		var arm := _part(folk, "Arm%d" % i)
		var fist := _part(folk, ["Fist", "FistL"][i])
		if not fist.is_visible_in_tree():
			return INF
		worst = maxf(worst, (arm.global_transform * Vector3.UP).distance_to(fist.global_position))
	return worst


## Each hand is against its own side of the package.
func _holds(folk: Character, package: Package) -> bool:
	for i in 2:
		var at := package.to_local(_part(folk, ["Fist", "FistL"][i]).global_position)
		var outside := absf(at.x) - package.box_size().x * 0.5
		if signf(at.x) != (1.0 if i == 0 else -1.0) or absf(outside) > CustomerLook.HAND_RADIUS + 0.05 \
				or absf(at.z) > package.box_size().z * 0.5 or absf(at.y) > package.box_size().y * 0.5:
			return false
	return true


func _hold_detail(folk: Character, package: Package) -> String:
	return "%s and %s" % [package.to_local(_part(folk, "Fist").global_position),
			package.to_local(_part(folk, "FistL").global_position)]


## Every part's place on the character, but for what waving moves.
func _places(visual: Node3D) -> Dictionary[NodePath, Transform3D]:
	var places: Dictionary[NodePath, Transform3D] = {}
	for node in visual.find_children("*", "Node3D", true, false):
		var path := visual.get_path_to(node)
		if not str(path).begins_with("Fist") and not str(path).contains("Arm"):
			places[path] = (node as Node3D).transform
	return places


func _highest(node: Node) -> float:
	var highest := -INF
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if str(part.name).begins_with("Arm"):
			continue
		for point in _points(part):
			highest = maxf(highest, point.y)
	return highest


func _lowest(node: Node) -> float:
	var lowest := INF
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree():
			for point in _points(part):
				lowest = minf(lowest, point.y)
	return lowest


func _points(part: MeshInstance3D) -> PackedVector3Array:
	if part.mesh == null:
		return PackedVector3Array()
	return part.global_transform * (part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
