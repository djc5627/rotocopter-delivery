extends GameTest
## Putting boxes in a crate by the copter by hand (ElfHandOver, ElfGrab). With sealed boxes in
## the arms, Grab facing an open crate within hand_over_range puts in every one it needs at
## once, the top ones first and no more than are missing, and the others stay in order. A
## customer who gets something comes before a crate, and a crate before a mailbox. A crate that
## needs none of it refuses, and nothing is set down. One that's coming down, full, leaving,
## behind the elf or too far off counts for nothing, and with loose items or empty hands Grab is
## as anywhere else. The outline goes round the tray of the crate that Grab is for.
##
## A bare world, made anew for each case: the elf at the origin facing -Z, driven with
## touch_grab and touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const CRATE_SCENE := "res://entities/copter/part_crate.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SIX := preload("res://data/copter/versions/six.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const LAMP := preload("res://data/items/lamp.tres")
const PARKED := Vector3(20, 0, 20)
## Where a crate stands unless the case is about where: ahead, and near enough that a box set
## down at the elf's feet would hop in by itself.
const AHEAD := Vector3(0, 0, -1.3)

var world: Node3D
var elf: Elf
## What was heard, in order: "in", "put 2" (boxes_put_in, with how many are in), "refused",
## "down" and "handed".
var heard: Array[String] = []


func run() -> void:
	Package.seal_fragile = false
	await _some_of_them()
	await _no_more_than_missing()
	await _refused()
	await _not_counted()
	await _two_crates()
	await _customer_first()
	await _wrong_customer_first()
	await _before_a_mailbox()
	await _changed_halfway()
	await _loose_and_empty()
	await _thrown()
	await _outlined()
	await _from_each_side()
	world.free()
	await wait_frames(1)


func _some_of_them() -> void:
	await _reset()
	var crate := await _crate(BOWL, 3, AHEAD)
	var stack := await _give([BOWL, JAR, BOWL])
	check("standing there puts nothing in", crate.count_in() == 0 and elf.carried_packages() == stack)
	await _press_grab()
	check("two of three: both go in and the wrong one stays", crate.count_in() == 2
			and elf.carried_packages() == [stack[1]], "%d in, %s" % [crate.count_in(), elf.carried_packages()])
	check("boxes_put_in comes once, after them, and nothing is set down", heard == ["in", "in", "put 2"], str(heard))
	await wait_seconds(crate.box_hop_time + 0.2)
	check("the ones in are gone", not is_instance_valid(stack[0]) and not is_instance_valid(stack[2]))


func _no_more_than_missing() -> void:
	await _reset()
	var crate := await _crate(BOWL, 2, AHEAD)
	var filled: Array[PartCrate] = []
	crate.filled.connect(func(from: PartCrate) -> void: filled.append(from))
	var stack := await _give([BOWL, JAR, BOWL])
	stack.append_array(await _give([BOWL]))
	await _press_grab()
	check("one more than it needs: the top two go in", crate.count_in() == 2 and filled == [crate]
			and elf.carried_packages() == stack.slice(0, 2), str(elf.carried_packages().map(stack.find)))
	check("and boxes_put_in comes once", heard == ["in", "in", "put 2"], str(heard))


func _refused() -> void:
	await _reset()
	var crate := await _crate(BOWL, 2, AHEAD)
	var stack := await _give([JAR, LAMP])
	# Something Grab would stack, were it not for the crate.
	var near := _package(JAR, Vector3(0.7, 0, 0))
	await wait_frames(2)
	check("only wrong ones: nothing is outlined for Grab", elf.shown_grab_target() == null
			and elf.outline().targets().is_empty() and not elf.hand_over().has_target())
	await _press_grab()
	check("only wrong ones: it refuses, and nothing moves or is set down", heard == ["refused"]
			and elf.carried_packages() == stack and crate.count_in() == 0 and not near.in_arms, str(heard))
	crate.float_off()
	await wait_frames(2)
	await _press_grab()
	check("setup: without the crate the near one is stacked", near.in_arms)


## Each needs the box, but isn't for Grab: it's set down as anywhere.
func _not_counted() -> void:
	for how: String in ["none", "coming down", "full", "leaving", "behind", "too far off"]:
		await _reset()
		var at := AHEAD
		if how == "behind":
			at = Vector3(0, 0, elf.hand_over_range - 0.1)
		elif how == "too far off":
			at = Vector3(0, 0, -elf.hand_over_range - 0.1)
		var crate: PartCrate = await _crate(BOWL, 1, at, how != "coming down")
		if how == "full":
			crate.take(_package(BOWL))
		elif how == "leaving":
			crate.spill()
		await _give([BOWL])
		heard.clear()
		await _press_grab()
		if how == "none":
			check("setup: one that counts takes it", heard == ["in", "put 1"], str(heard))
			continue
		# What's set down within take_range of an open one then goes in by itself.
		check("%s: the box is set down, and it isn't refused" % how, not elf.is_carrying()
				and heard.slice(0, 1) == ["down"] and not heard.has("refused") and not heard.has("put 1"), str(heard))


## The nearest that needs something, though a nearer one doesn't.
func _two_crates() -> void:
	await _reset()
	var nearer := await _crate(JAR, 2, Vector3(-0.85, 0, -1.0))
	var farther := await _crate(BOWL, 2, Vector3(0.85, 0, -1.3))
	var stack := await _give([BOWL, LAMP])
	check("setup: both are in reach and in front", _in_reach(nearer) and _in_reach(farther))
	await _press_grab()
	check("two crates: the one that needs something gets it", farther.count_in() == 1 and nearer.count_in() == 0
			and elf.carried_packages() == [stack[1]] and heard == ["in", "put 1"], str(heard))
	stack.append_array(await _give([JAR, BOWL]))
	await _press_grab()
	check("two crates that both need something: the nearer gets it", nearer.count_in() == 1
			and farther.count_in() == 1 and elf.carried_packages() == [stack[1], stack[3]], str(heard))


func _customer_first() -> void:
	await _reset()
	var crate := await _crate(BOWL, 2, Vector3(-0.8, 0, -1.0))
	var stack := await _give([BOWL, BOWL])
	var customer := _customer(BOWL, Vector3(0.8, 0, -1.6))
	await wait_frames(2)
	check("setup: the crate is nearer", _in_reach(crate) and elf.hand_over().holds_at() == customer)
	await _press_grab()
	check("a customer in reach comes first", customer.carried_package() == stack[1] and crate.count_in() == 0
			and elf.carried_packages() == [stack[0]] and heard == ["handed"], str(heard))
	await _press_grab()
	check("then the crate gets the other", crate.count_in() == 1 and not elf.is_carrying(), str(heard))


func _wrong_customer_first() -> void:
	await _reset()
	var crate := await _crate(BOWL, 2, Vector3(-0.8, 0, -1.0))
	var customer := _customer(LAMP, Vector3(0.8, 0, -1.6))
	await _give([JAR])
	await _press_grab()
	check("a wrong customer shakes their head before a crate refuses", customer.is_shaking_head()
			and heard.is_empty(), str(heard))
	await _give([BOWL])
	await wait_seconds(customer.head_shake_time + 0.2)
	await _press_grab()
	check("but a crate that needs something comes before them", crate.count_in() == 1
			and not customer.is_shaking_head(), str(heard))


func _before_a_mailbox() -> void:
	await _reset()
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.yard_depth = 4.0
	world.add_child(home)
	await wait_frames(2)
	home.customer = _customer(BOWL, home.customer_spot().origin)
	elf.global_position = flat(home.get_mailbox().global_position) + Vector3(0, 0, 0.8)
	await _give([BOWL])
	check("setup: it's at the mailbox", elf.is_at_mailbox())
	var beside := elf.global_position + Vector3(-1.3, 0, 0).rotated(Vector3.UP, -deg_to_rad(40.0))
	var crate := await _crate(BOWL, 1, beside)
	await wait_frames(2)
	check("a crate comes before a mailbox", not elf.is_at_mailbox() and elf.hand_over().holds_at() == crate,
			str(elf.hand_over().holds_at()))
	await _press_grab()
	check("and gets the box on the press", crate.count_in() == 1 and heard == ["in", "put 1"], str(heard))


## Whoever hears of the first box may close the crate, free it or empty the arms.
func _changed_halfway() -> void:
	for how: String in ["spilled", "freed", "knocked loose"]:
		await _reset()
		var crate := await _crate(BOWL, 3, AHEAD)
		var stack := await _give([JAR, BOWL, BOWL])
		crate.box_in.connect(_change.bind(how), CONNECT_ONE_SHOT)
		await _press_grab()
		if how == "spilled":
			check("closed after the first: the others stay in the arms", elf.carried_packages() == stack.slice(0, 2)
					and heard == ["in", "put 0"], "%s %s" % [heard, elf.carried_packages()])
		elif how == "freed":
			check("freed after the first: no error, and the wrong one stays", elf.carried_packages().has(stack[0]),
					str(heard))
		else:
			check("knocked loose after the first: only that one went in by hand", not elf.is_carrying()
					and heard.slice(0, 2) == ["in", "put 1"], str(heard))


func _change(crate: PartCrate, how: String) -> void:
	if how == "spilled":
		crate.spill()
	elif how == "freed":
		crate.queue_free()
	else:
		elf.knock_carried_loose(Vector3.BACK, 3.0)


func _loose_and_empty() -> void:
	await _reset()
	var crate := await _crate(BOWL, 2, AHEAD)
	var item := _package(BOWL, PARKED, false)
	elf._pick_up(item)
	await wait_frames(2)
	check("loose items: the crate isn't what Grab is for", not elf.hand_over().has_target()
			and elf.outline().targets().is_empty())
	await _press_grab()
	check("loose items: set down as anywhere", heard == ["down"] and not elf.is_carrying()
			and crate.count_in() == 0, str(heard))
	item.free()
	await wait_frames(2)
	await _press_grab()
	check("empty hands: nothing happens", heard == ["down"] and not elf.is_carrying(), str(heard))


## Use is still a throw.
func _thrown() -> void:
	await _reset()
	var crate := await _crate(BOWL, 2, Vector3(0, 0, -elf.hand_over_range + 0.1))
	var stack := await _give([BOWL, BOWL])
	var thrown: Array[Package] = []
	elf.package_thrown.connect(func(package: Package, _target: Dictionary) -> void: thrown.append(package))
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	check("Use throws the top one", thrown == [stack[1]] and elf.carried_packages() == [stack[0]]
			and crate.count_in() == 0 and heard.is_empty(), str(heard))


func _outlined() -> void:
	await _reset()
	var crate := await _crate(BOWL, 2, AHEAD)
	await _give([BOWL, JAR])
	var balloon := crate.get_node(^"Model/Balloon") as Node3D
	var shaker := crate.get_node(^"Model/Shaker") as Node3D
	check("setup: its balloon is still going up", balloon.is_visible_in_tree())
	check("the crate is what Grab is for", elf.hand_over().holds_at() == crate and elf.hand_over().has_target())
	check("it's outlined, and nothing else", elf.outline().targets() == ([crate] as Array[Node3D]),
			str(elf.outline().targets()))
	check("the tray and its part, not the balloon", _parts(shaker) > 1 and elf.outline().shown_count() == _parts(shaker),
			"%d of %d" % [elf.outline().shown_count(), _parts(shaker)])
	check("as with a customer, it isn't something to take or put its load on", elf.shown_grab_target() == null)
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	check("once it needs nothing more of what's held, the outline goes", crate.is_open()
			and elf.outline().targets().is_empty() and elf.outline().shown_count() == 0, str(elf.outline().targets()))
	await _give([BOWL])
	check("and it comes back with another", elf.outline().targets() == ([crate] as Array[Node3D]))
	crate.free()
	await wait_frames(2)
	check("a freed crate takes its outline along", elf.outline().targets().is_empty()
			and not elf.hand_over().has_target() and elf.hand_over().holds_at() == null)


## Walking into the solid crate from each side and corner, turned as the board's might be.
func _from_each_side() -> void:
	for i in 8:
		await _reset()
		var crate := await _crate(BOWL, 1, Vector3.ZERO)
		await _give([BOWL])
		var way := Vector2.UP.rotated(TAU * i / 8)
		elf.global_position = Vector3(-way.x, 0, -way.y) * 3.0
		elf.touch_move = way
		await wait_seconds(1.2)
		elf.touch_move = Vector2.ZERO
		await wait_frames(5)
		var away := flat(elf.global_position).length()
		check("side %d: it's stopped, and in reach" % i, away > 0.8 and elf.hand_over().holds_at() == crate,
				"%.2f m of %.2f" % [away, elf.hand_over_range])
		await _press_grab()
		check("side %d: the box goes in" % i, heard == ["in", "put 1"], str(heard))


func _in_reach(node: Node3D) -> bool:
	return flat(node.global_position - elf.global_position).length() <= elf.hand_over_range \
			and elf.faces(node.global_position)


## The showing meshes of [param node].
func _parts(node: Node3D) -> int:
	return node.find_children("*", "MeshInstance3D", true, false).filter(func(mesh: MeshInstance3D) -> bool:
			return mesh.mesh != null and mesh.is_visible_in_tree()).size()


func _press_grab() -> void:
	await after_grab()
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


## Puts packages of [param items] in the elf's arms, the first at the bottom.
func _give(items: Array[DeliveryItem]) -> Array[Package]:
	var stack: Array[Package] = []
	for item in items:
		stack.append(_package(item))
		elf._pick_up(stack[-1])
	await wait_frames(2)
	return stack


func _package(item: DeliveryItem, at := PARKED, packed := true) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.packed = packed
	package.lifetime = 0.0
	package.position = at + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


func _customer(item: DeliveryItem, at: Vector3) -> Character:
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.wanted_item = item
	customer.position = at
	world.add_child(customer)
	return customer


## A crate at [param at] that wants [param count] boxes of [param item], just landed or still
## high up.
func _crate(item: DeliveryItem, count: int, at: Vector3, landed := true) -> PartCrate:
	var crate := (load(CRATE_SCENE) as PackedScene).instantiate() as PartCrate
	crate.setup(SIX, item, count)
	crate.position = at
	crate.drop_time = 0.1 if landed else 60.0
	world.add_child(crate)
	crate.box_in.connect(func(_from: PartCrate) -> void: heard.append("in"))
	crate.refused.connect(func(_from: PartCrate) -> void: heard.append("refused"))
	if landed:
		await until(crate.has_landed, 5.0)
	await wait_frames(2)
	return crate


## A new world with an elf at the origin facing -Z, and nothing else.
func _reset() -> void:
	if world:
		world.free()
	heard.clear()
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf.boxes_put_in.connect(func(crate: PartCrate) -> void: heard.append("put %d" % crate.count_in()))
	elf.package_set_down.connect(func(_package: Package) -> void: heard.append("down"))
	elf.package_handed_over.connect(func(_package: Package, _to: Character) -> void: heard.append("handed"))
	await wait_frames(3)
