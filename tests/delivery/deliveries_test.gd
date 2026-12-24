extends GameTest
## Deliveries: each way a package reaches a customer has its result,
## emitted once through delivered with a popup. Handing over serves them and
## mends any broken window ("handed_over"); a straight throw caught by the
## customer ("doorstep"); a mailbox hold ("mailbox", given a fresh package);
## a straight throw onto the lawn ("lawn", they walk out and pick it up); a
## throw at a bystander ("bonk"). Throws onto the lawn and the mailbox of a
## home with no waiting customer aren't deliveries. The money table holds the
## spec's pay: $12 a hand-over, $10 a doorstep, mailbox or lawn delivery, and
## $0 for everything else (thieves, pests, wrong items, stolen boxes); a $0
## result pops only its word. Builds its own scene: a
## floor, a Home facing +Z with a yard, a customer on its doorstep, a
## bystander, an elf (no camera, so W walks toward -Z) and the Deliveries
## node, added before the elf.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const BYSTANDER_AT := Vector3(8, 0, 6)
## The spec's pay (day flow and money, 2026-12-19).
const SPEC_PAY := {
	"handed_over": 12, "doorstep": 10, "mailbox": 10, "lawn": 10,
	"thief": 0, "thief_bonk": 0, "pest": 0, "pest_bonk": 0,
	"wrong_item": 0, "wrong_house": 0, "stolen": 0, "eaten": 0, "bonk": 0,
}

var world: Node3D
var elf: Elf
var home: Home
var customer: Character
var bystander: Character
var deliveries: Deliveries
var results: Array = []
var thrown: Array = []
var landed := {}
## The elf's own mailbox_range, before the test turns holds off for throws.
var mailbox_range := 0.0


func run() -> void:
	_build_scene()
	await wait_frames(3)
	deliveries.delivered.connect(func(result: String, at_home: Home, at: Vector3) -> void:
		results.append({result = result, home = at_home, position = at}))
	elf.package_thrown.connect(func(package: Package, target: Dictionary) -> void:
		thrown.append([package, target])
		package.landed.connect(func(at: Vector3, collider: Object) -> void:
			if landed.is_empty():
				landed = {position = at, collider = collider}, CONNECT_ONE_SHOT))

	_money_table()
	await _handed_over()
	await _doorstep()
	await _mailbox()
	await _lawn()
	await _bonk()
	await _no_customer()
	await _elf_already_there()
	await _late_elf()


## A fresh Deliveries pays the spec's money, and pops "+$N" only for pay.
func _money_table() -> void:
	var fresh := Deliveries.new()
	for result: String in SPEC_PAY:
		check("pay: %s is $%d" % [result, SPEC_PAY[result]], int(fresh.points.get(result, -1)) == SPEC_PAY[result],
				"$%d" % int(fresh.points.get(result, -1)))
	check("pay: no window result", not fresh.points.has("window"), str(fresh.points.keys()))
	check("pay: a hand-over pops just \"+$12\"", fresh.popup_text("handed_over") == "+$12",
			fresh.popup_text("handed_over"))
	check("pay: a whacked beetle pops nothing", fresh.popup_text("pest").is_empty(),
			fresh.popup_text("pest"))
	fresh.free()


## Handing over to the customer: served, and a broken window mended.
func _handed_over() -> void:
	results.clear()
	var money := deliveries.score
	home.break_window(0)
	check("handed over: a window is broken before", home.is_window_broken(0))
	_give_package()
	_place(customer.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(0.3)
	await _key(KEY_SPACE, false)
	await wait_seconds(1.0)
	_check_once("handed_over")
	check("handed over: adds its pay", deliveries.score - money == int(deliveries.points.handed_over),
			"+$%d" % (deliveries.score - money))
	check("handed over: the customer is served", customer.has_package)
	check("handed over: the windows are mended", not home.is_window_broken(0)
			and not home.is_window_broken(1))


func _doorstep() -> void:
	_new_customer()
	await wait_frames(2)
	results.clear()
	var result := await _throw(customer.global_position, Vector3(0, 0, 1))
	if result.is_empty():
		return
	await wait_seconds(1.0)
	_check_once("doorstep")
	check("doorstep: the customer is served", customer.has_package
			and customer.carried_package() == result.package)


## Held at the mailbox: posted, and the customer gets a fresh package.
func _mailbox() -> void:
	_new_customer()
	await wait_frames(2)
	results.clear()
	elf.mailbox_range = mailbox_range
	_give_package()
	var posted := elf.carried_package()
	_place(home.get_mailbox().global_position + Vector3(0, 0, 0.8), Vector3(0, 0, -1))
	await wait_frames(2)
	check("mailbox: the elf is at the mailbox", elf.is_at_mailbox())
	await _key(KEY_SPACE, true)
	await wait_seconds(elf.mailbox_hold_time + 0.2)
	await _key(KEY_SPACE, false)
	elf.mailbox_range = 0.0
	await wait_frames(5)
	check("mailbox: the customer is served with a fresh package", customer.has_package
			and customer.carried_package() != null and customer.carried_package() != posted)
	await wait_seconds(1.0)
	_check_once("mailbox")


## Thrown onto the lawn beside the customer: they walk out and pick it up.
func _lawn() -> void:
	_new_customer()
	await wait_frames(2)
	results.clear()
	var result := await _throw(customer.global_position + Vector3(1.3, 0, 0.9), Vector3(0, 0, 1))
	if result.is_empty():
		return
	check("lawn: it landed on the ground", Character.from_collider(result.collider) == null,
			_name(result.collider))
	await wait_frames(2)
	check("lawn: the customer goes to pick it up", customer.state == Character.State.COLLECTING,
			"state %d" % customer.state)
	_check_once("lawn")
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
	var result := await _throw(bystander.global_position, Vector3(1, 0, 0))
	if result.is_empty():
		return
	await wait_seconds(1.0)
	_check_once("bonk")
	check("bonk: the bystander went down", bystander.state != Character.State.WALKING,
			"state %d" % bystander.state)


## With no waiting customer, a throw onto the ground in front of the home, or onto
## its mailbox (which throws pass through), delivers nothing.
func _no_customer() -> void:
	if is_instance_valid(customer) and customer.wants_package():
		customer.queue_free()
	home.customer = null
	await wait_frames(2)
	for lob: Array in [["the lawn", home.global_position + Vector3(1.0, 0, 1.2)],
			["the mailbox", home.get_mailbox().global_position]]:
		results.clear()
		var result := await _lob_onto(lob[1])
		if result.is_empty():
			continue
		check("no customer: a lob onto %s isn't caught by the mailbox" % lob[0],
				result.collider != home.get_mailbox_zone(), _name(result.collider))
		await wait_seconds(1.0)
		check("no customer: a lob onto %s isn't a delivery" % lob[0], results.is_empty(),
				str(results))


## A Deliveries made after the elf is in the tree still watches it.
func _elf_already_there() -> void:
	deliveries.queue_free()
	await wait_frames(1)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	deliveries.delivered.connect(func(result: String, at_home: Home, at: Vector3) -> void:
		results.append({result = result, home = at_home, position = at}))
	await wait_frames(2)
	_new_customer()
	await wait_frames(2)
	results.clear()
	_give_package()
	_place(customer.global_position + Vector3(0, 0, 1.0), Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_seconds(0.3)
	await _key(KEY_SPACE, false)
	await wait_seconds(1.0)
	check("a later Deliveries: the elf is watched", customer.has_package
			and results.map(func(r: Dictionary) -> String: return r.result) == ["handed_over"], str(results))


## An elf added after Deliveries has been running (a player joining)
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
	await wait_seconds(0.3)
	await _key(KEY_ENTER, false)
	await wait_seconds(1.0)
	check("an elf that joins later is watched", customer.has_package
			and results.map(func(r: Dictionary) -> String: return r.result) == ["handed_over"], str(results))


## [param result] came once, and popped its money and nothing else.
func _check_once(result: String) -> void:
	var names := results.map(func(r: Dictionary) -> String: return r.result)
	check("%s: delivered once" % result, names == [result], str(names))
	var home_ok: bool = results.size() == 1 and (results[0].home == (null if result == "bonk" else home))
	check("%s: delivered names the home" % result, home_ok)
	var pay := int(deliveries.points[result])
	if pay == 0:
		check("%s: pops nothing" % result, deliveries.popup_text(result).is_empty() and _popups().is_empty(),
				str(_popups()))
		return
	check("%s: pops only its money" % result, _popups() == ["+$%d" % pay], str(_popups()))
	check("%s: the customer says nothing" % result, customer.get_children().filter(
			func(node: Node) -> bool: return node is Label3D).is_empty())


## The text of every popup still up.
func _popups() -> Array:
	return deliveries.get_children().filter(func(node: Node) -> bool:
		return node is Label3D and not node.is_queued_for_deletion()).map(
		func(node: Node) -> String: return (node as Label3D).text)


## Throws straight at [param toward] from free_throw_distance out along
## [param out], standing still. Returns {package, target, position,
## collider}, or {}.
func _throw(toward: Vector3, out: Vector3) -> Dictionary:
	_give_package()
	thrown.clear()
	landed = {}
	var dir := _flat(out).normalized()
	var press_at := toward + dir * elf.free_throw_distance
	press_at.y = 0.0
	_place(press_at, -dir)
	await wait_frames(2)
	await _key(KEY_F, true)
	await _key(KEY_F, false)
	if thrown.is_empty():
		check("the tap throws", false, "carrying %s" % elf.is_carrying())
		return {}
	var result := {package = thrown[0][0], target = thrown[0][1]}
	if not await _wait_landed():
		return {}
	result.position = landed.position
	result.collider = landed.collider
	return result


## Throws so the package comes down at [param at]: the elf stands
## free_throw_distance out along +Z, facing -Z.
func _lob_onto(at: Vector3) -> Dictionary:
	_give_package()
	thrown.clear()
	landed = {}
	var place := at + Vector3(0, 0, elf.free_throw_distance)
	place.y = 0.0
	_place(place, Vector3(0, 0, -1))
	await wait_frames(2)
	await _key(KEY_F, true)
	await _key(KEY_F, false)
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
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(10, 0, 12)
	# Throws here start beside the mailbox: no mailbox holds, except in _mailbox().
	mailbox_range = elf.mailbox_range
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
