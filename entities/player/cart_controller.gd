class_name CartController
extends Node3D
## Hybrid corridor movement: the cart rides a Chunk's path.
##
## It tracks `progress` (metres along the path) and `lateral_offset`
## (metres right of the path's center, clamped inside the road). Each frame it
## places itself with Chunk.frame_at(), so it always sits on the visible road.
## Not a physics body; collisions come from the Hitbox Area3D. Running into
## a character knocks it flying ahead of the cart, and the cart lurches and
## loses some speed; running into a mushroom bird scares it off and slows the
## cart harder. While drifting (holding a throw) it slows down and winds
## up a slide away from the throw side; the stick sets how fast the drift
## builds, and switching throw sides winds it back the other way. At the road
## edge it keeps its drift angle and scrapes. After the drift it eases straight.
## knock_off() throws the elf onto the road: the cart brakes to a stop and
## ignores steering until the elf hops back on.

## Emitted when the cart passes the end of its chunk's path.
signal reached_end
## Emitted when the cart runs into a standing character.
signal rammed(character: Character, position: Vector3)
## Emitted when the cart runs into a hovering mushroom bird.
signal rammed_bird(bird: MushroomBird, position: Vector3)
## Emitted when the elf is knocked off the cart, from [param from].
signal knocked_off(from: Vector3)
## Emitted when the elf is back in its seat after being knocked off.
signal climbed_back

## The chunk whose path the cart follows.
@export var chunk: Chunk
## For testing: jump back to the start of the path at the end.
@export var loop_at_end := true

@export_group("Speed")
## Slowest the cart goes while braking. Above zero: the cart never stops.
@export_range(0.0, 30.0, 0.1) var min_speed := 4.0
## Speed the cart settles back to with no input.
@export_range(0.0, 30.0, 0.1) var cruise_speed := 9.0
@export_range(0.0, 40.0, 0.1) var max_speed := 15.0
## m/s² gained while accelerating.
@export_range(0.0, 50.0, 0.1) var acceleration := 6.0
## m/s² lost while braking.
@export_range(0.0, 50.0, 0.1) var braking := 10.0
## m/s² to drift back to cruise speed with no input.
@export_range(0.0, 50.0, 0.1) var settle_rate := 3.0
## m/s² lost rolling to a stop at the end of a route (see halt()).
@export_range(0.0, 50.0, 0.1) var halt_braking := 4.0

@export_group("Steering")
## Top sideways speed, in m/s.
@export_range(0.0, 30.0, 0.1) var steer_speed := 7.0
## How fast sideways speed builds while steering (m/s²).
@export_range(0.0, 200.0, 0.5) var steer_acceleration := 35.0
## How fast sideways speed dies off with no steering (m/s²).
@export_range(0.0, 200.0, 0.5) var steer_damping := 25.0
## Space kept between the cart's center and the road edge.
@export_range(0.0, 5.0, 0.05) var edge_margin := 0.7

@export_group("Drift")
## Forward speed the cart eases down to while drifting (holding a throw).
## Drifting never speeds the cart up if it's already slower.
@export_range(0.0, 30.0, 0.1) var drift_speed := 3.0
## m/s² lost while easing down to drift speed.
@export_range(0.0, 50.0, 0.1) var drift_slowdown := 6.0
## Sideways slide speed of a fully built drift, as a multiple of steer_speed.
@export_range(0.0, 3.0, 0.05) var drift_steer_scale := 1.4
## Seconds a drift takes to build fully with the stick centred.
@export_range(0.05, 10.0, 0.05) var drift_build_time := 2.5
## Seconds a drift takes to build fully with the stick pushed the drift's way
## (away from the throw side).
@export_range(0.05, 10.0, 0.05) var drift_build_time_pushed := 0.5
## Seconds a full drift takes to unwind with the stick pushed fully against
## it (toward the throw side): fighting the drift turns it back slowly. Half a
## push fights at half the speed.
@export_range(0.05, 10.0, 0.05) var drift_counter_time := 2.0
## How far fighting the drift can take it past straight, toward the throw
## side, as a share of a full slide (0 = only back to straight).
@export_range(0.0, 1.0, 0.05) var drift_counter_limit := 0.3
## Seconds a full drift takes to unwind to straight after switching throw
## sides (or starting a drift while steering the other way), whatever the
## stick does. Past straight, the usual rates apply.
@export_range(0.05, 10.0, 0.05) var drift_unwind_time := 0.3
## Seconds a full drift takes to ease back to straight after the throw is
## released, with the stick centred. Steering takes over at once.
@export_range(0.05, 10.0, 0.05) var drift_recovery_time := 1.0
## Extra body swing toward the direction of travel while drifting.
@export_range(0.0, 3.0, 0.05) var drift_yaw_scale := 1.3
## Extra lean into the turn while drifting.
@export_range(0.0, 3.0, 0.05) var drift_lean_scale := 1.5

@export_group("Look")
## How far the body turns toward its sideways motion (0 = never, 1 = fully).
@export_range(0.0, 1.0, 0.01) var yaw_amount := 0.6
## Body roll at full sideways speed, in degrees.
@export_range(0.0, 45.0, 0.5) var max_lean_degrees := 12.0
## How quickly yaw and lean catch up (higher is snappier).
@export_range(0.1, 40.0, 0.1) var tilt_response := 10.0
## Creaky side-to-side rock, in degrees, at max speed.
@export_range(0.0, 10.0, 0.1) var wobble_degrees := 2.0
## Rocks per second at max speed.
@export_range(0.0, 10.0, 0.1) var wobble_frequency := 3.0
## Up-and-down bounce at max speed, in metres.
@export_range(0.0, 0.5, 0.005) var bounce_height := 0.04
@export_range(0.05, 2.0, 0.01) var wheel_radius := 0.3

@export_group("Running into characters")
## Share of the cart's speed lost when it hits a standing character.
@export_range(0.0, 1.0, 0.05) var ram_slowdown := 0.35
## How fast a hit character flies forward, as a multiple of the cart's speed.
@export_range(0.0, 5.0, 0.05) var ram_push := 1.1
## Upward speed given to a hit character, in m/s.
@export_range(0.0, 20.0, 0.1) var ram_lift := 3.0
## Sideways speed pushing it off the cart's line, in m/s, so it doesn't get
## up right in front of the cart.
@export_range(0.0, 10.0, 0.1) var ram_sideways := 3.5
## How hard the cart lurches, in degrees.
@export_range(0.0, 45.0, 0.5) var bump_degrees := 10.0
## Seconds the lurch takes to die away.
@export_range(0.05, 3.0, 0.05) var bump_time := 0.45
## Share of the cart's speed lost when it hits a hovering mushroom bird.
@export_range(0.0, 1.0, 0.05) var bird_slowdown := 0.5

@export_group("Knocked off")
## m/s² the cart loses braking to a stop while the elf is off.
@export_range(0.0, 50.0, 0.1) var knock_off_braking := 12.0
## Seconds from being knocked off until the elf starts hopping back on.
@export_range(0.1, 10.0, 0.05) var knock_off_time := 1.5
## How far out to the side the elf lands, in metres.
@export_range(0.0, 5.0, 0.05) var knock_off_distance := 1.2
## Seconds the elf's tumble onto the road takes.
@export_range(0.05, 2.0, 0.05) var knock_off_fall_time := 0.4
## Seconds the hop back into the seat takes.
@export_range(0.05, 2.0, 0.05) var climb_back_time := 0.3
## How high the elf's tumble and hop arc, in metres.
@export_range(0.0, 3.0, 0.05) var knock_off_arc_height := 0.8

## Metres travelled along the chunk's path.
var progress := 0.0
## Characters run into so far.
var rams := 0
## Metres right of the path's center (negative is left).
var lateral_offset := 0.0
## Current forward speed, in m/s.
var speed := 0.0
## Current sideways speed, in m/s.
var lateral_velocity := 0.0
## Which way the cart is drifting: -1 toward the left, 1 toward the right, 0
## not drifting. While drifting it's slower forward and the drift winds toward
## this side (never back the other way). The Thrower sets this while a throw
## is charging (away from the throw side).
var drift_side := 0
## The drift as built so far: -1 full slide left, 1 full slide right, 0
## straight. Moves toward drift_side while drifting, and eases back to 0 after
## the drift ends (unless the player steers). Keeps its value at the road
## edge, so the cart stays angled while it scrapes.
var drift := 0.0

var _yaw := 0.0
var _lean := 0.0
## drift_side last frame, to catch a drift starting or switching sides.
var _last_drift_side := 0
## True while a drift that's swung the wrong way (after a side switch, or
## started against the steering) is unwinding fast to straight.
var _unwinding := false
var _wobble_phase := 0.0
## Lurch left from a collision, 1 right after it, fading to 0.
var _bump := 0.0
var _bump_phase := 0.0
## True once halt() is called: rolling to a stop, ignoring input.
var _halted := false
## True from knock_off() until the elf is back in its seat.
var _knocked_off := false
## Seconds since knock_off().
var _knock_time := 0.0
## Where the elf lies on the road (world space), and how it lies there.
var _elf_landing := Transform3D.IDENTITY
## The elf's world transform when it was knocked off, and when it started
## hopping back.
var _elf_fall_start := Transform3D.IDENTITY
var _elf_climb_start := Transform3D.IDENTITY
## The cart's flat forward axis and the side (-1 left, 1 right) the elf fell
## to, for its spin.
var _knock_forward := Vector3.FORWARD
var _knock_side := 1.0
var _climbing := false

@onready var _body: Node3D = $Body
@onready var _wheels: Array[Node3D] = [$Body/WheelFL, $Body/WheelFR, $Body/WheelBL, $Body/WheelBR]
@onready var _elf: Node3D = $Body/Elf
## The elf's transform in its seat, restored exactly when it climbs back.
@onready var _elf_rest: Transform3D = _elf.transform


func _ready() -> void:
	add_to_group(&"cart")
	speed = cruise_speed
	_place()
	$Hitbox.body_entered.connect(_on_hitbox_body_entered)


func _process(delta: float) -> void:
	if chunk == null:
		return
	_update_speed(delta)
	_update_steering(delta)
	_advance(delta)
	_place()
	_animate_body(delta)
	_update_knock_off(delta)


## Rolls the cart to a stop (at halt_braking) and ignores steering and
## speed input from then on. For the end of a route.
func halt() -> void:
	_halted = true


func is_halted() -> bool:
	return _halted


## Knocks the elf off the cart, away from [param from]: it tumbles onto the
## road, the cart brakes to a stop and ignores steering, and after
## knock_off_time the elf hops back on. Does nothing while already off.
func knock_off(from: Vector3) -> void:
	if _knocked_off:
		return
	_knocked_off = true
	_climbing = false
	_knock_time = 0.0
	# Stop any slide or drift at once, so the cart only rolls straight on.
	lateral_velocity = 0.0
	drift = 0.0
	_unwinding = false
	var up := global_basis.y.normalized()
	var right := global_basis.x.normalized()
	_knock_forward = up.cross(right).normalized()
	# Away from whatever hit it; straight on picks the right (no random roll,
	# which would shift every later seeded roll).
	_knock_side = -signf((from - global_position).dot(right))
	if _knock_side == 0.0:
		_knock_side = 1.0
	# Moved to world space so it stays where it lands while the cart rolls on.
	_elf.top_level = true
	_elf_fall_start = _elf.global_transform
	var lying := Basis(_knock_forward, _knock_side * PI * 0.5) * global_basis.orthonormalized()
	var radius := 0.22
	var mesh := (_elf as MeshInstance3D).mesh if _elf is MeshInstance3D else null
	if mesh is CapsuleMesh:
		radius = (mesh as CapsuleMesh).radius
	_elf_landing = Transform3D(lying, global_position + right * _knock_side * knock_off_distance + up * radius)
	knocked_off.emit(from)


## True from knock_off() until the elf is back in its seat.
func is_knocked_off() -> bool:
	return _knocked_off


## Where the elf lands (or landed) on the road after the last knock_off().
func elf_landing_position() -> Vector3:
	return _elf_landing.origin


func max_offset() -> float:
	return maxf(0.0, chunk.half_width() - edge_margin)


## The cart's current velocity in world space: forward along the road
## (following hills) plus its sideways steering speed.
func world_velocity() -> Vector3:
	return -global_basis.z * speed + global_basis.x * lateral_velocity


func _update_speed(delta: float) -> void:
	if _knocked_off:
		# No min_speed while the elf is off: the cart stops.
		speed = move_toward(speed, 0.0, knock_off_braking * delta)
		return
	if _halted:
		speed = move_toward(speed, 0.0, halt_braking * delta)
		return
	var throttle := Input.get_axis("brake", "accelerate")
	if is_drifting() and throttle >= 0.0:
		# Ease down to drift speed; accelerating does nothing mid-drift.
		speed = move_toward(speed, minf(speed, drift_speed), drift_slowdown * delta)
	elif throttle > 0.0:
		speed = move_toward(speed, max_speed, acceleration * throttle * delta)
	elif throttle < 0.0:
		speed = move_toward(speed, min_speed, braking * -throttle * delta)
	else:
		speed = move_toward(speed, cruise_speed, settle_rate * delta)
	speed = clampf(speed, min_speed, max_speed)


func is_drifting() -> bool:
	return drift_side != 0


## How far the body is turned from the road's direction, in radians
## (positive is turned left). This is the swing you see, smoothed.
func body_yaw() -> float:
	return _yaw


func _update_steering(delta: float) -> void:
	var steer := 0.0 if _halted or _knocked_off else Input.get_axis("steer_left", "steer_right")
	if is_drifting():
		if drift_side != _last_drift_side:
			if _last_drift_side == 0 and drift == 0.0:
				# Start from how the cart is already sliding, not from straight.
				drift = clampf(lateral_velocity / maxf(steer_speed * drift_steer_scale, 0.001), -1.0, 1.0)
			# Swung the wrong way for the new drift: unwind that part fast.
			_unwinding = drift * drift_side < 0.0
		_build_drift(steer, delta)
	elif drift != 0.0:
		if is_zero_approx(steer):
			# Drift just ended: ease out of it rather than snapping straight.
			drift = move_toward(drift, 0.0, delta / drift_recovery_time)
		else:
			drift = 0.0
	if is_drifting() or drift != 0.0:
		# Follows the drift closely; the drift's own pace sets the feel.
		lateral_velocity = move_toward(lateral_velocity, _drift_slide(),
				maxf(steer_acceleration, steer_damping) * delta)
	else:
		var target := steer * steer_speed
		var rate := steer_damping
		if not is_zero_approx(steer):
			rate = steer_acceleration
			# Reversing direction uses the stronger rate, so counter-steering feels snappy.
			if not is_zero_approx(lateral_velocity) and signf(steer) != signf(lateral_velocity):
				rate = maxf(steer_acceleration, steer_damping)
		lateral_velocity = move_toward(lateral_velocity, target, rate * delta)
	_last_drift_side = drift_side
	if not is_drifting():
		_unwinding = false

	var limit := max_offset()
	lateral_offset += lateral_velocity * delta
	if absf(lateral_offset) >= limit:
		lateral_offset = clampf(lateral_offset, -limit, limit)
		# Hitting the edge kills sideways speed into it, so there's no sticky push-back.
		if signf(lateral_velocity) == signf(lateral_offset):
			lateral_velocity = 0.0


## Moves the drift for [param steer]: centred builds it toward drift_side
## slowly, pushed the drift's way builds it fast, pushed against it fights it
## back slowly, up to drift_counter_limit past straight. After a side switch
## a wrong-way drift first unwinds fast to straight.
func _build_drift(steer: float, delta: float) -> void:
	if _unwinding:
		drift = move_toward(drift, 0.0, delta / drift_unwind_time)
		if drift * drift_side >= 0.0:
			_unwinding = false
		return
	var along := steer * drift_side
	if along >= 0.0:
		var build_time := lerpf(drift_build_time, drift_build_time_pushed, along)
		drift = move_toward(drift, float(drift_side), delta / build_time)
	else:
		var counter := -drift_side * drift_counter_limit
		drift = move_toward(drift, counter, -along * delta / drift_counter_time)


## Sideways velocity of the drift as built so far.
func _drift_slide() -> float:
	return drift * steer_speed * drift_steer_scale


func _advance(delta: float) -> void:
	progress += speed * delta
	var length := chunk.get_length()
	if progress >= length:
		reached_end.emit()
		progress = fmod(progress, length) if loop_at_end and length > 0.0 else length


## Snap onto the road at the current progress and offset.
func _place() -> void:
	if chunk == null:
		return
	var frame := chunk.frame_at(progress)
	frame.origin += frame.basis.x * lateral_offset
	global_transform = chunk.global_transform * frame


func _animate_body(delta: float) -> void:
	var speed_ratio := speed / maxf(max_speed, 0.001)
	# While drifting (or easing out of one), look by the drift as built rather
	# than the real slide, so the cart stays angled while it scrapes along the
	# road edge and eases straight afterwards.
	var drift_look := is_drifting() or drift != 0.0
	var slide := _drift_slide() if drift_look else lateral_velocity
	# Clamped so drifting's faster sideways speed doesn't add lean on top of
	# drift_lean_scale.
	var steer_ratio := clampf(slide / maxf(steer_speed, 0.001), -1.0, 1.0)
	var blend := 1.0 - exp(-tilt_response * delta)

	# Turn the nose toward the direction of travel; lean into the turn.
	var travel_yaw := -atan2(slide, maxf(speed, 0.001))
	var yaw_scale := drift_yaw_scale if drift_look else 1.0
	var lean_scale := drift_lean_scale if drift_look else 1.0
	_yaw = lerpf(_yaw, travel_yaw * yaw_amount * yaw_scale, blend)
	_lean = lerpf(_lean, -steer_ratio * deg_to_rad(max_lean_degrees) * lean_scale, blend)

	_wobble_phase = fmod(_wobble_phase + TAU * wobble_frequency * speed_ratio * delta, TAU)
	var wobble := sin(_wobble_phase) * deg_to_rad(wobble_degrees) * speed_ratio
	var bounce := absf(sin(_wobble_phase)) * bounce_height * speed_ratio

	_bump = move_toward(_bump, 0.0, delta / bump_time)
	_bump_phase += delta * 28.0
	var lurch := sin(_bump_phase) * deg_to_rad(bump_degrees) * _bump * _bump
	_body.rotation = Vector3(-lurch * 0.6, _yaw, _lean + wobble + lurch)
	_body.position.y = bounce

	var spin := speed * delta / wheel_radius
	for wheel: Node3D in _wheels:
		wheel.rotate_object_local(Vector3.RIGHT, -spin)


## Tumbles the elf onto the road, waits, then hops it back into its seat.
func _update_knock_off(delta: float) -> void:
	if not _knocked_off:
		return
	_knock_time += delta
	if _knock_time < knock_off_time:
		var t := clampf(_knock_time / knock_off_fall_time, 0.0, 1.0)
		var origin := _elf_fall_start.origin.lerp(_elf_landing.origin, t)
		origin += Vector3.UP * knock_off_arc_height * 4.0 * t * (1.0 - t)
		# A full roll plus the quarter turn it ends lying on.
		var spin := Basis(_knock_forward, _knock_side * TAU * t)
		var turned := spin * _elf_fall_start.basis.orthonormalized().slerp(_elf_landing.basis, t)
		_elf.global_transform = Transform3D(turned.orthonormalized(), origin)
		return
	if not _climbing:
		_climbing = true
		_elf_climb_start = _elf.global_transform
	var seat := _body.global_transform * _elf_rest
	var u := clampf((_knock_time - knock_off_time) / climb_back_time, 0.0, 1.0)
	if u >= 1.0:
		_elf.top_level = false
		_elf.transform = _elf_rest
		_knocked_off = false
		_climbing = false
		if not _halted:
			speed = min_speed
		climbed_back.emit()
		return
	var hop := _elf_climb_start.origin.lerp(seat.origin, u)
	hop += Vector3.UP * knock_off_arc_height * 4.0 * u * (1.0 - u)
	var turn := _elf_climb_start.basis.orthonormalized().slerp(seat.basis.orthonormalized(), u)
	_elf.global_transform = Transform3D(turn, hop)


func _on_hitbox_body_entered(body: Node3D) -> void:
	var bird := MushroomBird.from_collider(body)
	var character := Character.from_collider(body)
	if bird == null and character == null:
		return
	# Physics can report a stale overlap the first frame a body exists (from
	# where it was before being placed), so make sure it's really here.
	var gap := Vector2(body.global_position.x - global_position.x, body.global_position.z - global_position.z)
	if gap.length() > 2.5:
		return
	if bird:
		_ram_bird(bird)
		return
	var forward := -global_basis.z
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	# Off to whichever side of the cart it was on.
	var right := Vector3.UP.cross(forward) * -1.0
	var side := signf((body.global_position - global_position).dot(right))
	if side == 0.0:
		side = 1.0 if randf() < 0.5 else -1.0
	var push := forward * maxf(speed, min_speed) * ram_push + right * side * ram_sideways + Vector3.UP * ram_lift
	if not character.can_be_rammed():
		return
	if character.state == Character.State.DOWN:
		# Already tumbling: just shove it along. Each body part would count
		# again otherwise.
		character.ram(push)
		return
	character.ram(push)
	_slow_by(ram_slowdown)
	_bump = 1.0
	_bump_phase = 0.0
	rams += 1
	rammed.emit(character, body.global_position + Vector3.UP * 0.8)


## Loses [param share] of the speed, down to min_speed. A bump never speeds
## the cart up, as when something walks into it while it's stopped (knocked
## off or halted).
func _slow_by(share: float) -> void:
	speed = minf(speed, maxf(min_speed, speed * (1.0 - share)))


## Ran into a mushroom bird: it squawks and flies off, and the cart slows
## hard and lurches. Scores nothing.
func _ram_bird(bird: MushroomBird) -> void:
	if not bird.is_active():
		return
	var at := bird.global_position
	bird.ram()
	_slow_by(bird_slowdown)
	_bump = 1.0
	_bump_phase = 0.0
	rammed_bird.emit(bird, at)
