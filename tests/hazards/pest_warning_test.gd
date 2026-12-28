extends GameTest
## The warning before a pest's lunge, for a beetle and for the guard: winding up,
## it rears up on its back feet, which stay where they are, its jaws open and its
## whole body glows. All three are gone once it lunges, and after it's beaten or
## loses track part-way through, and once it's up again. Each glows by itself.
##
## A bare world with a fresh elf and pest for each part, the elf in lunge_range.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const GUARD_SCENE := "res://entities/hazards/pest/guard.tscn"
## How far its front lifts at least (degrees), to be seen from the board's camera.
const CLEARLY := 15.0

var world: Node3D
var elf: Elf
var pest: Pest
var visual: Node3D
var jaws: Array[Node3D] = []


func run() -> void:
	await wait_frames(1)
	world = make_world()
	for path: String in [PEST_SCENE, GUARD_SCENE]:
		var kind := path.get_file().get_basename()
		await _lunges(kind, path)
		await _beaten(kind, path)
		await _loses_track(kind, path)
	await _guard_is_heavier()
	await _by_itself()


## The whole wind-up and lunge, watched frame by frame.
func _lunges(kind: String, path: String) -> void:
	await _setup(path)
	check("%s: spotting the elf it's as normal" % kind, pest.state() == Pest.State.ALERTED and _is_normal(), _pose())
	var gap := _jaw_gap()
	var feet := _back_feet()
	await until(func() -> bool: return pest.state() == Pest.State.WINDING_UP, 2.0)
	await wait_seconds(pest.windup_time * 0.5)
	check("%s: halfway through its wind-up its front is up" % kind, pest.state() == Pest.State.WINDING_UP
			and _lift() > CLEARLY, _pose())
	check("%s: its jaws are wide open" % kind, _jaw_gap() > gap * 1.5, "%.2f m apart, %.2f at rest" % [_jaw_gap(), gap])
	# It shakes from side to side.
	var slid := (_back_feet() - feet) * Vector3(0, 1, 1)
	check("%s: its back feet haven't moved" % kind, slid.length() < 0.005, "%s" % slid)
	check("%s: none of it is in the ground" % kind, _lowest() > -0.03, "%.3f m" % _lowest())
	var held := true
	var weakest := INF
	var strongest := 0.0
	var red := true
	var frames := 0
	while pest.state() == Pest.State.WINDING_UP and frames < 5 * FPS:
		held = held and _lift() > CLEARLY
		for mesh in _drawn(pest):
			var strength := _glow(mesh)
			weakest = minf(weakest, strength)
			strongest = maxf(strongest, strength)
			if strength > 0.0:
				var color := (mesh.material_overlay as StandardMaterial3D).albedo_color
				red = red and color.r > 0.8 and color.g < 0.3 and color.b < 0.3
		frames += 1
		await physics_frame
	check("%s: it stays up until it lunges" % kind, held and frames > 10 and pest.state() == Pest.State.LUNGING,
			"%d frames, state %d" % [frames, pest.state()])
	check("%s: all of it glows red, pulsing but never out" % kind, red and weakest > 0.2 and strongest > weakest + 0.1,
			"red %s, %.2f to %.2f" % [red, weakest, strongest])
	await wait_seconds(pest.slam_time)
	await wait_frames(1)
	check("%s: it's slammed down with its jaws shut before the lunge is over" % kind,
			pest.state() == Pest.State.LUNGING and _is_normal(), "state %d, %s" % [pest.state(), _pose()])
	await until(func() -> bool: return pest.state() == Pest.State.RECOVERING, 2.0)
	check("%s: and it's as normal after it" % kind, pest.state() == Pest.State.RECOVERING and _is_normal(), _pose())


## Beaten while it's up, it lies on its back as from anywhere else, and gets up as
## normal.
func _beaten(kind: String, path: String) -> void:
	await _setup(path)
	pest.max_health = 1
	pest.down_time = 1.0
	await _rear_up(kind)
	pest.take_hit(Vector3.RIGHT)
	elf.free()
	elf = null
	await wait_seconds(maxf(pest.fall_time, pest.slam_time) + 0.05)
	# Knocked to the right, facing -Z.
	check("%s: beaten as it winds up, it lies flat, jaws shut and not glowing" % kind, pest.state() == Pest.State.DOWN
			and visual.basis.y.distance_to(Vector3.RIGHT) < 0.01 and _jaws_shut() and not _glows(pest), _pose())
	await until(func() -> bool: return pest.state() != Pest.State.DOWN, 2.0)
	await wait_frames(2)
	check("%s: and it gets up as normal" % kind, pest.is_active() and _is_normal(), _pose())


## Its elf knocked out while it's up.
func _loses_track(kind: String, path: String) -> void:
	await _setup(path)
	await _rear_up(kind)
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.BACK)
	await wait_seconds(pest.slam_time + 0.05)
	check("%s: losing track as it winds up, it's as normal again" % kind, pest.state() == Pest.State.PATROLLING
			and _is_normal(), "state %d, %s" % [pest.state(), _pose()])


## The guard has its own numbers, not the beetle's: slower up, and less far.
func _guard_is_heavier() -> void:
	var lifts: Array[float] = []
	var early: Array[float] = []
	for path: String in [PEST_SCENE, GUARD_SCENE]:
		await _setup(path)
		await until(func() -> bool: return pest.state() == Pest.State.WINDING_UP, 2.0)
		await wait_seconds(0.1)
		var soon := _lift()
		await wait_seconds(pest.windup_time - 0.2)
		lifts.append(_lift())
		early.append(soon / _lift())
	check("the guard lifts less than a beetle, and more slowly", lifts[1] < lifts[0] - 5.0 and early[1] < early[0] - 0.1,
			"%.1f and %.1f degrees, %.2f and %.2f of it after 0.1 s" % [lifts[1], lifts[0], early[1], early[0]])


## Two beetles winding up a moment apart, and one that sees nobody.
func _by_itself() -> void:
	await _setup(PEST_SCENE)
	var other := _new_pest(PEST_SCENE, Vector3.RIGHT * 2.0)
	other.alert_time = pest.alert_time + 0.25
	var calm := _new_pest(PEST_SCENE, Vector3.LEFT * 3.0)
	calm.spot_range = 0.0
	await until(func() -> bool: return other.state() == Pest.State.WINDING_UP, 2.0)
	await wait_seconds(0.1)
	var strengths: Array[float] = [_glow(_drawn(pest)[0]), _glow(_drawn(other)[0])]
	check("two winding up a moment apart each glow by their own amount", pest.state() == Pest.State.WINDING_UP
			and strengths[0] > 0.0 and strengths[1] > 0.0 and absf(strengths[0] - strengths[1]) > 0.02, "%s" % [strengths])
	check("and one that isn't doesn't glow at all", calm.state() == Pest.State.PATROLLING and not _glows(calm))
	pest.max_health = 1
	pest.take_hit(Vector3.FORWARD)
	await wait_seconds(pest.slam_time + 0.05)
	check("beating one leaves the other glowing", not _glows(pest) and other.state() == Pest.State.WINDING_UP
			and _glow(_drawn(other)[0]) > 0.0, "state %d" % other.state())
	other.free()
	calm.free()


## A new pest at the origin, from [param path], facing an elf in its lunge_range to the
## north, two frames after it's sent out.
func _setup(path: String) -> void:
	for node: Node in [elf, pest]:
		if is_instance_valid(node):
			node.free()
	elf = add_scene(ELF_SCENE, Vector3.FORWARD * 2.0, world) as Elf
	pest = _new_pest(path, Vector3.ZERO)
	visual = pest.get_node("Visual") as Node3D
	jaws = [pest.get_node("Visual/Model/JawLeft") as Node3D, pest.get_node("Visual/Model/JawRight") as Node3D]
	await wait_frames(2)


func _new_pest(path: String, at: Vector3) -> Pest:
	var made := add_scene(path, at, world) as Pest
	made.gets_up = true
	made.start(PackedVector3Array([at]), PackedVector3Array(), true)
	return made


## Waits until it's halfway through its wind-up, and reared up.
func _rear_up(kind: String) -> void:
	await until(func() -> bool: return pest.state() == Pest.State.WINDING_UP, 2.0)
	await wait_seconds(pest.windup_time * 0.5)
	check("setup (%s): it's reared up, open and glowing" % kind, pest.state() == Pest.State.WINDING_UP
			and _lift() > CLEARLY and not _jaws_shut() and _glows(pest), _pose())


## How far its front is lifted, in degrees.
func _lift() -> float:
	return rad_to_deg(asin(clampf(-visual.basis.z.normalized().y, -1.0, 1.0)))


## How far apart the tips of its jaws are, in m.
func _jaw_gap() -> float:
	var tips: Array[Vector3] = []
	for jaw in jaws:
		var mesh := jaw.get_node(NodePath(ToyJoin.JOINED)) as MeshInstance3D
		var tip := Vector3.INF
		for point: Vector3 in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if point.z < tip.z:
				tip = point
		tips.append(mesh.global_transform * tip)
	return tips[0].distance_to(tips[1])


func _jaws_shut() -> bool:
	return jaws.all(func(jaw: Node3D) -> bool: return jaw.basis.is_equal_approx(Basis.IDENTITY))


## The point (world) midway between its back feet, from its model's own numbers.
func _back_feet() -> Vector3:
	var model := visual.get_node("Model") as Node3D
	return model.global_transform * Vector3(0, model.FOOT_HEIGHT, model.LEGS[-1] * model.FOOT_SPREAD)


## Its lowest point (world), in m.
func _lowest() -> float:
	var lowest := INF
	for mesh in _drawn(pest):
		for point: Vector3 in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			lowest = minf(lowest, (mesh.global_transform * point).y)
	return lowest


## Standing flat where it is, jaws shut, with nothing over it.
func _is_normal() -> bool:
	return visual.basis.is_equal_approx(Basis.IDENTITY) and flat(visual.position).length() < 0.001 \
			and absf(visual.position.y) <= pest.walk_bob + 0.001 and _jaws_shut() and not _glows(pest)


## Whether anything of [param of] glows.
func _glows(of: Pest) -> bool:
	return _drawn(of).any(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay != null)


## How strong the colour over [param mesh] is: 0 with none.
func _glow(mesh: MeshInstance3D) -> float:
	var over := mesh.material_overlay as StandardMaterial3D
	return over.albedo_color.a if over else 0.0


## The meshes [param of] is drawn with.
func _drawn(of: Pest) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in of.get_node("Visual").find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh:
			found.append(mesh)
	return found


func _pose() -> String:
	return "lift %.1f, at %s, jaws %.2f m apart, glowing %s" % [_lift(), visual.position, _jaw_gap(), _glows(pest)]
