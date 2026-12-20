class_name ElfThrow
extends Node
## The elf's throws: carrying a package, a tap with a SoftLock target throws
## at it (throw_at); with none, it lobs the package ahead (lob).
##
## A throw rolls the elf's own RandomNumberGenerator (or uses the elf's
## forced_roll) against the target's odds: below them it's a hit, aimed at
## the customer's chest, the mailbox zone or the bystander; otherwise a miss,
## aimed at a window of the customer's home, the lawn miss_scatter in from the
## mailbox, or the ground miss_scatter beside the bystander. Each throw is
## traced first, and the angle raised (and for a window, the other window
## tried) until the first thing it hits is the intended one.
##
## A child of the Elf (node "Throw"). The tuning (throw_angle, miss_scatter,
## lob_distance, big_lob_distance, free_throw_distance, throw_seed,
## forced_roll) stays on the Elf and is read from it, and so does the
## package_thrown signal, which this emits through the elf.

## How far (in m) a traced throw may first hit from its aim and still count
## as landing there.
const AIM_TOLERANCE := 0.4
## Steps (in degrees) the throw angle is raised by when the traced arc would
## first hit something else, up to MAX_THROW_ANGLE.
const ANGLE_STEP := 8.0
const MAX_THROW_ANGLE := 82.0
## Physics layer 4 ("targets"), where mailbox zones catch packages.
const MAILBOX_TARGETS_LAYER := 1 << 3
## How far (in m) a window miss may aim off the window's middle, outward, when
## the customer is in the way of the middle.
const WINDOW_EDGE_SHIFT := 0.25

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var elf := _elf()
	if elf and elf.throw_seed != 0:
		_rng.seed = elf.throw_seed
	else:
		_rng.randomize()


## Throws the carried package at [param target] (a SoftLock target): rolls
## against its odds, aims at the hit or miss point, and launches along an
## arc traced to land there first.
func throw_at(target: Dictionary) -> void:
	var elf := _elf()
	var roll := elf.forced_roll if elf.forced_roll >= 0.0 else _rng.randf()
	var odds: float = target.odds
	var hit := roll < odds
	var origin := elf._carry_point.global_position
	var aim := Vector3.ZERO
	var plan := {}
	var window := -1
	match target.kind:
		SoftLock.Kind.DOORSTEP:
			var customer := target.node as Character
			if hit:
				aim = target.point
				plan = _plan_throw(origin, aim, func(c: Object, _at: Vector3) -> bool:
					return Character.from_collider(c) == customer)
			else:
				var home := SoftLock.home_of(customer)
				var points: Array[Vector3] = []
				if home:
					points = home.get_window_points()
				# The nearer window first; the other if a customer or post is in the way.
				var order := range(points.size())
				order.sort_custom(func(a: int, b: int) -> bool:
					return origin.distance_squared_to(points[a]) < origin.distance_squared_to(points[b]))
				for i: int in order:
					# The window's middle, then its outer side (further from the door).
					var outward := _flat(points[i] - home.global_position).normalized()
					for point: Vector3 in [points[i], points[i] + outward * WINDOW_EDGE_SHIFT]:
						plan = _plan_throw(origin, point, _lands_at(point), false)
						if not plan.is_empty():
							window = i
							aim = point
							break
					if not plan.is_empty():
						break
				if plan.is_empty() and not order.is_empty():
					window = order[0]
					aim = points[window]
				elif order.is_empty():
					aim = target.point
		SoftLock.Kind.MAILBOX:
			var home := target.node as Home
			var zone := home.get_mailbox_zone() if home else null
			var mailbox := home.get_mailbox() if home else null
			if hit and zone:
				aim = target.point
				plan = _plan_throw(origin, aim, func(c: Object, _at: Vector3) -> bool: return c == zone)
			else:
				# A miss, or a home without a mailbox: onto the lawn.
				var inward := _flat(-home.global_basis.z).normalized() if home else Vector3.ZERO
				var from: Vector3 = mailbox.global_position if mailbox else target.point
				aim = from + inward * elf.miss_scatter
				plan = _plan_throw(origin, aim, _lands_at(aim))
		_:
			var bystander := target.node as Character
			if hit:
				aim = target.point
				plan = _plan_throw(origin, aim, func(c: Object, _at: Vector3) -> bool:
					return Character.from_collider(c) == bystander)
			else:
				var away := _flat(bystander.global_position - origin).normalized()
				var beside := away.cross(Vector3.UP).normalized()
				if beside == Vector3.ZERO:
					beside = elf.global_basis.x
				if _rng.randf() < 0.5:
					beside = -beside
				aim = bystander.global_position + beside * elf.miss_scatter
				plan = _plan_throw(origin, aim, _lands_at(aim))
	var launch: Vector3 = plan.get("velocity", _launch_velocity(origin, aim, elf.throw_angle))
	var package := elf._let_go()
	if target.kind == SoftLock.Kind.MAILBOX and not DeliveryRules.goes_to(package, target.node as Home):
		# Another home's mailbox doesn't take it: it lands loose (wrong_house).
		package.landing_mask &= ~MAILBOX_TARGETS_LAYER
	if package.is_big():
		# A big box doesn't fit a mailbox: it falls through the zone and lands.
		package.landing_mask &= ~MAILBOX_TARGETS_LAYER
	package.launch(origin, launch)
	var thrown := target.duplicate()
	thrown.hit = hit
	thrown.aim = aim
	thrown.roll = roll
	if window >= 0:
		thrown.window = window
	elf.package_thrown.emit(package, thrown)


## Lobs the carried package so it lands lob_distance ahead of the elf on flat
## ground (free_throw_distance with the soft lock off; big_lob_distance either
## way for a big box), with no carried velocity, where it lies loose.
func lob() -> void:
	var elf := _elf()
	var distance := elf.lob_distance if SoftLock.enabled else elf.free_throw_distance
	if elf.is_carrying_big():
		distance = elf.big_lob_distance
	var origin := elf._carry_point.global_position
	var forward := -elf.global_basis.z
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	var aim := elf.global_position + forward * distance
	var offset := origin - elf.global_position
	var ahead := Vector3(offset.x, 0.0, offset.z).dot(forward)
	var velocity := ThrowArc.launch_velocity(forward, distance - ahead, elf.throw_angle,
			Vector3.ZERO, ThrowArc.default_gravity(), offset.y)
	var package := elf._let_go()
	# Mailboxes don't catch it: posting is a hold at the mailbox.
	package.landing_mask &= ~MAILBOX_TARGETS_LAYER
	package.launch(origin, velocity)
	elf.package_thrown.emit(package, {aim = aim})


## A miss's check: the first thing hit is no character, no delivery zone,
## and within AIM_TOLERANCE of [param aim].
func _lands_at(aim: Vector3) -> Callable:
	return func(c: Object, at: Vector3) -> bool:
		return Character.from_collider(c) == null and not c is DeliveryZone \
				and at.distance_to(aim) <= AIM_TOLERANCE


## Finds a launch from [param origin] to [param aim] whose traced arc first
## hits something [param accepts] (collider, hit point) takes, starting at
## throw_angle and raising it by ANGLE_STEP. Returns {velocity, angle}, or
## with [param fallback] the throw_angle launch if none works ({} without).
func _plan_throw(origin: Vector3, aim: Vector3, accepts: Callable, fallback: bool = true) -> Dictionary:
	var elf := _elf()
	var mask := 0
	var flight_time := 6.0
	var package := elf.carried_package()
	if package:
		mask = package.landing_mask
		flight_time = package.max_flight_time
	var space := elf.get_world_3d().direct_space_state
	var step := 1.0 / Engine.physics_ticks_per_second
	var angle := elf.throw_angle
	while angle <= MAX_THROW_ANGLE + 0.01:
		var launch := _launch_velocity(origin, aim, angle)
		var hit := ThrowArc.trace(space, origin, launch, ThrowArc.default_gravity(), mask, [],
				flight_time, step)
		if not hit.is_empty() and accepts.call(hit.collider, hit.position):
			return {velocity = launch, angle = angle}
		angle += ANGLE_STEP
	return {velocity = _launch_velocity(origin, aim, elf.throw_angle), angle = elf.throw_angle} \
			if fallback else {}


## The launch velocity from [param origin] that comes down through [param aim]
## at [param angle] degrees, with no carried velocity.
func _launch_velocity(origin: Vector3, aim: Vector3, angle: float) -> Vector3:
	var offset := aim - origin
	var flat := _flat(offset)
	var side := flat.normalized() if flat.length_squared() > 0.0001 \
			else _flat(-_elf().global_basis.z).normalized()
	return ThrowArc.launch_velocity(side, flat.length(), angle, Vector3.ZERO,
			ThrowArc.default_gravity(), -offset.y)


func _elf() -> Elf:
	return get_parent() as Elf


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
