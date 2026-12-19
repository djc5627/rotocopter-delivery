extends GameTest
## The board thief steals and gets away: it walks in from its edge through its
## gate, takes the nearest package it may (a packed box on the counter, or one
## loose for loose_delay), carries the real one over its head and is freed with
## it back at the edge. It leaves alone packages that are too freshly loose, in
## an elf's arms, claimed by a customer, outside its area, or unpacked items,
## picks another when its target goes while it rummages, and with none left
## lurks beside the counter (taking the next one that turns up, leaving after
## lurk_time, and knocked over there, running off the usual way), or leaves at
## once with no counter.
## Each part builds its own world: a floor, a PackageCounter out in front
## facing +Z with packed lamp boxes in slots 0 to 2, and a thief coming in
## from +X.

const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const LAMP := "res://data/items/lamp.tres"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const THIEF_SCENE := "res://entities/hazards/board_thief/board_thief.tscn"
const COUNTER_AT := Vector3(0, 0, 15)
const EDGE := Vector3(9, 0, 18)
const GATE := Vector3(6, 0, 18)
const AREA := Rect2(-8, 12, 16, 12)

var world: Node3D
var counter: PackageCounter
var thief: BoardThief
var escapes := 0
var gones := 0


func run() -> void:
	_scene_sets_shared_exports()
	await _steals_from_the_counter()
	await _prefers_a_nearer_loose_package()
	await _what_is_stealable()
	await _target_goes_while_rummaging()
	await _nothing_left()
	await _lurks_at_the_counter()
	await _lurk_then_steal()
	await _lurk_then_leave()
	await _knocked_down_lurking()
	await _package_freed_while_carried()
	await _gets_round_things()


## Exports named as in Thief keep Thief's default unless the scene sets them
## (the scene inherits thief.tscn), so any with another default must be set.
func _scene_sets_shared_exports() -> void:
	var scene := load(THIEF_SCENE) as PackedScene
	var state := scene.get_state()
	var set_here := []
	for i in state.get_node_property_count(0):
		set_here.append(String(state.get_node_property_name(0, i)))
	var fresh := scene.instantiate()
	var mine := fresh.get_script() as Script
	fresh.free()
	var old := load("res://entities/hazards/thief/thief.gd") as Script
	var old_names := old.get_script_property_list().map(func(p: Dictionary) -> String: return p.name)
	var shared := 0
	var missing := []
	for property in mine.get_script_property_list():
		if not (property.usage & PROPERTY_USAGE_EDITOR) or not old_names.has(property.name):
			continue
		shared += 1
		if mine.get_property_default_value(property.name) != old.get_property_default_value(property.name) \
				and not set_here.has(property.name):
			missing.append(property.name)
	check("exports shared with Thief don't take its defaults", shared > 0 and missing.is_empty(),
			"%d shared, not set in the scene: %s" % [shared, missing])


func _steals_from_the_counter() -> void:
	await _build_world(true)
	var packages := counter.packages()
	var nearest := packages[2]
	check("slots 0 to 2 hold a box", packages[0] != null and packages[1] != null and nearest != null)
	var item := nearest.item
	# One that would age away while carried, were its ageing not paused.
	counter.package_lifetime = 0.5
	_start_thief()
	check("active from the start, at its edge", thief.is_active()
			and thief.global_position.distance_to(EDGE) < 0.1, "at %s" % thief.global_position)
	var zone := thief.get_node("BonkZone") as Area3D
	check("only its BonkZone can be hit", thief.collision_layer == 0
			and zone.collision_layer == Character.CHARACTER_LAYER and zone.collision_mask == 0
			and BoardThief.from_collider(zone) == thief and BoardThief.from_collider(thief) == thief
			and BoardThief.from_collider(counter.get_node("Body")) == null)
	await wait_seconds(0.5)
	var walked := EDGE.x - thief.global_position.x
	check("walks in at walk_speed", absf(walked - thief.walk_speed * 0.5) < 0.1, "%.2f m in 0.5 s" % walked)
	await _until(func() -> bool: return thief.state() == BoardThief.State.TAKING, 10.0)
	var stand := nearest.global_position + Vector3(0, 0, thief.shelf_stand_off)
	var off := _flat(stand - thief.global_position).length()
	check("stops within grab_range of in front of the nearest slot", off <= thief.grab_range, "%.2f m off" % off)
	await wait_seconds(thief.grab_time * 0.8)
	check("still rummaging just before grab_time", thief.state() == BoardThief.State.TAKING
			and thief.carried_package() == null)
	await wait_seconds(thief.grab_time * 0.2 + 0.1)
	check("takes the package nearest to it", thief.carried_package() == nearest,
			"carrying %s, wanted %s" % [thief.carried_package(), nearest])
	check("only that slot is empty", counter.packages()[2] == null and counter.packages()[0] == packages[0]
			and counter.packages()[1] == packages[1])
	check("it's still a packed box of its item, with no address", nearest.item == item and item != null
			and nearest.packed and nearest.address == null)
	check("it's out of group packages and touches nothing", not nearest.is_in_group(&"packages")
			and nearest.collision_layer == 0 and nearest.collision_mask == 0)
	var lifetime := nearest.lifetime
	check("its lifetime is left as it was", is_equal_approx(lifetime, counter.package_lifetime), "%.2f s" % lifetime)

	# An elf right beside it, raised so the package is within its pickup height.
	var elf := _add_elf(thief.global_position)
	# take() zeroed the package's loose time, so don't let the delay protect it.
	elf.walk_pickup_delay = 0.0
	var took := false
	var closest := INF
	for i in 50:
		elf.global_position = thief.global_position + Vector3(0.4, 1.0, 0)
		await wait_frames(1)
		took = took or elf.is_carrying()
		closest = minf(closest, _flat(nearest.global_position - elf.global_position).length())
	check("an elf beside it doesn't pick the package up", not took and closest < elf.walk_pickup_range
			and nearest.loose_time() >= 0.0, "closest %.2f m" % closest)
	elf.queue_free()
	check("still carried after longer than its lifetime", 50.0 / FPS > lifetime
			and is_instance_valid(nearest) and thief.carried_package() == nearest)
	var over := nearest.global_position - thief.global_position
	check("held over its head, in sight", _flat(over).length() < 0.2 and over.y > 1.5
			and nearest.is_visible_in_tree(), "%s from its feet" % over)

	var before := thief.global_position
	await wait_seconds(0.5)
	var ran := _flat(thief.global_position - before).length()
	check("runs off at flee_speed", absf(ran - thief.flee_speed * 0.5) < 0.1, "%.2f m in 0.5 s" % ran)
	var by_gate := INF
	var last := before
	for i in 600:
		if gones > 0:
			break
		by_gate = minf(by_gate, _flat(thief.global_position - GATE).length())
		last = thief.global_position
		await wait_frames(1)
	check("leaves through its gate, at its edge", by_gate < 0.1 and _flat(last - EDGE).length() < 0.1,
			"%.2f m from the gate, last at %s" % [by_gate, last])
	await wait_frames(3)
	check("escaped and gone are sent once", escapes == 1 and gones == 1, "%d, %d" % [escapes, gones])
	check("the thief and the package are freed", not is_instance_valid(thief) and not is_instance_valid(nearest))


func _prefers_a_nearer_loose_package() -> void:
	await _build_world(true)
	var loose := _add_loose(Vector3(3, 0.3, 18))
	await wait_seconds(0.1)
	_start_thief()
	await wait_seconds(thief.loose_delay)
	await _until(func() -> bool: return thief.carried_package() != null, 10.0)
	check("a loose package nearer than the counter is taken instead", thief.carried_package() == loose,
			"carrying %s" % thief.carried_package())
	check("the counter keeps its boxes", counter.packages().count(null) == counter.slot_count - 3)


func _what_is_stealable() -> void:
	await _build_world(false)
	_add_thief()
	var delay := thief.loose_delay
	thief.queue_free()
	var loose := _add_loose(Vector3(2, 0.3, 18))
	var outside := _add_loose(Vector3(AREA.end.x + 2.0, 0.3, 18))
	await wait_seconds(delay * 0.5)
	check("one loose for less than loose_delay is left alone", loose.loose_time() >= 0.0
			and not _stealable(delay).has(loose), "loose %.2f s" % loose.loose_time())
	await wait_seconds(delay * 0.5 + 0.1)
	check("the same one is stealable once loose that long", _stealable(delay).has(loose),
			"loose %.2f s" % loose.loose_time())
	check("one outside the area is left alone", outside.loose_time() >= delay
			and not _stealable(delay).has(outside))
	var customer := _add_character(Vector3(-6, 0, 18))
	customer.is_customer = true
	var claimed := _add_loose(Vector3(-3, 0.3, 18))
	await wait_seconds(delay + 0.1)
	check("before it's claimed, it's stealable", _stealable(delay).has(claimed))
	customer.claim(claimed)
	check("one a customer has claimed is left alone", not _stealable(delay).has(claimed)
			and claimed.is_in_group(&"packages"))
	var flying := _add_loose(Vector3(0, 0.3, 20))
	await wait_seconds(delay + 0.1)
	check("before it's thrown, it's stealable", _stealable(delay).has(flying))
	flying.freeze = true
	flying.launch(flying.global_position + Vector3.UP, Vector3.UP * 5.0)
	check("one in the air is left alone", flying.is_flying() and not _stealable(delay).has(flying))
	var elf := _add_elf(loose.global_position + Vector3(0.3, 0, 0))
	await wait_frames(5)
	check("one in an elf's arms is left alone", elf.carried_package() == loose
			and loose.loose_time() >= delay and loose.is_in_group(&"packages")
			and not _stealable(delay).has(loose), "loose_time %.2f s" % loose.loose_time())
	elf.queue_free()
	# An item lying loose: only once it's packed may it be taken.
	var unpacked := _add_loose(Vector3(-5, 0.3, 20))
	unpacked.item = load(LAMP) as DeliveryItem
	unpacked.packed = false
	var boxed := _add_loose(Vector3(5, 0.3, 20))
	boxed.item = load(LAMP) as DeliveryItem
	boxed.packed = true
	await wait_seconds(delay + 0.1)
	check("a packed box lying loose is stealable", _stealable(delay).has(boxed))
	check("an unpacked item lying loose is left alone", unpacked.loose_time() >= delay
			and unpacked.is_in_group(&"packages") and not _stealable(delay).has(unpacked),
			"loose %.2f s" % unpacked.loose_time())


func _target_goes_while_rummaging() -> void:
	await _build_world(true)
	_start_thief()
	await _until(func() -> bool: return thief.state() == BoardThief.State.TAKING, 10.0)
	var first := counter.packages()[2]
	var second := counter.packages()[1]
	# Taken off the counter, as an elf's button press does.
	var elf := _add_elf(COUNTER_AT + Vector3(0, 0, 6))
	elf._pick_up(counter.take(first))
	await wait_frames(2)
	check("its target taken, it stops rummaging or starts on another", thief.carried_package() == null
			and thief.is_active() and thief.state() != BoardThief.State.FLEEING, "state %d" % thief.state())
	await _until(func() -> bool: return thief.state() == BoardThief.State.TAKING, 10.0)
	# Freed under its hands.
	second.free()
	await wait_frames(2)
	var third := counter.packages()[0]
	await _until(func() -> bool: return thief.carried_package() != null, 10.0)
	check("it takes the one that's left", third != null and thief.carried_package() == third,
			"carrying %s" % thief.carried_package())
	check("the elf keeps the one it took", elf.carried_package() == first)


## No counter: with nothing left it leaves at once.
func _nothing_left() -> void:
	await _build_world(false)
	var loose := _add_loose(Vector3(0, 0.3, 18))
	_start_thief()
	await _until(func() -> bool: return thief.state() == BoardThief.State.SEEKING, 10.0)
	check("goes for the only package", thief.state() == BoardThief.State.SEEKING)
	loose.free()
	await wait_frames(2)
	check("with nothing left it leaves", thief.state() == BoardThief.State.FLEEING)
	check("shouting Drat!", _shouted("Drat!"))
	await _until(func() -> bool: return gones > 0, 10.0)
	await wait_frames(3)
	check("gone once, without escaped", gones == 1 and escapes == 0, "%d gone, %d escaped" % [gones, escapes])
	check("the empty-handed thief is freed", not is_instance_valid(thief))


func _lurks_at_the_counter() -> void:
	await _start_lurking()
	check("its target taken with nothing else, it lurks rather than leaving",
			thief.state() == BoardThief.State.LURKING and not _shouted("Drat!"), "state %d" % thief.state())
	# It comes in from +X, so the +X end; the last slot is the +X one.
	var expected := counter.slot_position(counter.slot_count - 1) + Vector3(thief.lurk_side_offset, 0, thief.shelf_stand_off)
	await _until(func() -> bool: return _flat(expected - thief.global_position).length() < 0.05, 10.0)
	var off := _flat(expected - thief.global_position).length()
	check("goes to the lurk point past the near end of the counter", off < 0.05, "%.2f m off" % off)
	var nearest_slot := INF
	for i in counter.slot_count:
		var stand := counter.slot_position(i) + Vector3(0, 0, thief.shelf_stand_off)
		nearest_slot = minf(nearest_slot, _flat(stand - thief.global_position).length())
	check("not in front of any slot", nearest_slot > thief.grab_range, "%.2f m from a slot's stand point" % nearest_slot)
	await wait_frames(2)
	check("shouting Hmm… when it gets there", _shouted("Hmm…"))
	await wait_seconds(thief.lurk_time * 0.9)
	var facing := -thief.global_basis.z
	check("still lurking just before lurk_time, not gone", thief.state() == BoardThief.State.LURKING
			and gones == 0 and _flat(expected - thief.global_position).length() < 0.05, "state %d" % thief.state())
	check("facing the counter", facing.dot(Vector3.FORWARD) > 0.9, "facing %s" % facing)


func _lurk_then_steal() -> void:
	await _start_lurking()
	await wait_seconds(2.0)
	check("lurking", thief.state() == BoardThief.State.LURKING, "state %d" % thief.state())
	counter.add_package(_box())
	var appeared: Package = counter.packages()[0]
	check("a box appears on the counter", appeared != null)
	await wait_frames(2)
	check("it goes for it at once", thief.state() == BoardThief.State.SEEKING
			or thief.state() == BoardThief.State.TAKING, "state %d" % thief.state())
	await _until(func() -> bool: return thief.carried_package() != null, 10.0)
	check("and steals it", appeared != null and thief.carried_package() == appeared,
			"carrying %s" % thief.carried_package())


func _lurk_then_leave() -> void:
	await _start_lurking()
	var lurk_time := thief.lurk_time
	# Counted from when it gets to the lurk point (it stops moving there).
	var was := thief.global_position
	for i in 600:
		await wait_frames(1)
		if thief.global_position.is_equal_approx(was):
			break
		was = thief.global_position
	var waited := 1.0 / FPS
	while is_instance_valid(thief) and thief.state() == BoardThief.State.LURKING and waited < lurk_time + 10.0:
		await wait_frames(1)
		waited += 1.0 / FPS
	check("leaves once it's lurked lurk_time there", absf(waited - lurk_time) < 0.1
			and is_instance_valid(thief) and thief.state() == BoardThief.State.FLEEING,
			"left after %.2f s, lurk_time %.2f s" % [waited, lurk_time])
	check("shouting Drat!", _shouted("Drat!"))
	await _until(func() -> bool: return gones > 0, 20.0)
	await wait_frames(3)
	check("gone empty-handed, without escaped", gones == 1 and escapes == 0, "%d gone, %d escaped" % [gones, escapes])


func _knocked_down_lurking() -> void:
	await _start_lurking()
	await wait_seconds(3.0)
	check("lurking when hit", thief.state() == BoardThief.State.LURKING, "state %d" % thief.state())
	check("it can be knocked over while lurking", thief.knock_down(Vector3.LEFT)
			and thief.state() == BoardThief.State.DOWN, "state %d" % thief.state())
	var by_gate := INF
	var last := thief.global_position
	for i in 1200:
		if gones > 0:
			break
		by_gate = minf(by_gate, _flat(thief.global_position - GATE).length())
		last = thief.global_position
		await wait_frames(1)
	check("then runs off through its gate to its edge", gones == 1 and by_gate < 0.1
			and _flat(last - EDGE).length() < 0.1, "%.2f m from the gate, last at %s" % [by_gate, last])


## Builds a world with a counter, starts the thief and, once it's after a
## counter box, takes every box off the counter (freed, so none lies loose).
func _start_lurking() -> void:
	await _build_world(true)
	_start_thief()
	await _until(func() -> bool: return thief.state() == BoardThief.State.SEEKING, 10.0)
	for package in counter.packages():
		if package:
			counter.take(package).free()
	await wait_frames(2)


func _package_freed_while_carried() -> void:
	await _build_world(false)
	var loose := _add_loose(Vector3(3, 0.3, 18))
	await wait_seconds(0.5)
	_start_thief()
	await _until(func() -> bool: return thief.carried_package() != null, 10.0)
	var hands := thief.get_node("Visual/HandLeft") as Node3D
	await wait_frames(2)
	check("carrying, its hands are up", thief.carried_package() == loose and not hands.visible)
	if is_instance_valid(loose):
		loose.free()
	await wait_frames(2)
	check("its package freed, it runs on with its hands down", thief.carried_package() == null
			and thief.state() == BoardThief.State.FLEEING and hands.visible)
	await _until(func() -> bool: return gones > 0, 10.0)
	check("gone once, without escaped, with the package freed on the way", gones == 1 and escapes == 0,
			"%d gone, %d escaped" % [gones, escapes])


## A fence across its way in, and a bystander right in its line to the package.
func _gets_round_things() -> void:
	await _build_world(false)
	var loose := _add_loose(Vector3(-4, 0.3, 18))
	var bystander := _add_character(Vector3(1, 0, 18))
	var fence := StaticBody3D.new()
	fence.collision_layer = BoardThief.FENCES_LAYER
	fence.add_child(_box_shape(Vector3(0.08, 0.45, 4)))
	world.add_child(fence)
	fence.position = Vector3(7.5, 0.225, 18)
	_start_thief()
	var visual := thief.get_node("Visual") as Node3D
	var over_fence := -INF
	var after_fence := INF
	var closest := INF
	for i in 900:
		if thief.carried_package() != null:
			break
		await wait_frames(1)
		var x := thief.global_position.x
		if absf(x - fence.position.x) < 0.05:
			over_fence = maxf(over_fence, visual.position.y)
		if absf(x - GATE.x) < 0.05:
			after_fence = minf(after_fence, absf(visual.position.y))
		closest = minf(closest, _flat(bystander.global_position - thief.global_position).length())
	check("hops over a fence in its way", over_fence > 0.45, "%.2f m up" % over_fence)
	check("is back on the ground after it", after_fence < 0.01, "%.2f m up" % after_fence)
	check("steers round a character in its way", closest > 0.75 and closest < thief.avoid_range,
			"closest %.2f m" % closest)
	check("and still gets its package", thief.carried_package() == loose)


## Clears the last world and builds a new one; with [param with_counter], a
## counter with packed boxes in slots 0 to 2, else just the floor.
func _build_world(with_counter: bool) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	escapes = 0
	gones = 0
	counter = null
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := _box_shape(Vector3(100, 1, 60))
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	if with_counter:
		counter = (load(COUNTER_SCENE) as PackedScene).instantiate()
		counter.position = COUNTER_AT
		world.add_child(counter)
		# Its _ready (sizing its slots) may wait for the first frame.
		await wait_frames(1)
		for i in 3:
			counter.add_package(_box())
	await wait_frames(3)


## A packed lamp box with no address, not in the tree.
func _box() -> Package:
	var box: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	box.item = load(LAMP) as DeliveryItem
	box.packed = true
	return box


func _add_thief() -> void:
	thief = (load(THIEF_SCENE) as PackedScene).instantiate()
	thief.takes_loose = true  # Steals loose boxes as before the raider.
	world.add_child(thief)
	thief.escaped.connect(func(_at: Vector3) -> void: escapes += 1)
	thief.gone.connect(func() -> void: gones += 1)


func _start_thief() -> void:
	_add_thief()
	thief.start(EDGE, GATE, AREA)


## A package let go at [param at], as if it had just landed there.
func _add_loose(at: Vector3) -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	world.add_child(package)
	package.global_position = at
	package.release()
	return package


func _add_elf(at: Vector3) -> Elf:
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(at.x, 0, at.z)
	world.add_child(elf)
	return elf


func _add_character(at: Vector3) -> Character:
	var character: Character = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	character.routine = Character.Routine.STAND
	character.position = at
	world.add_child(character)
	return character


func _box_shape(size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	return shape


func _stealable(delay: float) -> Array[Package]:
	return BoardThief.stealable(self, AREA, delay)


func _shouted(text: String) -> bool:
	return world.get_children().any(func(n: Node) -> bool: return n is Label3D and (n as Label3D).text == text)


## Waits until [param done] is true, or [param seconds] have passed.
func _until(done: Callable, seconds: float) -> void:
	for i in ceili(seconds * FPS):
		if done.call():
			return
		await wait_frames(1)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
