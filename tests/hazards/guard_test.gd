extends GameTest
## The guard (guard.tscn), a big slow Pest: its own numbers, eyes, model and
## BonkZone load over the beetle's; it never goes after an elf past leash_range
## from the middle of its beat, and lets one go that crosses it, whacks and
## throws included, unless it's already winding up; and a whack during its wind-up
## doesn't stop the lunge. Fighting it: guard_fight_test.gd.
##
## A bare world (no camera, so "up" is -Z) with a fresh guard for each part, on a
## beat along X through the origin, which is its post.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const GUARD_SCENE := "res://entities/hazards/pest/guard.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## Half the length of its beat.
const HALF_BEAT := 1.5
const RIGHT_KEY := KEY_D

## What the guard has more and less of than a beetle.
const MORE: Array[StringName] = [&"max_health", &"lunge_damage", &"leash_range",
		&"windup_time", &"aim_lock_time", &"lunge_distance", &"hit_range",
		&"lunge_recover_time", &"down_lift", &"hide_depth"]
const LESS: Array[StringName] = [&"patrol_speed", &"chase_speed", &"spot_range", &"lose_range",
		&"lunge_speed", &"flee_speed"]

var world: Node3D
var elf: Elf
var guard: Pest


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _loads()
	await _whacked_winding_up()
	await _past_the_leash()
	for state: Pest.State in [Pest.State.ALERTED, Pest.State.CHASING]:
		await _crosses_the_leash(state)
	await _crosses_winding_up()
	await _whacked_from_past_the_leash()
	await _thrown_at()
	await _no_route()


## Every override in guard.tscn applies, and the beetle's own parts are untouched.
func _loads() -> void:
	guard = add_scene(GUARD_SCENE, Vector3.ZERO, world) as Pest
	var pest := add_scene(PEST_SCENE, Vector3(6, 0, 0), world) as Pest
	guard.visible = true
	pest.visible = true
	await wait_frames(2)
	for property in MORE:
		check("its %s is more than a beetle's" % property, guard.get(property) > pest.get(property),
				"%s, %s" % [guard.get(property), pest.get(property)])
	for property in LESS:
		check("its %s is less than a beetle's" % property, guard.get(property) < pest.get(property),
				"%s, %s" % [guard.get(property), pest.get(property)])
	check("it isn't staggered, and starts at full health", not guard.staggers and guard.health() == guard.max_health,
			"health %d" % guard.health())
	check("it drops what a beetle does", guard.drop_item == pest.drop_item)
	var model := guard.get_node("Visual/Model") as Node3D
	check("it has its own model", model is GuardModel and pest.get_node("Visual/Model") is BeetleModel)
	for side: String in ["EyeLeft", "EyeRight"]:
		var eye := guard.get_node("Visual/" + side) as MeshInstance3D
		var at := GuardModel.EYE_AT * Vector3(-1.0 if side == "EyeLeft" else 1.0, 1, 1)
		check("%s is where the model has its lid and pupil" % side, eye.position.is_equal_approx(at)
				and is_equal_approx((eye.mesh as SphereMesh).radius, GuardModel.EYE_RADIUS), "at %s" % eye.position)
	var bounds := _bounds(guard)
	var beetle := _bounds(pest)
	check("it's about 1.5 times a beetle, standing on the ground", bounds.size.x > beetle.size.x * 1.3
			and bounds.size.x < beetle.size.x * 1.7 and bounds.size.y > beetle.size.y * 1.3
			and absf(bounds.position.y) < 0.03, "%s, beetle %s" % [bounds, beetle])
	check("nothing is scaled", (guard.get_node("Visual") as Node3D).scale == Vector3.ONE and guard.scale == Vector3.ONE)
	check("its ! is over it", (guard.get_node("Alert") as Node3D).position.y > bounds.end.y,
			"over %.2f" % bounds.end.y)
	var shape := (guard.get_node("BonkZone/Shape") as CollisionShape3D).shape as CylinderShape3D
	var pest_shape := (pest.get_node("BonkZone/Shape") as CollisionShape3D).shape as CylinderShape3D
	check("its BonkZone is wider, with a shape of its own", shape.radius > pest_shape.radius,
			"%.2f, %.2f" % [shape.radius, pest_shape.radius])
	pest.free()


## A real whack halfway through its wind-up takes health, but the lunge still
## comes on time and hits. Its eyes flash red meanwhile.
func _whacked_winding_up() -> void:
	await _setup(-HALF_BEAT + 1.3)
	var eye := (guard.get_node("Visual/EyeLeft") as MeshInstance3D).material_override as StandardMaterial3D
	var calm := eye.albedo_color
	check("setup: it winds up", await _reaches(Pest.State.WINDING_UP), "state %d" % guard.state())
	var reddest := calm
	for i in roundi(guard.windup_time * 0.5 * FPS):
		await physics_frame
		if eye.albedo_color.g < reddest.g:
			reddest = eye.albedo_color
	check("its eyes flash red", reddest.g < guard.windup_eye_color.g + 0.1 and calm.g > 0.9, "%s" % reddest)
	elf.rotation.y = PI * 0.5
	await _press()
	check("a whack during its wind-up counts but doesn't stop it", guard.health() == guard.max_health - 1
			and guard.state() == Pest.State.WINDING_UP, "health %d, state %d" % [guard.health(), guard.state()])
	var lunged := await until(func() -> bool: return guard.state() == Pest.State.LUNGING, guard.windup_time * 0.5 + 0.05)
	check("and the lunge still comes", lunged, "state %d" % guard.state())
	await _reaches(Pest.State.RECOVERING)
	check("and takes lunge_damage hearts", elf.hearts().max_hearts - elf.hearts().count() == guard.lunge_damage,
			"%d left" % elf.hearts().count())


## It walks up to an elf standing just past the leash and pauses there, close
## enough to see it, but doesn't notice it. Without a leash it would.
func _past_the_leash() -> void:
	await _setup(_leash() + 0.3)
	# Its walk to the near end of its beat, and a second there.
	var noticed := 0
	var in_sight := 0
	for i in ceili((HALF_BEAT * 2.0 / guard.patrol_speed + 1.0) * FPS):
		await physics_frame
		noticed += int(guard.target() != null or guard.state() != Pest.State.PATROLLING)
		in_sight += int(_sees())
	check("setup: the elf was in spot_range", in_sight > FPS, "%d frames" % in_sight)
	check("an elf past the leash isn't chased", noticed == 0, "%d frames" % noticed)
	guard.leash_range = 0.0
	await wait_frames(3)
	check("without a leash it would be", guard.target() == elf, "state %d" % guard.state())


## An elf it's after ([param state]) that walks out over the leash is let go right
## there, though it's still well within lose_range.
func _crosses_the_leash(state: Pest.State) -> void:
	var name: String = Pest.State.find_key(state)
	await _setup(_leash() - 0.2)
	# Far enough off to be chased, and still in sight once it's out.
	guard.global_position.x = elf.global_position.x - (guard.lunge_range + 0.15)
	check("setup (%s): it's after the elf inside the leash" % name, await _reaches(state) and guard.target() == elf,
			"state %d" % guard.state())
	_key(RIGHT_KEY, true)
	var went := await until(func() -> bool: return guard.target() == null, 0.4)
	_key(RIGHT_KEY, false)
	var out := elf.global_position.x
	var off := out - guard.global_position.x
	check("%s, one that crosses the leash is let go" % name, went and guard.state() == Pest.State.PATROLLING
			and out > guard.leash_range and out < guard.leash_range + 0.15, "%.2f m out, state %d" % [out, guard.state()])
	check("setup (%s): it was still within lose_range and in sight" % name, off < guard.lose_range and _sees(),
			"%.2f m" % off)
	await wait_seconds(0.5)
	check("%s, and it isn't noticed again" % name, guard.target() == null and elf.hearts().count() == elf.hearts().max_hearts,
			"state %d" % guard.state())


## One that walks out over the leash as it winds up is lunged at all the same, and
## let go after that.
func _crosses_winding_up() -> void:
	await _setup(_leash() - 0.1)
	guard.global_position.x = elf.global_position.x - (guard.lunge_range - 0.1)
	check("setup: it winds up at an elf inside the leash", await _reaches(Pest.State.WINDING_UP))
	_key(RIGHT_KEY, true)
	await wait_seconds(0.2)
	_key(RIGHT_KEY, false)
	await wait_seconds(0.1)
	var out := elf.global_position.x
	check("winding up, it goes on with the elf past the leash", out > guard.leash_range + 0.2
			and guard.state() == Pest.State.WINDING_UP and guard.target() == elf, "%.2f m out, state %d" % [out, guard.state()])
	var lunged := await until(func() -> bool: return guard.state() == Pest.State.LUNGING, guard.windup_time)
	await _reaches(Pest.State.RECOVERING)
	check("and lunges at it, and hits it", lunged and elf.hearts().max_hearts - elf.hearts().count() == guard.lunge_damage,
			"%d left" % elf.hearts().count())
	await wait_seconds(guard.lunge_recover_time + 0.2)
	check("then lets it go", guard.target() == null and guard.state() == Pest.State.PATROLLING and _sees(),
			"state %d" % guard.state())


## Whacked by an elf standing past the leash, it doesn't go for it; without a leash
## it does.
func _whacked_from_past_the_leash() -> void:
	for leashed: bool in [true, false]:
		await _setup(_leash() + 0.3)
		# So only the whack can draw it.
		guard.spot_range = 0.0
		if not leashed:
			guard.leash_range = 0.0
		guard.global_position.x = elf.global_position.x - 1.3
		elf.rotation.y = PI * 0.5
		await _press()
		check("setup: the whack counted", guard.health() == guard.max_health - 1, "health %d" % guard.health())
		check("whacked from past the leash, it doesn't go for that elf" if leashed else "without a leash it would",
				(guard.target() == null) == leashed, "state %d" % guard.state())


## With no route, its post is where it started, not the origin.
func _no_route() -> void:
	await _setup(100.0)
	guard.free()
	var from := Vector3(20, 0, 0)
	guard = add_scene(GUARD_SCENE, from, world) as Pest
	guard.start(PackedVector3Array(), PackedVector3Array(), true)
	guard.global_rotation.y = -PI * 0.5
	elf.global_position = from + Vector3.RIGHT * (guard.spot_range - 0.2)
	await wait_frames(3)
	check("with no route, its post is where it started", guard.target() == elf, "state %d" % guard.state())


## Hit by a throw, it goes for an elf past spot_range but inside the leash, and not
## for one past the leash, though without a leash it would.
func _thrown_at() -> void:
	for part: String in ["inside", "past", "none"]:
		await _setup(100.0)
		var out := guard.leash_range + (-0.1 if part == "inside" else 0.2)
		var gap := (guard.spot_range + guard.lose_range) * 0.5
		if part == "none":
			guard.leash_range = 0.0
		guard.global_position = Vector3.RIGHT * (out - gap)
		elf.global_position = Vector3.RIGHT * out
		await wait_frames(1)
		check("setup (%s): it hasn't noticed the elf" % part, guard.target() == null)
		var box := add_scene(PACKAGE_SCENE, Vector3.ZERO, world) as Package
		box.launch(guard.global_position + Vector3(0, 0.8, 1.6), Vector3(0, 0.5, -10.0))
		await until(func() -> bool: return guard.health() < guard.max_health, 0.5)
		var off := flat(elf.global_position - guard.global_position).length()
		check("setup (%s): the throw counted, the elf between spot_range and lose_range" % part,
				guard.health() == guard.max_health - 1 and off > guard.spot_range and off < guard.lose_range, "%.2f m" % off)
		var drawn := guard.target() == elf and guard.state() == Pest.State.ALERTED
		check({"inside": "hit by a throw, it goes for an elf inside its leash", "past": "but not for one past it",
				"none": "without a leash it would"}[part], drawn == (part != "past"), "state %d" % guard.state())
		box.free()


## A new guard at the west end of its beat, walking east, and a new elf at x
## [param at].
func _setup(at: float) -> void:
	for node: Node in [elf, guard]:
		if is_instance_valid(node):
			node.free()
	elf = add_scene(ELF_SCENE, Vector3(at, 0, 0), world) as Elf
	guard = add_scene(GUARD_SCENE, Vector3.ZERO, world) as Pest
	guard.start(PackedVector3Array([Vector3.LEFT * HALF_BEAT, Vector3.RIGHT * HALF_BEAT]),
			PackedVector3Array([Vector3.FORWARD * 25.0]), true)
	await wait_frames(2)


func _leash() -> float:
	var probe := (load(GUARD_SCENE) as PackedScene).instantiate() as Pest
	var leash := probe.leash_range
	probe.free()
	return leash


func _sees() -> bool:
	return flat(elf.global_position - guard.global_position).length() < guard.spot_range


func _reaches(state: Pest.State) -> bool:
	return await until(func() -> bool: return guard.state() == state, 4.0)


func _press() -> void:
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await wait_frames(1)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


## The bounds of what's shown under [param pest]'s Visual, in its own space.
func _bounds(pest: Pest) -> AABB:
	var total := AABB()
	for each: MeshInstance3D in pest.get_node("Visual").find_children("*", "MeshInstance3D", true, false):
		if each.mesh:
			var bounds := pest.global_transform.affine_inverse() * each.global_transform * each.get_aabb()
			total = bounds if total.size == Vector3.ZERO else total.merge(bounds)
	return total
