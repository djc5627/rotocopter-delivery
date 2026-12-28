extends GameTest
## What a hit on a pest looks like, for a beetle and for the guard: all of it, and only
## it, goes white for hit_flash_time, over the red of a wind-up, and it's squashed. A
## beetle holds still for hit_hold_time before it's shoved the whole stagger_distance,
## with its daze no longer for it; the guard, and anything winding up, isn't held. The
## last hit does the same before it tips over, in no more time than before. Each knocks
## up dust, which outlives the pest and is gone within a second.
##
## A bare world with fresh pests for each part, hit by calling take_hit.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const GUARD_SCENE := "res://entities/hazards/pest/guard.tscn"
## Not along an axis or the way it faces.
const WAY := Vector3(0.6, 0, 0.8)

var world: Node3D
var elf: Elf
var pest: Pest
var visual: Node3D


func run() -> void:
	await wait_frames(1)
	world = make_world()
	for path: String in [PEST_SCENE, GUARD_SCENE]:
		var kind := path.get_file().get_basename()
		await _flashes(kind, path)
		await _winding_up(kind, path)
		await _last_hit(kind, path)
		await _dust(kind, path)
	await _held_then_shoved()
	await _guard_stays_put()


## Hit beside another that isn't.
func _flashes(kind: String, path: String) -> void:
	await _setup(path)
	var other := _new_pest(path, Vector3.RIGHT * 4.0)
	await wait_frames(2)
	check("setup (%s): nothing over it before" % kind, _strongest(pest) == 0.0)
	pest.take_hit(WAY)
	await wait_frames(2)
	check("%s: a hit turns all of it white, eyes and jaws too" % kind, _is_white(pest)
			and _covered(pest, ["EyeLeft", "EyeRight", "JawLeft", "JawRight"]), _look(pest))
	check("%s: but not the one beside it" % kind, _strongest(other) == 0.0, _look(other))
	check("%s: and squashes it" % kind, is_equal_approx(visual.basis.y.length(), 1.0 - pest.hit_squash),
			"%.2f high" % visual.basis.y.length())
	await wait_seconds(pest.hit_flash_time)
	check("%s: the white is gone after hit_flash_time" % kind, _strongest(pest) == 0.0, _look(pest))
	await wait_seconds(pest.hit_hold_time + pest.hit_squash_time)
	check("%s: and so is the squash" % kind, visual.basis.is_equal_approx(Basis.IDENTITY), "%s" % visual.basis)
	other.free()


## Hit halfway through its wind-up: white, then red again, and it lunges no later.
func _winding_up(kind: String, path: String) -> void:
	var took: Array[int] = []
	for hit: bool in [false, true]:
		await _setup(path)
		elf = add_scene(ELF_SCENE, Vector3.FORWARD * 2.0, world) as Elf
		var winding := await until(func() -> bool: return pest.state() == Pest.State.WINDING_UP, 2.0)
		check("setup (%s): it winds up" % kind, winding)
		var half := roundi(pest.windup_time * 0.5 * FPS)
		await wait_frames(half)
		var at := pest.global_position
		var frames := half
		if hit:
			check("setup (%s): it's red" % kind, _is_red(pest), _look(pest))
			pest.take_hit(WAY)
			await wait_frames(2)
			check("%s: hit as it winds up, it goes white" % kind, _is_white(pest), _look(pest))
			await wait_seconds(pest.hit_flash_time)
			check("%s: then red again, where it was" % kind, pest.state() == Pest.State.WINDING_UP and _is_red(pest)
					and pest.global_position.is_equal_approx(at), "%s, moved %s" % [_look(pest), pest.global_position - at])
			frames += 2 + ceili(pest.hit_flash_time * FPS)
		while pest.state() == Pest.State.WINDING_UP and frames < 5 * FPS:
			frames += 1
			await physics_frame
		check("setup (%s): it lunged" % kind, pest.state() == Pest.State.LUNGING, "state %d" % pest.state())
		took.append(frames)
	check("%s: a hit doesn't hold its lunge up" % kind, absi(took[1] - took[0]) <= 1, "%s frames" % [took])


## The hit that beats it.
func _last_hit(kind: String, path: String) -> void:
	await _setup(path)
	pest.max_health = 1
	pest.down_time = 1.0
	var knocks: Array[bool] = []
	pest.knocked_down.connect(func(_at: Vector3, by_throw: bool) -> void: knocks.append(by_throw))
	pest.take_hit(WAY)
	await wait_seconds(pest.hit_hold_time - 1.0 / FPS)
	check("%s: the last hit turns it white, squashed and still upright" % kind, pest.state() == Pest.State.DOWN
			and _is_white(pest) and visual.basis.y.angle_to(Vector3.UP) < 0.001
			and is_equal_approx(visual.basis.y.length(), 1.0 - pest.hit_squash),
			"state %d, %s, up %s" % [pest.state(), _look(pest), visual.basis.y])
	check("%s: with dust" % kind, _puffs().size() == 1, "%d" % _puffs().size())
	await wait_seconds(pest.fall_time - pest.hit_hold_time + 2.0 / FPS)
	check("%s: it's flat by fall_time all the same" % kind, visual.basis.y.angle_to(WAY) < 0.02, "up %s" % visual.basis.y)
	check("%s: knocked down once" % kind, knocks == [false], "%s" % [knocks])
	await wait_seconds(pest.down_time - pest.fall_time - 0.1)
	var before := pest.state()
	await wait_seconds(0.15)
	check("%s: and it's up again after down_time" % kind, before == Pest.State.DOWN and pest.is_active(),
			"state %d, then %d" % [before, pest.state()])


func _dust(kind: String, path: String) -> void:
	await _setup(path)
	check("setup (%s): no dust before" % kind, _puffs().is_empty())
	pest.global_position = Vector3(3, 0, 2)
	var stood := pest.global_position
	var body := ((pest.get_node("BonkZone/Shape") as CollisionShape3D).shape as CylinderShape3D).radius
	seed(5)
	var expected := randi()
	seed(5)
	pest.take_hit(WAY)
	check("%s: its dust uses none of the game's random numbers" % kind, randi() == expected)
	await wait_frames(2)
	if _puffs().size() != 1:
		check("%s: a hit knocks up dust" % kind, false, "%d" % _puffs().size())
		return
	var puff := _puffs()[0]
	var start := _spread(puff)
	check("%s: a hit knocks up four or five puffs, where it stood" % kind, puff.get_child_count() in [4, 5]
			and puff.global_position.is_equal_approx(stood), "%d at %s" % [puff.get_child_count(), puff.global_position])
	# Freed as it is once it's off the board.
	pest.free()
	pest = null
	await wait_seconds(0.15)
	if not is_instance_valid(puff):
		check("%s: the dust outlives it" % kind, false)
		return
	check("%s: the dust outlives it, spreading out past where its body was" % kind, _spread(puff) > start + 0.1
			and _spread(puff) > body, "%.2f m, then %.2f" % [start, _spread(puff)])
	check("%s: low to the ground" % kind, _top(puff) > 0.2 and _top(puff) < 1.0, "%.2f m high" % _top(puff))
	await wait_seconds(0.8)
	check("%s: and it's gone within a second" % kind, _puffs().is_empty(), "%d" % _puffs().size())


## Watched frame by frame from the hit.
func _held_then_shoved() -> void:
	await _setup(PEST_SCENE)
	pest.take_hit(WAY)
	var still := 0
	var frames := 0
	while pest.state() == Pest.State.STAGGERED and frames < 5 * FPS:
		await physics_frame
		frames += 1
		if pest.global_position.is_equal_approx(Vector3.ZERO):
			still = frames
	# The first frame waited for is the one the hit was on.
	var held := (still - 1.0) / FPS
	check("a beetle holds still for hit_hold_time first", absf(held - pest.hit_hold_time) <= 1.0 / FPS
			and held > 0.0, "%.3f s" % held)
	check("then it's shoved the whole stagger_distance", pest.global_position.distance_to(WAY * pest.stagger_distance) < 0.01,
			"%s" % pest.global_position)
	check("and it's dazed for stagger_time in all", absf((frames - 1.0) / FPS - pest.stagger_time) <= 1.5 / FPS,
			"%.3f s" % ((frames - 1.0) / FPS))


## The guard walks on through a hit, with nobody about to turn on.
func _guard_stays_put() -> void:
	await _setup(GUARD_SCENE, PackedVector3Array([Vector3.ZERO, Vector3.FORWARD * 6.0]))
	var from := pest.global_position
	pest.take_hit(WAY)
	await wait_seconds(0.5)
	var walked := pest.global_position - from
	check("the guard isn't held or shoved", walked.distance_to(Vector3.FORWARD * pest.patrol_speed * 0.5) < 0.05
			and pest.state() == Pest.State.PATROLLING, "%s, state %d" % [walked, pest.state()])


## A new pest at the origin from [param path], facing north with nobody about, and
## no dust left.
func _setup(path: String, route := PackedVector3Array([Vector3.ZERO])) -> void:
	for node: Node in [elf, pest]:
		if is_instance_valid(node):
			node.free()
	elf = null
	for puff in _puffs():
		puff.free()
	pest = _new_pest(path, Vector3.ZERO, route)
	visual = pest.get_node("Visual") as Node3D
	await wait_frames(2)


func _new_pest(path: String, at: Vector3, route := PackedVector3Array()) -> Pest:
	var made := add_scene(path, at, world) as Pest
	made.gets_up = true
	made.start(route if not route.is_empty() else PackedVector3Array([at]), PackedVector3Array(), true)
	return made


func _puffs() -> Array[HitPuff]:
	var found: Array[HitPuff] = []
	for node in world.get_children():
		if node is HitPuff and not node.is_queued_for_deletion():
			found.append(node)
	return found


## How far out (flat, m) the farthest of [param puff]'s puffs is.
func _spread(puff: HitPuff) -> float:
	var farthest := 0.0
	for ball: Node3D in puff.get_children():
		farthest = maxf(farthest, flat(ball.position).length())
	return farthest


## The top of [param puff]'s highest puff, in m.
func _top(puff: HitPuff) -> float:
	var top := 0.0
	for ball: ToyPart in puff.get_children():
		top = maxf(top, ball.global_position.y + ball.radius * ball.scale.y)
	return top


## The colours over each mesh [param of] is drawn with: clear for none.
func _colors(of: Pest) -> Array[Color]:
	var found: Array[Color] = []
	for mesh: MeshInstance3D in of.get_node("Visual").find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh:
			var over := mesh.material_overlay as StandardMaterial3D
			found.append(over.albedo_color if over else Color(0, 0, 0, 0))
	return found


func _is_white(of: Pest) -> bool:
	return _colors(of).all(func(color: Color) -> bool:
		return color.a > 0.9 and minf(color.r, minf(color.g, color.b)) > 0.9)


func _is_red(of: Pest) -> bool:
	return _colors(of).all(func(color: Color) -> bool:
		return color.a > 0.2 and color.r > 0.8 and color.g < 0.3 and color.b < 0.3)


## Whether each of [param names] in [param of]'s Visual, or a mesh in it, has a colour over it.
func _covered(of: Pest, names: Array[String]) -> bool:
	return names.all(func(part: String) -> bool:
		var node := of.get_node("Visual").find_child(part, true, false)
		return ([node] + node.find_children("*", "MeshInstance3D", true, false)).any(func(mesh: Node) -> bool:
			return mesh is MeshInstance3D and mesh.mesh != null and mesh.material_overlay != null))


func _strongest(of: Pest) -> float:
	return _colors(of).reduce(func(most: float, color: Color) -> float: return maxf(most, color.a), 0.0)


func _look(of: Pest) -> String:
	return "over it: %s" % [_colors(of)]
