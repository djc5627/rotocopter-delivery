extends GameTest
## A pest going for empty-handed elves: its lunge takes lunge_damage hearts from
## one that stands still, and misses one that keeps walking sideways, since it
## stops turning for the last aim_lock_time of its wind-up; the first elf in the
## way is the one hit, unless it can't be hurt just now or is in a safe zone; one
## behind it is noticed inside spot_range, and not just outside; standing against it
## while it rests costs nothing; it loses track of one that's knocked out; and once
## it winds up, one stepping into a safe zone stops it, but not one getting past
## lose_range.
##
## A bare world (no camera, so "up" is -Z) with a fresh elf and pest for each
## part: the pest at the origin facing east, the elf that far east of it.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
## Sideways to the pest.
const UP_KEY := KEY_W
## Where a second elf stands: beside the lunge's path, short of the target.
const MATE_AT := Vector3(1.2, 0, 0.6)

enum Mate { HITTABLE, INVULNERABLE, IN_SAFE_ZONE }

var world: Node3D
var elf: Elf
var pest: Pest


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _stands_still()
	await _walks_sideways()
	await _behind()
	for mate: Mate in [Mate.HITTABLE, Mate.INVULNERABLE, Mate.IN_SAFE_ZONE]:
		await _second_elf(mate)
	await _against_a_resting_one()
	for state: Pest.State in [Pest.State.ALERTED, Pest.State.CHASING, Pest.State.WINDING_UP]:
		await _knocked_out(state)
	await _gets_away(false)
	await _gets_away(true)


## An empty-handed elf standing still in front loses lunge_damage hearts, once,
## and is pushed along the lunge.
func _stands_still() -> void:
	await _setup(_near())
	# Not the default, so it's this that's taken.
	pest.lunge_damage = 2
	var from := elf.global_position
	check("setup: its hands are empty", not elf.is_carrying())
	check("it lunges at an empty-handed elf", await _reaches(Pest.State.LUNGING), "state %d" % pest.state())
	check("then rests", await _reaches(Pest.State.RECOVERING), "state %d" % pest.state())
	await wait_seconds(pest.lunge_recover_time - 0.1)
	check("one standing still loses lunge_damage hearts", _lost(elf) == pest.lunge_damage, "lost %d" % _lost(elf))
	var moved := elf.global_position - from
	check("and is pushed along the lunge", moved.x > 0.5 and absf(moved.z) < 0.1, "%s" % moved)


## One that walks sideways from the start of the wind-up isn't hit: the pest
## turns with it at first, then not at all, and lunges the way it faces.
func _walks_sideways() -> void:
	await _setup(_near())
	check("setup: it winds up", await _reaches(Pest.State.WINDING_UP), "state %d" % pest.state())
	var start_yaw := pest.global_rotation.y
	var yaws: Array[float] = []
	var bearings: Array[float] = []
	_key(UP_KEY, true)
	while pest.state() == Pest.State.WINDING_UP and yaws.size() < 5 * FPS:
		yaws.append(pest.global_rotation.y)
		bearings.append(_yaw_to(elf))
		await physics_frame
	var lunged := pest.state() == Pest.State.LUNGING
	var from := pest.global_position
	var bearing := _yaw_to(elf)
	await _reaches(Pest.State.RECOVERING)
	var dash := pest.global_position - from
	_key(UP_KEY, false)
	check("it lunges at one walking sideways", lunged and dash.length() > pest.lunge_distance * 0.8,
			"state %d, %.2f m" % [pest.state(), dash.length()])
	check("and misses", _lost(elf) == 0, "lost %d" % _lost(elf))
	check("setup: the elf walked", elf.global_position.z < -1.0, "%s" % elf.global_position)
	# The frame it locks on may be either side of this.
	var locked := yaws.size() - roundi(pest.aim_lock_time * FPS) + 2
	if locked < 1 or locked >= yaws.size():
		check("setup: the wind-up is longer than its aim lock", false, "%d frames" % yaws.size())
		return
	check("it turns with the elf at first", absf(angle_difference(start_yaw, yaws[locked])) > deg_to_rad(5.0),
			"%.1f degrees" % rad_to_deg(angle_difference(start_yaw, yaws[locked])))
	var turned := absf(angle_difference(yaws[locked], yaws[-1]))
	check("but not for the last aim_lock_time", turned < 0.001
			and absf(angle_difference(bearings[locked], bearings[-1])) > deg_to_rad(5.0),
			"turned %.2f degrees, the elf went %.2f" % [rad_to_deg(turned),
			rad_to_deg(angle_difference(bearings[locked], bearings[-1]))])
	var dash_yaw := atan2(-dash.x, -dash.z)
	check("and lunges that way, not at where the elf is by then", absf(angle_difference(dash_yaw, yaws[-1])) < 0.01
			and absf(angle_difference(dash_yaw, bearing)) > deg_to_rad(5.0), "%.1f degrees, faced %.1f, elf at %.1f"
			% [rad_to_deg(dash_yaw), rad_to_deg(yaws[-1]), rad_to_deg(bearing)])


## One just past spot_range behind it isn't noticed for a second; just inside, it
## is, though the pest still faces away, and it comes after it and hits it.
func _behind() -> void:
	await _setup(-100.0)
	elf.global_position = Vector3.LEFT * (pest.spot_range + 0.2)
	var noticed := 0
	for i in FPS:
		await physics_frame
		noticed += int(pest.target() != null or pest.state() != Pest.State.PATROLLING)
	check("an elf behind it, just past spot_range, isn't noticed", noticed == 0, "%d frames" % noticed)
	check("setup: it faces away from it", (-pest.global_basis.z).dot(Vector3.RIGHT) > 0.99)
	elf.global_position = Vector3.LEFT * (pest.spot_range - 0.2)
	await wait_frames(2)
	check("just inside spot_range, it is", pest.target() == elf and pest.state() == Pest.State.ALERTED,
			"target %s, state %d" % [pest.target(), pest.state()])
	await _reaches(Pest.State.RECOVERING)
	check("and it turns round and hits it", _lost(elf) == pest.lunge_damage, "lost %d" % _lost(elf))


## A second elf comes into the lunge's way during the wind-up (so it isn't the
## target). It's the one hit, and the target isn't; but if it can't be hurt just
## then, or is in a safe zone, the lunge goes on and hits the target.
func _second_elf(kind: Mate) -> void:
	await _setup(_near())
	var what: String = {Mate.HITTABLE: "a second elf in the way", Mate.INVULNERABLE: "one that can't be hurt just now",
			Mate.IN_SAFE_ZONE: "one in a safe zone"}[kind]
	check("setup (%s): it winds up" % what, await _reaches(Pest.State.WINDING_UP), "state %d" % pest.state())
	var mate := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	mate.player_index = 2
	mate.position = MATE_AT
	world.add_child(mate)
	var zone: SafeZone
	await wait_frames(1)
	if kind == Mate.INVULNERABLE:
		mate.hearts().knockback_distance = 0.0
		mate.hearts().invulnerable_time = 10.0
		mate.hearts().hit(1, Vector3.RIGHT)
	elif kind == Mate.IN_SAFE_ZONE:
		zone = SafeZone.new()
		zone.size = Vector2.ONE
		zone.center = Vector2.ZERO
		# Its edge is just short of the elf, and safe_margin clear of the path.
		zone.position = MATE_AT + Vector3(0, 0, 0.4)
		world.add_child(zone)
	var before := mate.hearts().count()
	check("setup (%s): it lunges at the first elf" % what, await _reaches(Pest.State.LUNGING)
			and pest.target() == elf and SafeZones.contains(self, mate.global_position) == (kind == Mate.IN_SAFE_ZONE)
			and mate.hearts().can_be_hit() == (kind != Mate.INVULNERABLE), "state %d, target %s" % [pest.state(), pest.target()])
	var nearest := INF
	while pest.state() == Pest.State.LUNGING:
		await physics_frame
		nearest = minf(nearest, flat(MATE_AT - pest.global_position).length())
	check("setup (%s): the lunge comes within hit_range of it" % what, nearest <= pest.hit_range, "%.2f m" % nearest)
	await wait_seconds(pest.lunge_recover_time - 0.1)
	var mate_lost := before - mate.hearts().count()
	if kind == Mate.HITTABLE:
		check("%s is the one hit" % what, mate_lost == pest.lunge_damage, "lost %d" % mate_lost)
		check("and the target isn't", _lost(elf) == 0, "lost %d" % _lost(elf))
	else:
		check("%s isn't hit" % what, mate_lost == 0, "lost %d" % mate_lost)
		check("and the lunge goes on to the target", _lost(elf) == pest.lunge_damage, "lost %d" % _lost(elf))
	mate.free()
	if zone:
		zone.free()


## An elf that stepped away from the lunge, then stands right against the pest
## while it rests, loses nothing.
func _against_a_resting_one() -> void:
	await _setup(_near())
	check("setup: it lunges", await _reaches(Pest.State.LUNGING), "state %d" % pest.state())
	elf.global_position = Vector3(0, 0, 6)
	check("setup: it misses and rests", await _reaches(Pest.State.RECOVERING) and _lost(elf) == 0,
			"state %d, lost %d" % [pest.state(), _lost(elf)])
	elf.global_position = pest.global_position + Vector3(0, 0, 0.3)
	await wait_seconds(pest.lunge_recover_time - 0.1)
	check("setup: it's still resting, right by an elf it could hurt", pest.state() == Pest.State.RECOVERING
			and elf.hearts().can_be_hit() and flat(elf.global_position - pest.global_position).length() < pest.hit_range,
			"state %d" % pest.state())
	check("standing against a resting pest costs nothing", _lost(elf) == 0, "lost %d" % _lost(elf))


## Its target is knocked out while it's in [param state]: it loses track, and
## isn't drawn to the elf lying there. One that's only been hurt stays its target.
func _knocked_out(state: Pest.State) -> void:
	var name: String = Pest.State.find_key(state)
	# With no route it stays put, facing the elf, once it loses track. Far enough
	# off that it chases for a while.
	await _setup(_spot_range() - 0.1, false)
	check("setup (%s): the elf is its target" % name, await _reaches(state) and pest.target() == elf,
			"state %d" % pest.state())
	elf.hearts().knockback_distance = 0.0
	elf.hearts().invulnerable_time = 0.1
	elf.hearts().hit(1, Vector3.RIGHT)
	await wait_frames(3)
	check("%s, an elf that can't be hurt just now is still its target" % name, not elf.hearts().can_be_hit()
			and pest.target() == elf and pest.state() == state, "state %d" % pest.state())
	await until(elf.hearts().can_be_hit, 0.3)
	check("setup (%s): it still is just before the knock-out" % name, pest.target() == elf and pest.state() == state,
			"state %d" % pest.state())
	elf.hearts().hit(elf.hearts().count(), Vector3.RIGHT)
	await wait_frames(2)
	var kept := 0
	for i in FPS / 2:
		if pest.target() != null or pest.state() != Pest.State.PATROLLING:
			kept += 1
		await physics_frame
	check("%s, a knocked-out elf stops being its target" % name, kept == 0, "%d frames, state %d" % [kept, pest.state()])
	check("setup (%s): it lies in plain sight" % name, elf.visual().visible
			and flat(elf.global_position - pest.global_position).length() < pest.spot_range, "%s" % elf.global_position)


## Halfway through its wind-up its elf is suddenly past lose_range, or
## [param safe] in a safe zone: only the second calls the lunge off.
func _gets_away(safe: bool) -> void:
	await _setup(_near(), false)
	check("setup: it winds up", await _reaches(Pest.State.WINDING_UP))
	await wait_seconds(pest.windup_time * 0.5)
	check("setup: it still is", pest.state() == Pest.State.WINDING_UP and pest.target() == elf, "state %d" % pest.state())
	var zone: SafeZone
	if safe:
		zone = SafeZone.new()
		zone.size = Vector2.ONE
		zone.center = Vector2.ZERO
		zone.position = elf.global_position
		world.add_child(zone)
	else:
		pest.lose_range = flat(elf.global_position - pest.global_position).length() - 0.5
	var lunged := false
	for i in ceili((pest.windup_time * 0.5 + 0.3) * FPS):
		await physics_frame
		lunged = lunged or pest.state() == Pest.State.LUNGING
	if safe:
		check("winding up, an elf in a safe zone calls it off", not lunged and pest.target() == null
				and _lost(elf) == 0, "lunged %s, state %d" % [lunged, pest.state()])
		zone.free()
	else:
		check("winding up, an elf past lose_range doesn't", lunged and _lost(elf) == pest.lunge_damage,
				"lunged %s, lost %d" % [lunged, _lost(elf)])


## A new empty-handed elf [param gap] m east of a new pest, which faces east at
## the origin, on a route of just that point, or with none.
func _setup(gap: float, with_route := true) -> void:
	if is_instance_valid(elf):
		elf.free()
	if is_instance_valid(pest):
		pest.free()
	elf = add_scene(ELF_SCENE, Vector3(gap, 0, 0), world) as Elf
	pest = add_scene(PEST_SCENE, Vector3.ZERO, world) as Pest
	var route := PackedVector3Array([Vector3.ZERO]) if with_route else PackedVector3Array()
	pest.start(route, PackedVector3Array(), true)
	pest.global_rotation.y = atan2(-1.0, 0.0)
	await wait_frames(2)


## A gap just inside the pest's lunge_range, so it winds up where it stands.
func _near() -> float:
	var probe := (load(PEST_SCENE) as PackedScene).instantiate() as Pest
	var gap := probe.lunge_range - 0.1
	probe.free()
	return gap


func _spot_range() -> float:
	var probe := (load(PEST_SCENE) as PackedScene).instantiate() as Pest
	var reach := probe.spot_range
	probe.free()
	return reach


## Waits for the pest to be in [param state]; true if it was in time.
func _reaches(state: Pest.State) -> bool:
	return await until(func() -> bool: return pest.state() == state, 3.0)


## Hearts [param of] has lost.
func _lost(of: Elf) -> int:
	return of.hearts().max_hearts - of.hearts().count()


## The yaw at which the pest would face [param node].
func _yaw_to(node: Node3D) -> float:
	var offset := node.global_position - pest.global_position
	return atan2(-offset.x, -offset.z)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
