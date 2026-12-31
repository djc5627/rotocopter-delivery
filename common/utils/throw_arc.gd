class_name ThrowArc
extends RefCounted
## Projectile math for thrown packages.
##
## The landing marker and the flying package both use these functions, so the
## marker always shows exactly where the package will land.


## Gravity from Project Settings (physics/3d/default_gravity), in m/s².
static func default_gravity() -> float:
	return ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


## Launch velocity for a throw that would land [param distance] metres out
## along [param side] on flat ground [param drop_height] metres below the
## launch point, thrown at [param angle_degrees] above horizontal.
## [param carried_velocity] (the thrower's own velocity) is added on top, so
## the package keeps moving with the thrower.
static func launch_velocity(side: Vector3, distance: float, angle_degrees: float,
		carried_velocity: Vector3, gravity: float, drop_height: float = 0.0) -> Vector3:
	var flat_side := Vector3(side.x, 0.0, side.z).normalized()
	var angle := deg_to_rad(clampf(angle_degrees, 1.0, 89.0))
	# Range R from height h: h + R·tanθ = g·R² / (2·v²·cos²θ), solved for v.
	var reach := maxf(distance, 0.01)
	var rise := maxf(reach * tan(angle) + drop_height, 0.01)
	var throw_speed := sqrt(gravity * reach * reach / (2.0 * cos(angle) * cos(angle) * rise))
	var throw_velocity := flat_side * cos(angle) * throw_speed + Vector3.UP * sin(angle) * throw_speed
	return throw_velocity + carried_velocity


## Launch velocity that takes a package from [param from] to [param to] in exactly
## [param air_time] seconds, however far that is.
static func launch_velocity_in(from: Vector3, to: Vector3, air_time: float, gravity: float) -> Vector3:
	var time := maxf(air_time, 0.01)
	return (to - from) / time + Vector3.UP * (0.5 * gravity * time)


## Seconds after launch that the arc comes down (not up) through [param height]. For an arc
## that never gets that high, when it's at its highest.
static func time_down_to(origin: Vector3, velocity: Vector3, gravity: float, height: float) -> float:
	var root := velocity.y * velocity.y + 2.0 * gravity * (origin.y - height)
	return (velocity.y + sqrt(maxf(root, 0.0))) / gravity


## Where a package launched from [param origin] with [param velocity] is after
## [param time] seconds.
static func position_at(origin: Vector3, velocity: Vector3, time: float, gravity: float) -> Vector3:
	return origin + velocity * time + Vector3.DOWN * (0.5 * gravity * time * time)


## The package's velocity after [param time] seconds.
static func velocity_at(velocity: Vector3, time: float, gravity: float) -> Vector3:
	return velocity + Vector3.DOWN * (gravity * time)


## Where the arc comes down to the flat height [param ground_y], ignoring
## anything in the way. Returns [param origin] if it never gets that low.
static func flat_landing(origin: Vector3, velocity: Vector3, gravity: float, ground_y: float) -> Vector3:
	# Solve origin.y + v.y·t − g·t²/2 = ground_y for the later root.
	var drop := origin.y - ground_y
	var root := velocity.y * velocity.y + 2.0 * gravity * drop
	if root < 0.0 or gravity <= 0.0:
		return origin
	var time := (velocity.y + sqrt(root)) / gravity
	return Vector3(origin.x + velocity.x * time, ground_y, origin.z + velocity.z * time)


## Follows the arc in short straight segments and returns the first thing it
## hits, as a Dictionary with [code]position[/code], [code]normal[/code],
## [code]collider[/code] and [code]time[/code] (seconds after launch). Returns
## an empty Dictionary if nothing is hit within [param max_time].
## Areas count as hits too, so a mailbox zone on [param collision_mask] stops
## the trace.
static func trace(space: PhysicsDirectSpaceState3D, origin: Vector3, velocity: Vector3,
		gravity: float, collision_mask: int = 0xFFFFFFFF, exclude: Array[RID] = [],
		max_time: float = 5.0, time_step: float = 1.0 / 30.0) -> Dictionary:
	var query := ray_query(collision_mask, exclude)
	var time := 0.0
	var from := origin
	while time < max_time:
		var next_time := minf(time + time_step, max_time)
		var to := position_at(origin, velocity, next_time, gravity)
		query.from = from
		query.to = to
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			# Estimate the hit time from how far along this segment it landed.
			var segment := from.distance_to(to)
			var fraction := 0.0 if segment <= 0.0 else from.distance_to(hit.position) / segment
			return {
				"position": hit.position,
				"normal": hit.normal,
				"collider": hit.collider,
				"time": lerpf(time, next_time, fraction),
			}
		time = next_time
		from = to
	return {}


## The ray query used for arc segments: bodies and areas on [param collision_mask].
static func ray_query(collision_mask: int, exclude: Array[RID] = []) -> PhysicsRayQueryParameters3D:
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = collision_mask
	query.exclude = exclude
	query.collide_with_areas = true
	return query
