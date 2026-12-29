extends GameTest
## Grab and Use each do their own work. Use beside a beetle whacks it and Grab
## doesn't; Grab beside a bin takes from it and Use doesn't. With a package,
## Use throws it and Grab sets it down at the feet (a big box too). An
## unpacked item goes the same two ways. Beside the right customer, holding Grab
## hands over and Use throws. Both on one frame: only Grab. The keys are Space
## and F for player 1, Enter and "/" (or numpad 0) for player 2, and joining
## with A or X triggers neither button until it's released.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const LAMP := "res://data/items/lamp.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
## Open floor, away from the home at the origin.
const SPOT := Vector3(0, 0, 14)

var world: Node3D
var elf: Elf
var elf2: Elf
var thrown := 0
var handed := 0


func run() -> void:
	world = make_world(Vector3(60, 1, 60))
	elf = add_scene(ELF_SCENE, SPOT, world) as Elf
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = Vector3(20, 0, 20)
	world.add_child(elf2)
	elf.package_thrown.connect(func(_p: Package, _t: Dictionary) -> void: thrown += 1)
	elf.package_handed_over.connect(func(_p: Package, _c: Character) -> void: handed += 1)
	await wait_frames(3)
	await _beetle()
	await _bin()
	await _package(null)
	await _package(make_big_item(FISHBOWL))
	await _item()
	await _both_at_once()
	await _customer()
	await _keys()
	await _join()


func _beetle() -> void:
	await _reset()
	var pest := add_scene(PEST_SCENE, SPOT + Vector3.FORWARD * 1.2, world) as Pest
	# One hit beats it: how many it takes is pest_health_test.gd's.
	pest.max_health = 1
	pest.start(PackedVector3Array([pest.position]), PackedVector3Array())
	pest.set_physics_process(false)
	await wait_frames(2)
	check("setup: the beetle is Use's target, not Grab's", elf.use_target() == pest and elf.grab_target() == null,
			"use %s, grab %s" % [elf.use_target(), elf.grab_target()])
	await _tap("p1_grab")
	check("Grab beside a beetle doesn't whack it", pest.is_active() and elf.grab_presses == 1,
			"state %d, %d presses" % [pest.state(), elf.grab_presses])
	await _tap("p1_use")
	check("Use beside a beetle whacks it", pest.state() == Pest.State.DOWN, "state %d" % pest.state())
	pest.free()


func _bin() -> void:
	await _reset()
	var bin := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	bin.item = load(LAMP) as DeliveryItem
	bin.position = SPOT + Vector3.FORWARD
	world.add_child(bin)
	await wait_frames(2)
	check("setup: the bin is Grab's target, not Use's", elf.grab_target() == bin and elf.use_target() == null,
			"grab %s, use %s" % [elf.grab_target(), elf.use_target()])
	await _tap("p1_use")
	check("Use beside a bin takes nothing", not elf.is_carrying() and bin.taken == 0, "taken %d" % bin.taken)
	await _tap("p1_grab")
	check("Grab beside a bin takes its item", elf.is_carrying() and bin.taken == 1, "taken %d" % bin.taken)
	bin.free()


## A package (a big box when [param item] is big): Grab sets it down, Use throws it.
func _package(item: DeliveryItem) -> void:
	await _reset()
	var package := _give(item, true)
	var label := "a big box" if package.is_big() else "a package"
	check("setup: %s is%s big" % [label, "" if item else "n't"], package.is_big() == (item != null))
	await wait_frames(2)
	await _tap("p1_grab")
	await wait_seconds(1.0)
	var ahead := flat(package.global_position - elf.global_position)
	check("Grab sets %s down at the feet, with no throw" % label, thrown == 0 and not elf.is_carrying()
			and absf(ahead.length() - package.body_size().z * 0.5
			- (elf.set_down_distance - Package.ITEM_SIZE.z * 0.5)) < 0.05 and ahead.z < 0.0,
			"%d thrown, carrying %s, %s ahead" % [thrown, elf.is_carrying(), ahead])
	var bottom := package.global_position.y - package.box_size().y * 0.5
	check("%s stands upright on the ground, loose" % label, absf(bottom) < 0.06
			and package.global_basis.y.normalized().y > 0.99 and package.loose_time() > 0.5,
			"bottom %.2f, up %s, loose %.2f" % [bottom, package.global_basis.y.normalized(), package.loose_time()])
	await _reset()
	package = _give(item, true)
	await wait_frames(2)
	await _tap("p1_use")
	check("Use throws %s" % label, thrown == 1 and not elf.is_carrying(),
			"%d thrown, carrying %s" % [thrown, elf.is_carrying()])
	await wait_seconds(1.0)
	var reach := elf.big_lob_distance if item else elf.free_throw_distance
	var went := flat(package.global_position - elf.global_position).length()
	check("and %s lands well past the feet" % label, went > reach * 0.8 and went > elf.set_down_distance + 0.15,
			"%.2f m" % went)


func _item() -> void:
	await _reset()
	var item := _give(load(LAMP) as DeliveryItem, false)
	await wait_frames(2)
	await _tap("p1_use")
	check("Use throws an unpacked item", not elf.is_carrying() and thrown == 1 and item.is_flying()
			and elf.use_presses == 1, "carrying %s, %d thrown" % [elf.carried_package(), thrown])
	await _reset()
	_give(load(LAMP) as DeliveryItem, false)
	await wait_frames(2)
	await _tap("p1_grab")
	check("Grab sets it down", not elf.is_carrying() and thrown == 0)


## Both going down together at a counter box: Grab takes it, and Use doesn't
## throw it on the same frame.
func _both_at_once() -> void:
	await _reset()
	var counter := add_scene(COUNTER_SCENE, SPOT + Vector3.FORWARD, world) as PackageCounter
	await wait_frames(2)
	var package := _give(null, true)
	elf._let_go()
	counter.add_package(package)
	elf.global_position = flat(package.global_position) + Vector3.BACK * 0.8
	await wait_frames(2)
	check("setup: Grab's target is the counter box", elf.grab_target() == package, "%s" % elf.grab_target())
	elf.touch_grab = true
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_grab = false
	elf.touch_use = false
	await wait_frames(2)
	check("both at once: only Grab acts", elf.carried_package() == package and thrown == 0
			and elf.grab_presses == 1 and elf.use_presses == 1,
			"carrying %s, %d thrown" % [elf.carried_package(), thrown])
	counter.free()


func _customer() -> void:
	var home := add_scene(HOME_SCENE, Vector3.ZERO, world) as Home
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer
	var beside := flat(customer.position) + Vector3(0, 0, 1.0)
	await _reset(beside)
	# Use, held as long as a hand-over takes, throws at once and hands nothing over.
	customer.catches_throws = false
	_give(null, true)
	await wait_frames(2)
	check("setup: the customer is in hand-over reach", elf._hand_over.has_target())
	Input.action_press("p1_use")
	await wait_frames(3)
	var threw := thrown
	await wait_seconds(0.3)
	Input.action_release("p1_use")
	check("beside the customer Use throws, and hands nothing over", threw == 1 and handed == 0,
			"%d thrown, %d handed over" % [threw, handed])
	await _reset(beside)
	customer.free()
	customer = (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer
	_give(null, true)
	await wait_frames(2)
	Input.action_press("p1_grab")
	await wait_seconds(0.3)
	Input.action_release("p1_grab")
	check("beside the customer Grab hands over, with no throw", handed == 1 and thrown == 0
			and customer.has_package, "%d handed over, %d thrown" % [handed, thrown])


## [key, elf, is it Use].
func _keys() -> void:
	for each: Array in [[KEY_SPACE, elf, false], [KEY_F, elf, true], [KEY_ENTER, elf2, false],
			[KEY_KP_ENTER, elf2, false], [KEY_SLASH, elf2, true], [KEY_KP_0, elf2, true]]:
		await _reset()
		var event := InputEventKey.new()
		event.physical_keycode = each[0]
		event.pressed = true
		Input.parse_input_event(event)
		await wait_frames(2)
		var mine: Elf = each[1]
		var other := elf2 if mine == elf else elf
		var grabs := 0 if each[2] else 1
		check("%s is player %d's %s only" % [OS.get_keycode_string(each[0]), mine.player_index,
				"Use" if each[2] else "Grab"], mine.grab_presses == grabs and mine.use_presses == 1 - grabs
				and other.grab_presses == 0 and other.use_presses == 0,
				"%d grabs, %d uses" % [mine.grab_presses, mine.use_presses])
		event = event.duplicate()
		event.pressed = false
		Input.parse_input_event(event)
		await wait_frames(2)


## Joins elf 1 with each button in turn; holding the join press, the other
## button already works, and after letting go so does the join button.
func _join() -> void:
	var join := PlayerJoin.new()
	world.add_child(join)
	await wait_frames(2)
	for button: JoyButton in [JOY_BUTTON_X, JOY_BUTTON_A]:
		await _reset()
		elf.joypad_id = -1
		var label := "X" if button == JOY_BUTTON_X else "A"
		await _joy(button, true)
		await wait_frames(5)
		check("joining with %s joins and triggers neither button" % label, elf.joypad_id == 0
				and elf.grab_presses == 0 and elf.use_presses == 0 and not elf.grab_held() and not elf.use_held(),
				"joypad %d, %d grabs, %d uses" % [elf.joypad_id, elf.grab_presses, elf.use_presses])
		await _joy(button, false)
		await _joy(button, true)
		var uses := 1 if button == JOY_BUTTON_X else 0
		check("%s pressed again is %s only" % [label, "Use" if uses else "Grab"],
				elf.use_presses == uses and elf.grab_presses == 1 - uses,
				"%d grabs, %d uses" % [elf.grab_presses, elf.use_presses])
		await _joy(button, false)
	PlayerJoin.forget_all()


## Empty-handed at [param at] facing -Z, out of any cooldown, no packages
## lying about, counts at 0.
func _reset(at := SPOT) -> void:
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	await wait_seconds(elf.whack_cooldown + 0.1)
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	await wait_frames(2)
	thrown = 0
	handed = 0
	for each: Elf in [elf, elf2]:
		each.grab_presses = 0
		each.use_presses = 0


## Puts a new package of [param item] in the elf's arms.
func _give(item: DeliveryItem, packed: bool) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = packed
	elf._pick_up(package)
	return package


func _tap(action: String) -> void:
	Input.action_press(action)
	await wait_frames(2)
	Input.action_release(action)
	await wait_frames(2)


func _joy(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
