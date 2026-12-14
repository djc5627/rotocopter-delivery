extends GameTest
## BoardDeliveries: each way a package reaches a customer has its result,
## emitted once through delivered with a popup. A doorstep miss breaks the
## window and the customer keeps waiting ("window"); handing over then serves
## them and mends it ("handed_over"); a doorstep hit ("doorstep"); a mailbox
## catch ("mailbox", given a fresh package); a mailbox miss on the lawn
## ("lawn", they walk out and pick it up); a bystander hit ("bonk"). Lobs onto
## the lawn and into the mailbox of a home with no waiting customer aren't
## deliveries. Builds its own scene: a floor, a GreyboxHome facing +Z with a
## yard, a customer on its doorstep, a bystander, an elf (no camera, so W
## walks toward -Z) and the BoardDeliveries node, added before the elf.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const BYSTANDER_AT := Vector3(8, 0, 6)
const HIT := 0.0
const MISS := 0.99

var world: Node3D
var elf: Elf
var home: GreyboxHome
var customer: Character
var bystander: Character
var deliveries: BoardDeliveries
var results: Array = []
var thrown: Array = []
var landed := {}


func run() -> void:
	# Written for aim assist on (it defaults to off).
	SoftLock.enabled = true
	_build_scene()
	await wait_frames(3)
	deliveries.delivered.connect(func(result: String, at_home: GreyboxHome, at: Vector3) -> void:
		results.append({result = result, home = at_home, position = at}))
	elf.package_thrown.connect(func(package: Package, target: Dictionary) -> void:
		thrown.append([package, target])
		package.landed.connect(func(at: Vector3, collider: Object) -> void:
			if landed.is_empty():
				landed = {position = at, collider = collider}, CONNECT_ONE_SHOT))

	await _window()
	await _handed_over()
	await _doorstep()
	await _mailbox()
	await _lawn()
	await _bonk()
	await _no_customer()
	await _elf_already_there()
	await _late_elf()


## A doorstep miss: the aimed-at window breaks, the customer still waits.
func _window() -> void:
	results.clear()
	var result := await _throw(MISS, customer.global_position, Vector3(0, 0, 1), 2.0)
	if result.is_empty():
		return
	var window: int = result.target.get("window", -1)
	check("window: it was a doorstep miss", result.target.get("kind") == SoftLock.Kind.DOORSTEP
			and result.target.get("hit") == false and window >= 0, str(result.target.get("hit")))
	await wait_seconds(1.0)
	_check_once("window", "Window!")
	check("window: the window it was aimed at breaks", home.is_window_broken(window), "window %d" % window)
	check("window: the customer still waits", customer.wants_package()
			and home.customer == customer)


## Handing over to the customer from the window miss: served, windows mended.
func _handed_over() -> void:
	results.clear()
	check("handed over: a window is broken before", home.is_window_broken(0) or home.is_window_broken(1))
	_give_package()
	_place(customer.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time + 0.2)
	await _key(KEY_SPACE, false)
	await wait_seconds(1.0)
	_check_once("handed_over", "Handed over!")
	check("handed over: the customer is served", customer.has_package)
	check("handed over: the windows are mended", not home.is_window_broken(0)
			and not home.is_window_broken(1))


func _doorstep() -> void:
	_new_customer()
	await wait_frames(2)
	results.clear()
	var result := await _throw(HIT, customer.global_position, Vector3(0, 0, 1), 2.0)
	if result.is_empty():
		return
	await wait_seconds(1.0)
	_check_once("doorstep", "Doorstep!")
	check("doorstep: the customer is served", customer.has_package
			and customer.carried_package() == result.package)


func _mailbox() -> void:
	_new_customer()
	await wait_frames(2)
	results.clear()
	var result := await _throw(HIT, home.get_mailbox().global_position, Vector3(0, 0, 1), 3.5)
	if result.is_empty():
		return
	check("mailbox: the mailbox zone caught it", result.collider == home.get_mailbox_zone(),
			_name(result.collider))
	await wait_frames(5)
	check("mailbox: the customer is served with a fresh package", customer.has_package
			and customer.carried_package() != null and customer.carried_package() != result.package)
	await wait_seconds(1.0)
	_check_once("mailbox", "Mailbox!")


func _lawn() -> void:
	_new_customer()
	await wait_frames(2)
	results.clear()
	var result := await _throw(MISS, home.get_mailbox().global_position, Vector3(0, 0, 1), 3.5)
	if result.is_empty():
		return
	check("lawn: it was a mailbox miss", result.target.get("kind") == SoftLock.Kind.MAILBOX
			and result.target.get("hit") == false)
	await wait_frames(2)
	check("lawn: the customer goes to pick it up", customer.state == Character.State.COLLECTING,
			"state %d" % customer.state)
	_check_once("lawn", "Lawn…")
	var package: Package = result.package
	for i in 300:
		if customer.carried_package() == package or customer.state == Character.State.INFLATING:
			break
		await wait_frames(1)
	check("lawn: the customer walks to it and is served", customer.has_package
			and customer.state == Character.State.INFLATING and customer.carried_package() == package,
			"state %d" % customer.state)
	await wait_seconds(0.5)
	check("lawn: still only one result", results.size() == 1, "%d" % results.size())


func _bonk() -> void:
	results.clear()
	var result := await _throw(HIT, bystander.global_position, Vector3(1, 0, 0), 3.0)
	if result.is_empty():
		return
	await wait_seconds(1.0)
	_check_once("bonk", "Bonk!")
	check("bonk: the bystander went down", bystander.state != Character.State.WALKING,
			"state %d" % bystander.state)


## With no waiting customer, lobs onto the lawn and the mailbox are graded on
## this home but deliver nothing. Lobs pass through the mailbox's zone (posting
## is a hold), so one onto the mailbox lands as lawn.
func _no_customer() -> void:
	if is_instance_valid(customer) and customer.wants_package():
		customer.queue_free()
	home.customer = null
	await wait_frames(2)
	var space := elf.get_world_3d().direct_space_state
	for lob: Array in [["the lawn", home.global_position + Vector3(1.0, 0, 1.2), Delivery.Tier.SLOPPY],
			["the mailbox", home.get_mailbox().global_position, Delivery.Tier.SLOPPY]]:
		results.clear()
		var at: Vector3 = lob[1]
		var result := await _lob_onto(at)
		if result.is_empty():
			continue
		check("no customer: a lob onto %s isn't caught by the mailbox" % lob[0],
				result.collider != home.get_mailbox_zone(), _name(result.collider))
		var grade := Delivery.grade(space, result.position, result.collider)
		check("no customer: a lob onto %s is graded on this home" % lob[0], grade.home == home
				and grade.tier == lob[2], "tier %s on %s" % [Delivery.tier_name(grade.tier), grade.home])
		await wait_seconds(1.0)
		check("no customer: a lob onto %s isn't a delivery" % lob[0], results.is_empty(),
				str(results))


## A BoardDeliveries made after the elf is in the tree still watches it.
func _elf_already_there() -> void:
	deliveries.queue_free()
	await wait_frames(1)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	deliveries.delivered.connect(func(result: String, at_home: GreyboxHome, at: Vector3) -> void:
		results.append({result = result, home = at_home, position = at}))
	await wait_frames(2)
	_new_customer()
	await wait_frames(2)
	results.clear()
	_give_package()
	_place(customer.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.hand_over_time + 0.2)
	await _key(KEY_SPACE, false)
	await wait_seconds(1.0)
	check("a later BoardDeliveries: the elf is watched", customer.has_package
			and results.map(func(r: Dictionary) -> String: return r.result) == ["handed_over"], str(results))


## An elf added after BoardDeliveries has been running (a player joining)
## is watched too: its hand-over is a delivery.
func _late_elf() -> void:
	await wait_seconds(0.5)
	_place(Vector3(15, 0, 15), Vector3(0, 0, -1))
	var late: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	late.player_index = 2
	late.position = Vector3(-10, 0, 12)
	world.add_child(late)
	_new_customer()
	await wait_frames(3)
	results.clear()
	late._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())
	late.global_position = customer.global_position + Vector3(0, 0, 1.0)
	late.velocity = Vector3.ZERO
	late.rotation.y = 0.0
	await wait_frames(2)
	await _key(KEY_ENTER, true)
	await wait_seconds(late.hand_over_time + 0.2)
	await _key(KEY_ENTER, false)
	await wait_seconds(1.0)
	check("an elf that joins later is watched", customer.has_package
			and results.map(func(r: Dictionary) -> String: return r.result) == ["handed_over"], str(results))


func _check_once(result: String, text: String) -> void:
	var names := results.map(func(r: Dictionary) -> String: return r.result)
	check("%s: delivered once with \"%s\"" % [result, result], names == [result], str(names))
	var home_ok: bool = results.size() == 1 and (results[0].home == (null if result == "bonk" else home))
	check("%s: delivered names the home" % result, home_ok)
	var full := deliveries.popup_text(result)
	check("%s: the popup says \"%s\"" % [result, text], full.begins_with(text)
			and deliveries.last_popup_text == full and _has_popup(full), deliveries.last_popup_text)


func _has_popup(text: String) -> bool:
	for child in deliveries.get_children():
		if child is Label3D and BoardDeliveries.shown_popup_text(child as Label3D) == text:
			var label := child as Label3D
			return label.billboard == BaseMaterial3D.BILLBOARD_ENABLED and label.outline_size > 0
	return false


## Throws at whatever the elf locks onto from [param distance] out from
## [param toward] along [param out], standing still, with [param roll] forced.
## Returns {package, target, position, collider}, or {}.
func _throw(roll: float, toward: Vector3, out: Vector3, distance: float) -> Dictionary:
	_give_package()
	elf.forced_roll = roll
	thrown.clear()
	landed = {}
	var dir := _flat(out).normalized()
	var press_at := toward + dir * distance
	press_at.y = 0.0
	_place(press_at, -dir)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	if thrown.is_empty():
		check("the tap throws", false, "carrying %s" % elf.is_carrying())
		return {}
	var result := {package = thrown[0][0], target = thrown[0][1]}
	if not await _wait_landed():
		return {}
	result.position = landed.position
	result.collider = landed.collider
	return result


## Lobs so the package comes down at [param at]: the elf stands lob_distance
## out along +Z, facing -Z, with nothing to lock onto.
func _lob_onto(at: Vector3) -> Dictionary:
	_give_package()
	thrown.clear()
	landed = {}
	var place := at + Vector3(0, 0, elf.lob_distance)
	place.y = 0.0
	_place(place, Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	if thrown.is_empty() or thrown[0][1].has("kind"):
		check("the tap lobs", false, "thrown %d" % thrown.size())
		return {}
	if not await _wait_landed():
		return {}
	return {position = landed.position, collider = landed.collider}


func _wait_landed() -> bool:
	for i in 240:
		if not landed.is_empty():
			break
		await wait_frames(1)
	check("the package lands", not landed.is_empty())
	return not landed.is_empty()


func _give_package() -> void:
	if not elf.is_carrying():
		elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())


## A fresh customer on the doorstep (one still waiting there is removed).
func _new_customer() -> void:
	if is_instance_valid(customer) and customer.wants_package():
		customer.queue_free()
	customer = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer


func _build_scene() -> void:
	world = Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	home = (load(HOME_SCENE) as PackedScene).instantiate()
	home.has_yard = true
	world.add_child(home)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(10, 0, 12)
	# Throws here start beside the mailbox: no mailbox holds (mailbox_hold_test has those).
	elf.mailbox_range = 0.0
	world.add_child(elf)
	_new_customer()
	bystander = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	bystander.routine = Character.Routine.STAND
	bystander.position = BYSTANDER_AT
	world.add_child(bystander)


## Puts the elf at [param at], facing [param facing] (flat), standing still.
func _place(at: Vector3, facing: Vector3) -> void:
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	var dir := _flat(facing).normalized()
	elf.rotation.y = atan2(-dir.x, -dir.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _name(collider: Object) -> String:
	if collider == null:
		return "nothing"
	return (collider as Node).name if collider is Node else str(collider)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
