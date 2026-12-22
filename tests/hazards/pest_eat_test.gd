extends GameTest
## A pest with eats_boxes on eating a loose box, and being knocked off it: it settles on a box in
## reach and the box's health bar drains over eat_time until the box is gone
## (ate) while the pest stays; a box being eaten can't be picked up and no
## second pest goes for it; the button with it behind doesn't knock it off,
## nor does just facing it up close, but a press facing it (a whack) or a
## thrown package (from afar, lobbed high over its head, or point blank) does,
## and the box is whole again and can be picked up; with a pest behind it, a
## press takes a counter box and knocks nothing over, and the pest's touch
## leaves the box in its arms; a
## knocked-over pest lies down for down_time, then comes back for the box.
##
## Each part builds its own bare world (a floor, no safe zones, no customers or
## thieves), as in board_thief_stop_test.gd, with pests on one-point routes,
## each set facing its box so the box is in its cone of sight. It's ALERTED for
## alert_time before it goes for the box, so the waits for it to start eating
## allow for that.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const LAMP := "res://data/items/lamp.tres"
const COUNTER_AT := Vector3(0, 0, 15)
## Where the pest starts, and its box (1 m east of it).
const PEST_AT := Vector3(0, 0, 0)
const BOX_AT := Vector3(1, 0.3, 0)
## Seconds a box lies loose before an elf tries to pick it up.
const SETTLE_TIME := 0.6

var world: Node3D
var counter: PackageCounter
## Every knocked_down (by_throw) and ate (package) the pests sent.
var knocks: Array[bool] = []
var meals: Array[Package] = []


func run() -> void:
	await _eats_it()
	await _no_pickup_then_knock_off()
	await _comes_back()
	await _one_eater()
	await _whacked_off()
	await _thrown_off()
	await _lobbed_over()
	await _thrown_off_point_blank()
	await _counter_with_a_pest_behind()


## A loose box 1 m away: within a second it's eating it, the bar shows and is
## about half drained halfway through; after eat_time the box is gone (ate)
## and the pest is still out.
func _eats_it() -> void:
	await _build_world()
	var pest := _add_pest(PEST_AT)
	var box := _add_loose(BOX_AT)
	var eaten_signals := [0]
	box.eaten.connect(func() -> void: eaten_signals[0] += 1)
	var started := await _until(func() -> bool: return pest.eating() == box, 1.0 + pest.alert_time)
	check("within a second (after its alert) it's eating the box", pest.eating() == box and pest.state() == Pest.State.EATING,
			"state %d, eating %s" % [pest.state(), pest.eating()])
	check("the box's health bar shows", _bar_shown(box))
	check("it's being eaten", box.is_being_eaten())
	await wait_seconds(pest.eat_time * 0.5)
	var half := box.eat_progress() if is_instance_valid(box) else -1.0
	check("halfway through, it's about half eaten", absf(half - 0.5) <= 0.1,
			"%.2f after %.2f s (started after %.2f s)" % [half, pest.eat_time * 0.5, started])
	await wait_seconds(pest.eat_time * 0.5 + box.shrink_time + 0.2)
	check("after eat_time the box is gone", not is_instance_valid(box))
	check("ate fired once, with that box", meals.size() == 1 and eaten_signals[0] == 1,
			"%d ate, %d eaten" % [meals.size(), eaten_signals[0]])
	check("the pest is still out", is_instance_valid(pest) and pest.is_active() and pest.eating() == null,
			"state %d" % pest.state())


## An empty-handed elf standing on the box (facing away from the pest)
## doesn't pick it up while it's eaten, by standing there or with Grab, and its
## press of Use does nothing to the pest
## (a swing at nothing). Turned to face it, still nothing without a press;
## after whack_cooldown a press knocks the pest over: the box is whole again,
## the bar hides, and the elf picks it up with Grab.
func _no_pickup_then_knock_off() -> void:
	await _build_world()
	var box := _add_loose(BOX_AT)
	# Well settled before the pest comes.
	await wait_seconds(SETTLE_TIME)
	var pest := _add_pest(PEST_AT)
	await _until(func() -> bool: return pest.eating() == box, 1.0 + pest.alert_time)
	var elf := _add_elf(Vector3(box.global_position.x, 0, box.global_position.z))
	_face(elf, Vector3.RIGHT)
	await wait_seconds(1.0)
	await _grab()
	check("standing on a box being eaten, the elf doesn't pick it up, even with Grab", not elf.is_carrying()
			and pest.eating() == box and not elf.faces(pest.global_position) and box.loose_time() >= SETTLE_TIME,
			"carrying %s, state %d, loose %.2f s" % [elf.is_carrying(), pest.state(), box.loose_time()])
	var before := box.eat_progress()
	check("it's partway eaten", before > 0.1, "%.2f" % before)
	await _press()
	check("the button doesn't knock it off", elf.use_presses == 1 and pest.eating() == box
			and knocks.is_empty(), "%d presses, state %d, knocks %s" % [elf.use_presses, pest.state(), knocks])
	_face(elf, Vector3.LEFT)
	await wait_seconds(elf.whack_cooldown + 0.1)
	check("facing it without a press doesn't knock it off", pest.eating() == box and knocks.is_empty()
			and elf.whack_target() == pest, "state %d, knocks %s, %.2f m away" % [pest.state(), knocks,
			_flat(pest.global_position - elf.global_position).length()])
	await _press()
	check("facing it, a press knocks the pest over", pest.state() == Pest.State.DOWN and knocks == [false],
			"state %d, knocks %s" % [pest.state(), knocks])
	check("the box is whole again", box.eat_progress() == 0.0 and not box.is_being_eaten(),
			"%.2f" % box.eat_progress())
	check("the bar is hidden", not _bar_shown(box))
	await _grab()
	check("then the elf picks it up", elf.carried_package() == box, "carrying %s" % elf.carried_package())


## Knocked off its box, it lies down for down_time, then gets up and goes back
## for the box.
func _comes_back() -> void:
	await _build_world()
	var pest := _add_pest(PEST_AT)
	var box := _add_loose(BOX_AT)
	await _until(func() -> bool: return pest.eating() == box, 1.0 + pest.alert_time)
	# On the far side of the pest from the box, facing it.
	var elf := _add_elf(pest.global_position + Vector3.LEFT * 0.8)
	_face(elf, Vector3.RIGHT)
	await wait_frames(2)
	await _press()
	check("knocked over", pest.state() == Pest.State.DOWN and not pest.is_active() and pest.eating() == null,
			"state %d" % pest.state())
	elf.global_position = Vector3(-6, 0, 0)
	await wait_seconds(pest.down_time - 0.2)
	check("it lies there for down_time", pest.state() == Pest.State.DOWN, "state %d" % pest.state())
	check("tipped over", (pest.get_node("Visual") as Node3D).global_basis.y.dot(Vector3.UP) < 0.2)
	await wait_seconds(0.3)
	check("then it's up again", pest.is_active(), "state %d" % pest.state())
	await _until(func() -> bool: return pest.eating() == box, 1.0 + pest.alert_time)
	check("and goes back to eating the box", pest.eating() == box, "target %s" % pest.target())
	check("on its feet", (pest.get_node("Visual") as Node3D).global_basis.y.dot(Vector3.UP) > 0.9)


## Two pests either side of one box: only one eats it; the other gives up on it.
func _one_eater() -> void:
	await _build_world()
	var box_at := Vector3(0, 0.3, 0)
	var a := _add_pest(Vector3(-1.5, 0, 0), box_at)
	var b := _add_pest(Vector3(1.5, 0, 0), box_at)
	var box := _add_loose(box_at)
	var most := 0
	for i in 2 * FPS:
		await wait_frames(1)
		most = maxi(most, [a, b].filter(func(p: Pest) -> bool: return p.state() == Pest.State.EATING).size())
	var eater := a if a.eating() == box else b
	var other := b if eater == a else a
	check("one pest eats the box", eater.eating() == box)
	check("never two at once", most == 1, "%d at once" % most)
	check("the other doesn't go for it", other.target() != box and other.eating() == null,
			"target %s" % other.target())


## An empty-handed elf facing an eating pest 0.8 m away presses and knocks it
## off: the box is whole again.
func _whacked_off() -> void:
	await _build_world()
	var pest := _add_pest(PEST_AT)
	var box := _add_loose(BOX_AT)
	await _until(func() -> bool: return pest.eating() == box, 1.0 + pest.alert_time)
	await wait_seconds(0.5)
	var before := box.eat_progress()
	var elf := _add_elf(pest.global_position + Vector3.BACK * 0.8)
	_face(elf, Vector3.FORWARD)
	await wait_frames(2)
	await _press()
	check("a press facing it knocks it off", pest.state() == Pest.State.DOWN and pest.eating() == null
			and knocks == [false], "state %d, knocks %s" % [pest.state(), knocks])
	check("and the box is whole again", before > 0.0 and box.eat_progress() == 0.0 and not _bar_shown(box),
			"%.2f before, %.2f after" % [before, box.eat_progress()])


## A package thrown at an eating pest from 3 m knocks it over and bounces off,
## still loose; the box is whole again.
func _thrown_off() -> void:
	await _build_world()
	var pest := _add_pest(PEST_AT)
	var box := _add_loose(BOX_AT)
	await _until(func() -> bool: return pest.eating() == box, 1.0 + pest.alert_time)
	await wait_seconds(0.3)
	var thrown := _add_package()
	var hits := []
	thrown.landed.connect(func(_at: Vector3, collider: Object) -> void: hits.append(collider))
	thrown.launch(pest.global_position + Vector3(0, 1.0, 3.0), Vector3(0, 1.0, -10.0))
	await _until(func() -> bool: return not hits.is_empty(), 2.0)
	check("a thrown package hits the pest", hits.size() == 1 and Pest.from_collider(hits[0]) == pest,
			"hit %s" % [hits])
	check("and knocks it over, by throw", knocks == [true] and pest.state() == Pest.State.DOWN,
			"knocks %s, state %d" % [knocks, pest.state()])
	check("off its box, whole again", pest.eating() == null and box.eat_progress() == 0.0)
	check("it bounces back off", thrown.linear_velocity.z > 0.5 and thrown.knocked_someone_down(),
			"at %s" % thrown.linear_velocity)
	await wait_seconds(1.0)
	check("and lies loose, not spent", not thrown.is_spent() and thrown.loose_time() > 0.3)


## A package lobbed from 4 m so it would pass about 3.6 m over the pest and land
## 4 m past it still hits it: a throw can't arc over a pest.
func _lobbed_over() -> void:
	await _build_world()
	var pest := _add_pest(PEST_AT)
	var box := _add_loose(BOX_AT)
	await _until(func() -> bool: return pest.eating() == box, 1.0 + pest.alert_time)
	await wait_seconds(0.3)
	var thrown := _add_package()
	var hits := []
	thrown.landed.connect(func(_at: Vector3, collider: Object) -> void: hits.append(collider))
	thrown.launch(pest.global_position + Vector3(0, 1.0, 4.0), Vector3(0, 7.2, -5.0))
	await _until(func() -> bool: return not hits.is_empty(), 3.0)
	check("a package lobbed high over a pest hits it", hits.size() == 1 and Pest.from_collider(hits[0]) == pest,
			"hit %s" % [hits])
	check("and knocks it over, by throw", knocks == [true] and pest.state() == Pest.State.DOWN,
			"knocks %s, state %d" % [knocks, pest.state()])


## A package thrown from inside an eating pest's BonkZone knocks it over too.
func _thrown_off_point_blank() -> void:
	await _build_world()
	var pest := _add_pest(PEST_AT)
	var box := _add_loose(BOX_AT)
	await _until(func() -> bool: return pest.eating() == box, 1.0 + pest.alert_time)
	await wait_seconds(0.3)
	var from := pest.global_position + Vector3(0, 0.8, -0.3)
	var zone := (pest.get_node("BonkZone/Shape") as CollisionShape3D).shape as CylinderShape3D
	var thrown := _add_package()
	thrown.launch(from, Vector3(0, 1.0, 5.0))
	await wait_frames(2)
	check("thrown from inside its BonkZone, it knocks it over by throw",
			_flat(from - pest.global_position).length() < zone.radius and knocks == [true]
			and pest.state() == Pest.State.DOWN, "knocks %s, state %d" % [knocks, pest.state()])
	check("and it stops eating", pest.eating() == null and box.eat_progress() == 0.0 and not box.is_being_eaten())


## A pest within whack_range behind the elf and a counter box in reach: the
## press takes the box and knocks nothing over, and the pest, touching the
## elf, leaves the box in its arms.
func _counter_with_a_pest_behind() -> void:
	await _build_world(true)
	var slot := counter.packages().filter(func(p: Variant) -> bool: return p != null)[0] as Package
	var at := _flat(slot.global_position) + _flat(counter.global_basis.z).normalized() * 0.8
	var pest := _add_pest(at)
	await wait_frames(2)
	# Facing away from the pest (so a press doesn't whack it), the counter box behind it too.
	var elf := _add_elf(at + Vector3(0.3, 0, 0.3))
	_face(elf, Vector3.BACK)
	await wait_frames(2)
	var empty := counter.packages().count(null)
	check("a counter box and the pest (behind, within whack_range) are both in reach",
			elf._counter_package_in_reach() != null and pest.is_active() and elf.whack_target() == null
			and _flat(pest.global_position - elf.global_position).length() <= elf.whack_range)
	await _grab()
	check("the press takes a box and knocks nothing over", knocks.is_empty() and pest.is_active()
			and counter.packages().count(null) == empty + 1,
			"knocks %s, %d empty slots (was %d)" % [knocks, counter.packages().count(null), empty])
	await wait_seconds(0.5)
	check("and the pest's touch leaves the box in its arms", elf.is_carrying() and pest.is_active()
			and elf.hearts().count() == elf.hearts().max_hearts
			and _flat(pest.global_position - elf.global_position).length() <= pest.hit_range,
			"carrying %s, %d hearts" % [elf.is_carrying(), elf.hearts().count()])


func _bar_shown(box: Package) -> bool:
	var bar := box.get_node_or_null(^"HealthBar") as Node3D
	return bar != null and bar.visible


## A tap of player 1's Grab.
func _grab() -> void:
	Input.action_press("p1_grab")
	await wait_frames(2)
	Input.action_release("p1_grab")
	await wait_frames(2)


func _press() -> void:
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await wait_frames(2)


## Clears the last world and builds a new one; with [param with_counter], a
## counter with three packed boxes.
func _build_world(with_counter := false) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	knocks = []
	meals = []
	counter = null
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 60)
	shape.shape = box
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
			var boxed: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
			boxed.item = load(LAMP) as DeliveryItem
			boxed.packed = true
			counter.add_package(boxed)
	await wait_frames(3)


## A pest out at [param at], on a route of just that point, with no edges,
## facing [param look_at] (world, flat).
func _add_pest(at: Vector3, look_at := BOX_AT) -> Pest:
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	# One hit beats it: how many it takes is pest_health_test.gd's.
	pest.max_health = 1
	pest.eats_boxes = true
	world.add_child(pest)
	pest.knocked_down.connect(func(_at: Vector3, by_throw: bool) -> void: knocks.append(by_throw))
	pest.ate.connect(func(_at: Vector3, package: Package) -> void: meals.append(package))
	pest.start(PackedVector3Array([Vector3(at.x, 0, at.z)]), PackedVector3Array())
	var ahead := _flat(look_at - at)
	if ahead.length_squared() > 0.0001:
		pest.global_rotation = Vector3(0, atan2(-ahead.x, -ahead.z), 0)
	return pest


func _add_package() -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	world.add_child(package)
	return package


## A package let go at [param at], as if it had just landed there.
func _add_loose(at: Vector3) -> Package:
	var package := _add_package()
	package.global_position = at
	package.release()
	return package


func _add_elf(at: Vector3) -> Elf:
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(at.x, 0, at.z)
	world.add_child(elf)
	return elf


func _face(elf: Elf, direction: Vector3) -> void:
	elf.rotation.y = atan2(-direction.x, -direction.z)


## Waits until [param done] is true, or [param seconds] have passed; returns
## the seconds waited.
func _until(done: Callable, seconds: float) -> float:
	for i in ceili(seconds * FPS):
		if done.call():
			return float(i) / FPS
		await wait_frames(1)
	return seconds


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
