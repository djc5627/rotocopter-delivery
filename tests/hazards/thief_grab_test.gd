extends GameTest
## Thief grab: a dashing thief that gets within grab_range of the cart takes
## exactly one package from the supply, knocks the elf off, holds the package
## over its head ("Mine!") and flees diagonally ahead, out towards its side of
## the cart, no faster than flee_speed. Once the elf is back on, the cart
## gains on it, and it's gone after flee_time. With an empty supply it still
## knocks the elf off and flees ("Bah!"), carrying nothing.

## Metres along the road the cart is put at, past the first bird.
const CART_DISTANCE := 14.0
## Metres ahead of the cart the thief's spot goes.
const SPOT_AHEAD := 6.0
## The spot is this far right of the cart's lane, and may only dash
## SPOT_REACH back towards it, so it grabs clearly to the right of the cart.
const SPOT_SIDE := 0.7
const SPOT_REACH := 0.4

var level: Node3D
var cart: CartController
var thrower: Thrower
var thief: Thief
var knocks := 0
## Thief and cart positions, and the side of the cart the thief was on
## (1 right, -1 left), when the elf was knocked off.
var grab_thief := Vector3.ZERO
var grab_cart := Vector3.ZERO
var grab_side := 0.0


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(3)
	remove_thieves()
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	var chunk: Chunk = level.get_node("TestChunk")
	check("the thrower joins the thrower group", get_first_node_in_group(&"thrower") == thrower)
	cart.knocked_off.connect(_on_knocked_off)
	cart.progress = CART_DISTANCE
	cart._place()
	thief = (load("res://entities/hazards/thief/thief.tscn") as PackedScene).instantiate()
	level.add_child(thief)
	_place_thief(chunk)
	var spot := thief.spot()
	var forward := -spot.basis.z
	var right := spot.basis.x

	# The cart drives into it.
	var supply := thrower.packages
	check("starts with packages to steal", supply > 0, "%d" % supply)
	if not await _wait_for_grab(3.0):
		check("grabs when the cart reaches it", false, "no knock_off within 3 s")
		return
	check("takes exactly one package", thrower.packages == supply - 1,
			"supply %d -> %d" % [supply, thrower.packages])
	check("the elf is knocked off at the grab", cart.is_knocked_off())
	check("knocked_off emitted once", knocks == 1, "%d times" % knocks)
	check("is_carrying() after the grab", thief.is_carrying())
	check("HeldPackage shows", (thief.get_node("Visual/HeldPackage") as Node3D).visible)
	check("shouts Mine!", _shouted("Mine!"))
	check("flees after the grab", thief.is_fleeing() and thief.is_active())
	var elapsed := 0.0

	# Flees ahead and out to its side, no faster than flee_speed.
	var before := thief.global_position
	await wait_seconds(0.5)
	elapsed += 0.5
	var step := thief.global_position - before
	check("no faster than flee_speed", Vector2(step.x, step.z).length() <= thief.flee_speed * 0.5 + 0.05,
			"%.2f m in 0.5 s (flee_speed %.1f)" % [Vector2(step.x, step.z).length(), thief.flee_speed])
	await wait_seconds(0.5)
	elapsed += 0.5
	var ahead := (thief.global_position - grab_thief).dot(forward)
	var out := (thief.global_position - grab_thief).dot(right) * grab_side
	check("runs ahead of where it grabbed", ahead > 0.5, "%.2f m ahead" % ahead)
	check("runs out towards its side of the cart", out > 0.2,
			"%.2f m out (side %+.0f)" % [out, grab_side])
	check("the supply only dropped once while the cart stayed near", thrower.packages == supply - 1 and knocks == 1,
			"supply %d -> %d, %d knocks" % [supply, thrower.packages, knocks])

	# Once the elf is back on, the cart gains on it.
	var back_after := cart.knock_off_time + cart.climb_back_time + 0.05
	await wait_seconds(back_after - elapsed)
	elapsed = back_after
	check("the elf is back on", not cart.is_knocked_off())
	var gap_back := _gap(forward)
	await wait_seconds(thief.flee_time - 0.1 - elapsed)
	elapsed = thief.flee_time - 0.1
	check("still fleeing just before flee_time", thief.is_fleeing())
	var gap_end := _gap(forward)
	check("the cart gains on the fleeing thief", gap_end < gap_back,
			"gap %.2f m when back on -> %.2f m at the end" % [gap_back, gap_end])

	await wait_seconds(0.3)
	check("gone after flee_time: inactive", not thief.is_active())
	check("gone after flee_time: hidden", not thief.visible)
	check("gone after flee_time: not hittable", thief.collision_layer == 0,
			"layer %d" % thief.collision_layer)
	check("gone after flee_time: not carrying", not thief.is_carrying())

	# Empty supply: it still knocks the elf off and flees, with nothing.
	thrower.add_packages(-thrower.packages)
	_place_thief(chunk)
	if not await _wait_for_grab(3.0):
		check("grabs with an empty supply", false, "no knock_off within 3 s")
		return
	check("empty supply: knocks the elf off", cart.is_knocked_off() and knocks == 2,
			"%d knocks" % knocks)
	check("empty supply: supply stays 0", thrower.packages == 0, "%d" % thrower.packages)
	check("empty supply: not carrying", not thief.is_carrying())
	check("empty supply: HeldPackage hidden", not (thief.get_node("Visual/HeldPackage") as Node3D).visible)
	check("empty supply: shouts Bah!", _shouted("Bah!"))
	var empty_from := thief.global_position
	await wait_seconds(0.5)
	var fled := (thief.global_position - empty_from).dot(-thief.spot().basis.z)
	check("empty supply: still flees", thief.is_fleeing() and fled > 0.5, "%.2f m ahead" % fled)


## Puts the thief's spot SPOT_AHEAD in front of the cart, SPOT_SIDE right of
## its lane, able to dash only SPOT_REACH.
func _place_thief(chunk: Chunk) -> void:
	var frame := chunk.global_transform * chunk.frame_at(cart.progress + SPOT_AHEAD)
	var spot := Transform3D(frame.basis, frame.origin + frame.basis.x * (cart.lateral_offset + SPOT_SIDE))
	thief.set_spot(spot, SPOT_REACH)


## Waits until the elf is knocked off, up to [param timeout] seconds.
func _wait_for_grab(timeout: float) -> bool:
	var before := knocks
	var frames := int(timeout * 60.0)
	for i in frames:
		await wait_frames(1)
		if knocks > before:
			return true
	return false


func _on_knocked_off(_from: Vector3) -> void:
	knocks += 1
	grab_thief = thief.global_position
	grab_cart = cart.global_position
	grab_side = signf((grab_thief - grab_cart).dot(thief.spot().basis.x))


## Metres the thief is ahead of the cart along the road.
func _gap(forward: Vector3) -> float:
	return (thief.global_position - cart.global_position).dot(forward)


func _shouted(text: String) -> bool:
	for child in level.get_children():
		if child is Label3D and (child as Label3D).text == text:
			return true
	return false
