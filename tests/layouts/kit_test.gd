extends GameTest
## The layout kit's walls and gates: a hedge stops an elf walking at it, a
## package lobbed over it clears it and lands past it, the board thief hops
## it, a resized hedge rebuilds its shape, and a gate between two hedges
## swings open for a nearby elf, closes when it leaves, and lets it walk
## through the gap while the hedges either side still block.
## Each part builds its own world: a flat floor and the pieces it needs. With
## no camera, an elf's "up" input walks it along -Z.

const HEDGE_SCENE := "res://world/neighbourhood/hedge.tscn"
const FENCE_RUN_SCENE := "res://world/neighbourhood/fence_run.tscn"
const PATH_SCENE := "res://world/neighbourhood/path_strip.tscn"
const GATE_SCENE := "res://world/neighbourhood/gate.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const THIEF_SCENE := "res://entities/hazards/board_thief/board_thief.tscn"
const ELF_RADIUS := 0.32  # the elf's capsule (elf.tscn)

var world: Node3D


func run() -> void:
	await _pieces_load()
	await _hedge_stops_an_elf()
	await _package_lobs_over_a_hedge()
	await _thief_hops_a_hedge()
	await _hedge_resizes()
	await _gate_swings()
	await _walk_through_a_gate()


func _pieces_load() -> void:
	await _build_world()
	var hedge := _add_wall(HEDGE_SCENE, Vector3.ZERO)
	var fence := _add_wall(FENCE_RUN_SCENE, Vector3(0, 0, 3))
	var strip: PathStrip = (load(PATH_SCENE) as PackedScene).instantiate()
	world.add_child(strip)
	await wait_frames(2)
	check("hedge is on the fences layer only", hedge.collision_layer == LayoutWall.FENCE_LAYER,
			"layer %d" % hedge.collision_layer)
	var size := (hedge.get_shape().shape as BoxShape3D).size
	check("hedge's box matches its exports", size.is_equal_approx(Vector3(hedge.length, hedge.height, hedge.thickness)),
			"%s" % size)
	check("fence run is lower and thinner than a hedge", fence.height < hedge.height and fence.thickness < hedge.thickness
			and fence.collision_layer == LayoutWall.FENCE_LAYER, "%.2f x %.2f" % [fence.height, fence.thickness])
	var plane := strip.mesh as PlaneMesh
	check("path strip has a plane of its size and no collision", plane != null
			and plane.size.is_equal_approx(Vector2(strip.width, strip.length))
			and strip.find_children("*", "CollisionObject3D", true, false).is_empty())


## An elf walking straight at a hedge stops against its near face.
func _hedge_stops_an_elf() -> void:
	await _build_world()
	var hedge := _add_wall(HEDGE_SCENE, Vector3(0, 0, -3))
	var elf := _add_elf(Vector3.ZERO)
	await wait_frames(2)
	elf.touch_move = Vector2(0, -1)
	var near_face := hedge.position.z + hedge.thickness * 0.5
	var furthest := INF
	for i in 60 * 3:
		await wait_frames(1)
		furthest = minf(furthest, elf.global_position.z)
	elf.touch_move = Vector2.ZERO
	check("elf walking at a hedge never gets past its near face", furthest > near_face,
			"reached z %.2f, face at %.2f" % [furthest, near_face])
	check("it stops right against the hedge", absf(furthest - (near_face + ELF_RADIUS)) < 0.1,
			"stopped at z %.2f, expected about %.2f" % [furthest, near_face + ELF_RADIUS])


## A lob from 2 m before a hedge to 3 m past it lands past it, and its arc
## clears the hedge's top.
func _package_lobs_over_a_hedge() -> void:
	await _build_world()
	var hedge := _add_wall(HEDGE_SCENE, Vector3.ZERO)
	var thrower: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	var angle := thrower.throw_angle
	thrower.free()
	await wait_frames(2)
	var origin := Vector3(0, 1.0, 2.0)
	var aim := Vector3(0, 0, -3.0)
	var gravity := ThrowArc.default_gravity()
	var velocity := ThrowArc.launch_velocity(Vector3.FORWARD, absf(aim.z - origin.z), angle, Vector3.ZERO,
			gravity, origin.y)
	# The same arc traced against the fences layer: no hit means it passes over.
	var space := world.get_world_3d().direct_space_state
	var over := ThrowArc.trace(space, origin, velocity, gravity, LayoutWall.FENCE_LAYER, [], 4.0, 1.0 / 60.0)
	check("a lob's arc clears the hedge's top", over.is_empty(),
			"hits it at %s" % (over.get("position", Vector3.ZERO) as Vector3))
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	world.add_child(package)
	var landing := {}
	# Lambdas capture locals by value: fill the dictionary rather than replace it.
	package.landed.connect(func(at: Vector3, collider: Object) -> void:
		landing.at = at
		landing.collider = collider)
	package.launch(origin, velocity)
	for i in 60 * 3:
		await wait_frames(1)
		if not landing.is_empty():
			break
	var far_face := hedge.position.z - hedge.thickness * 0.5
	var at: Vector3 = landing.get("at", Vector3.INF)
	check("the package lands past the hedge, near its aim", not landing.is_empty() and at.z < far_face
			and at.distance_to(aim) < 0.3 and landing.collider != hedge, "landed at %s" % at)


## The board thief walking in across a hedge hops it.
func _thief_hops_a_hedge() -> void:
	await _build_world()
	var hedge := _add_wall(HEDGE_SCENE, Vector3(5, 0, 0))
	hedge.rotation.y = PI * 0.5  # across the thief's way in, along -X
	await wait_frames(2)
	var thief: BoardThief = (load(THIEF_SCENE) as PackedScene).instantiate()
	thief.takes_loose = true  # Steals loose boxes as before the raider.
	world.add_child(thief)
	thief.start(Vector3(9, 0, 0), Vector3(1, 0, 0), Rect2(-4, -4, 8, 8))
	var visual := thief.get_node(^"Visual") as Node3D
	var highest := -INF
	var passed := false
	for i in 60 * 4:
		await wait_frames(1)
		if not is_instance_valid(thief):
			break
		if thief.global_position.x < hedge.position.x - 1.0:
			passed = true
			break
		if absf(thief.global_position.x - hedge.position.x) < 1.0:
			highest = maxf(highest, visual.position.y)
	check("the thief gets past the hedge", passed)
	check("it hops as it crosses the hedge", highest > 0.1, "%.2f m up" % highest)


## Changing a hedge's exports rebuilds its box.
func _hedge_resizes() -> void:
	await _build_world()
	var hedge := _add_wall(HEDGE_SCENE, Vector3.ZERO)
	await wait_frames(2)
	hedge.length = 5.0
	hedge.height = 1.2
	await wait_frames(2)
	var size := (hedge.get_shape().shape as BoxShape3D).size
	check("a resized hedge's box follows", size.is_equal_approx(Vector3(5.0, 1.2, hedge.thickness)), "%s" % size)
	check("only its mesh and one shape after the rebuild", hedge.get_child_count(true) == 2,
			"%d children" % hedge.get_child_count(true))


## A gate opens over swing_time with an elf within open_range and closes once
## it's gone.
func _gate_swings() -> void:
	await _build_world()
	var gate := _add_gate(Vector3.ZERO)
	var elf := _add_elf(Vector3(0, 0, gate.open_range + 3.0))
	await wait_seconds(0.5)
	check("closed with no elf near", gate.open_amount() == 0.0 and is_zero_approx(gate.get_hinge().rotation.y),
			"%.2f open" % gate.open_amount())
	check("its posts are on the fences layer", gate.get_posts().collision_layer == LayoutWall.FENCE_LAYER)
	elf.global_position = Vector3(0, 0, gate.open_range * 0.8)
	await wait_seconds(gate.swing_time * 0.5)
	check("half way through swing_time it's opening", gate.open_amount() > 0.2 and gate.open_amount() < 0.8,
			"%.2f open" % gate.open_amount())
	await wait_seconds(gate.swing_time * 0.5 + 0.1)
	check("open (90°) with an elf within open_range", is_equal_approx(gate.open_amount(), 1.0)
			and is_equal_approx(absf(gate.get_hinge().rotation.y), PI * 0.5),
			"%.2f open, %.1f°" % [gate.open_amount(), rad_to_deg(gate.get_hinge().rotation.y)])
	elf.global_position = Vector3(0, 0, gate.open_range + 1.0)
	await wait_seconds(gate.swing_time + 0.1)
	check("closed again once the elf has left", gate.open_amount() == 0.0, "%.2f open" % gate.open_amount())


## With hedges either side of a gate, an elf walks through the gap; one
## walking at a hedge beside it is stopped.
func _walk_through_a_gate() -> void:
	await _build_world()
	var gate := _add_gate(Vector3.ZERO)
	var post := LayoutGate.POST_SIZE
	var hedges: Array[LayoutWall] = []
	for sign_x: float in [-1.0, 1.0]:
		var hedge := _add_wall(HEDGE_SCENE, Vector3.ZERO)
		hedge.position.x = sign_x * (gate.width * 0.5 + post + hedge.length * 0.5)
		hedges.append(hedge)
	var through := _add_elf(Vector3(0, 0, 3))
	var blocked := _add_elf(Vector3(hedges[1].position.x, 0, 3))
	await wait_frames(2)
	through.touch_move = Vector2(0, -1)
	blocked.touch_move = Vector2(0, -1)
	await wait_seconds(3.0)
	check("an elf walks through the gate's gap", through.global_position.z < -1.0,
			"at z %.2f" % through.global_position.z)
	check("one walking at the hedge beside it is stopped",
			blocked.global_position.z > hedges[1].position.z + hedges[1].thickness * 0.5,
			"at z %.2f" % blocked.global_position.z)


func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	await wait_frames(2)


func _add_wall(path: String, at: Vector3) -> LayoutWall:
	var wall: LayoutWall = (load(path) as PackedScene).instantiate()
	wall.position = at
	world.add_child(wall)
	return wall


func _add_gate(at: Vector3) -> LayoutGate:
	var gate: LayoutGate = (load(GATE_SCENE) as PackedScene).instantiate()
	gate.position = at
	world.add_child(gate)
	return gate


func _add_elf(at: Vector3) -> Elf:
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = at
	world.add_child(elf)
	return elf
