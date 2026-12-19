extends GameTest
## Knocking the elf off the cart (CartController.knock_off()): the elf
## tumbles onto the road on the side away from the hit, the cart brakes to a
## stop and ignores steering, a charging throw is dropped without throwing and
## no new one starts, a second knock while off changes nothing, and after
## knock_off_time plus the hop the elf is back in its exact seat and the cart
## drives on (but stays stopped if halted while off). The camera kicks and
## dust puffs up (HitFeedback).

var level: Node3D
var cart: CartController
var thrower: Thrower
var elf: Node3D
var throws := 0
var knocks := 0
var climbs := 0
## Seconds since the first knock_off().
var elapsed := 0.0


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(3)
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	elf = cart.get_node("Body/Elf")
	var rig: CameraRig = level.get_node("CameraRig")
	var feedback: HitFeedback = level.get_node("HitFeedback")
	var rest := elf.transform
	thrower.thrown.connect(func(_p: Package) -> void: throws += 1)
	cart.knocked_off.connect(func(_from: Vector3) -> void: knocks += 1)
	cart.climbed_back.connect(func() -> void: climbs += 1)

	# Steering works before the knock (so the "ignored" check below can fail).
	await wait_seconds(0.3)
	var offset_before := cart.lateral_offset
	_key(KEY_D, true)
	await wait_seconds(0.3)
	_key(KEY_D, false)
	check("steering moves the cart while seated", absf(cart.lateral_offset - offset_before) > 0.3,
			"%.2f -> %.2f" % [offset_before, cart.lateral_offset])
	await wait_seconds(0.5)

	# Charge a throw, then get knocked off from the right mid-charge.
	Input.action_press("throw_right")
	await wait_seconds(0.3)
	check("charging before the knock", thrower.is_charging())
	var supply := thrower.packages
	var speed_before := cart.speed
	var kick_before := rig._kick
	cart.knock_off(cart.global_position + cart.global_basis.x * 1.0)
	check("is_knocked_off() after knock_off()", cart.is_knocked_off())
	var expected_kick := minf(1.0, kick_before + feedback.knock_off_kick_strength)
	check("the camera kicks", feedback.knock_off_kick_strength > 0.0 and rig._kick >= expected_kick - 0.01,
			"kick %.2f -> %.2f (strength %.2f)" % [kick_before, rig._kick, feedback.knock_off_kick_strength])
	check("the charge is dropped at once", not thrower.is_charging() and thrower.charge == 0.0,
			"charging side %d, charge %.2f" % [thrower.charging_side, thrower.charge])
	await _wait(0.1)
	check("no new charge while off, button still held", not thrower.is_charging())
	Input.action_release("throw_right")
	await _wait(0.1)
	check("no throw from the cancelled charge", throws == 0 and thrower.packages == supply,
			"%d thrown, supply %d -> %d" % [throws, supply, thrower.packages])
	Input.action_press("throw_left")
	await _wait(0.2)
	check("a throw input while off doesn't charge", not thrower.is_charging())
	Input.action_release("throw_left")
	await _wait(0.1)
	check("a throw input while off doesn't throw", throws == 0 and thrower.packages == supply,
			"%d thrown, supply %d -> %d" % [throws, supply, thrower.packages])

	# The elf lands on the road to the left (away from the hit on the right).
	await _wait_until(cart.knock_off_fall_time + 0.05)
	var to_elf := elf.global_position - cart.global_position
	var side := to_elf.dot(cart.global_basis.x)
	var height := to_elf.dot(cart.global_basis.y)
	check("the elf lands away from the hit", side < -cart.knock_off_distance * 0.6,
			"%.2f m to the right (knock_off_distance %.2f)" % [side, cart.knock_off_distance])
	check("the elf lies on the road", height < 0.4, "%.2f m up" % height)
	var landing := cart.elf_landing_position()
	var puffs := 0
	for c: Node in feedback.get_children():
		if c is CPUParticles3D and (c as Node3D).global_position.distance_to(landing) < 0.1:
			puffs += 1
	check("dust puffs where the elf lands", puffs == 1, "%d bursts there" % puffs)

	# A second knock while off does nothing (doesn't restart the timer).
	await _wait_until(0.6)
	cart.knock_off(cart.global_position - cart.global_basis.x * 1.0)
	check("a second knock doesn't emit again", knocks == 1, "%d" % knocks)

	# The cart brakes to a stop.
	await _wait_until(speed_before / cart.knock_off_braking + 0.1)
	check("the cart stops", cart.speed == 0.0,
			"%.2f m/s, %.2f s after the knock from %.2f" % [cart.speed, elapsed, speed_before])

	# Steering is ignored while off.
	var offset_off := cart.lateral_offset
	_key(KEY_D, true)
	await _wait(0.4)
	_key(KEY_D, false)
	check("steering doesn't move the cart while off", absf(cart.lateral_offset - offset_off) < 0.01,
			"%.3f -> %.3f" % [offset_off, cart.lateral_offset])
	check("still knocked off before knock_off_time", cart.is_knocked_off() and climbs == 0)

	# Back on after knock_off_time plus the hop, from the first knock.
	var back_at := cart.knock_off_time + cart.climb_back_time
	await _wait_until(back_at - 0.05)
	check("still off just before the hop ends", cart.is_knocked_off())
	await _wait_until(back_at + 0.1)
	check("back on after knock_off_time + climb_back_time", not cart.is_knocked_off(),
			"%.2f s after the first knock" % elapsed)
	check("the elf is back in its exact seat", elf.transform.is_equal_approx(rest) and not elf.top_level,
			"%s vs %s" % [elf.transform.origin, rest.origin])
	check("climbed_back emitted once", climbs == 1, "%d" % climbs)
	var speed_back := cart.speed
	await _wait(0.5)
	check("the cart drives on", speed_back >= cart.min_speed - 0.01 and cart.speed > speed_back,
			"%.2f -> %.2f m/s" % [speed_back, cart.speed])
	await _wait(1.0)
	check("climbed_back still emitted once", climbs == 1 and knocks == 1,
			"%d climbs, %d knocks" % [climbs, knocks])

	# Halted while off: the elf still climbs back, but the cart stays stopped.
	cart.knock_off(cart.global_position + cart.global_basis.x * 1.0)
	await wait_seconds(0.2)
	cart.halt()
	await wait_seconds(cart.knock_off_time + cart.climb_back_time + 0.3)
	check("halted while off: the elf climbs back", not cart.is_knocked_off() and climbs == 2,
			"off %s, %d climbs" % [cart.is_knocked_off(), climbs])
	check("halted while off: the cart stays stopped", cart.speed == 0.0, "%.2f m/s" % cart.speed)


## Presses or releases a key (steering by key, not injected actions; see
## tests/CLAUDE.md).
func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


## Waits [param seconds], counting them in elapsed.
func _wait(seconds: float) -> void:
	var frames := ceili(seconds * FPS)
	await wait_frames(frames)
	elapsed += float(frames) / FPS


## Waits until [param seconds] after the first knock.
func _wait_until(seconds: float) -> void:
	if seconds > elapsed:
		await _wait(seconds - elapsed)
