class_name GameTest
extends SceneTree
## Base for headless game tests (this file is not a test itself). Run them with tests/run_tests.sh, which
## starts each *_test.gd in its own Godot process with --fixed-fps 60, so
## every frame is exactly 1/60 s: tests are deterministic and run faster
## than real time. Wait by frames or simulated seconds, never by wall clock.
##
## Write a test by extending this and overriding run() (it may await):
## [codeblock]
## extends GameTest
##
## func run() -> void:
##     var level := load_level()
##     await wait_seconds(0.5)
##     check("something is true", true)
## [/codeblock]
## A test driven from _process / _physics_process instead overrides run() to
## set up and then [code]await completed[/code], and calls complete() when
## done.
##
## The random seed is fixed before run(), so characters behave the same every
## run, and LayoutLoader.use_saved_choice is off and LayoutLoader.start_id is
## "wild", so a board always loads the Wild layout (tests that check every
## layout set start_id themselves). Wild differs from the old boards in ways
## some tests undo with clear_village_safe_zone() and pests_get_up().
## RunState.forced_place is "beetle_rocks", so every day has the danger zone whatever the
## run's cards (tests of the cards' own place clear it). MilesFlown.path is empty, so the
## miles are only kept in memory. The process exits with code 1 if any check failed, and prints
## "FAILURES: n" last, which the runner also looks for.

## Emitted by complete(), for tests driven by their own frame callbacks.
signal completed

## Same seed every run, so random character behaviour is repeatable.
const TEST_SEED := 1234
const FPS := 60
## The board: load_level() with no path.
const DEFAULT_LEVEL := "res://levels/greybox_board/greybox_board.tscn"

var failures := 0


func _initialize() -> void:
	seed(TEST_SEED)
	# Never the player's saved layout: boards load their first one.
	LayoutLoader.use_saved_choice = false
	# Wild, the only board the game ships.
	LayoutLoader.start_id = "wild"
	# The danger zone from Monday on, whatever card is picked.
	RunState.forced_place = &"beetle_rocks"
	# Never the player's saved miles.
	MilesFlown.path = ""
	# Not deferred: run()'s setup (up to its first await) happens before any
	# frame callbacks, so frame-driven tests never see it half set up.
	_begin()


func _begin() -> void:
	await run()
	finish()


## The test body. Override it.
func run() -> void:
	pass


## Instances [param path] (the board by default) under the root.
func load_level(path: String = DEFAULT_LEVEL) -> Node:
	var level: Node = (load(path) as PackedScene).instantiate()
	root.add_child(level)
	return level


## Turns every PestSpawner off for good and frees any pests out, for board
## tests that aren't about pests (a pest can knock or eat a test's box). Call
## once the level is in the tree. A Day switches its spawner on at "Go!",
## so this also unhooks it from the day.
func disable_pests() -> void:
	for node: Node in root.find_children("*", "PestSpawner", true, false):
		var spawner := node as PestSpawner
		spawner.enabled = false
		spawner.set_physics_process(false)
		for pest in spawner.pests():
			pest.free()
	for node: Node in root.find_children("*", "Day", true, false):
		(node as Day).pest_spawner = null
	for node: Node in get_nodes_in_group(&"pests"):
		node.free()


## Frees Wild's VillageSafeZone and PondSafeZone (everywhere but the danger
## zone), for pest tests that need beetles outside it. Yards and the post
## office keep their own safe zones. Call once the level is in the tree.
func clear_village_safe_zone() -> void:
	for zone_name: String in ["VillageSafeZone", "PondSafeZone"]:
		for node: Node in root.find_children(zone_name, "", true, false):
			node.free()


## Has every PestSpawner's pests, and every pest out, get up again when they're
## beaten instead of bursting into smoke (for tests of getting up, down_time and going
## back to the route). Call once the level is in the tree.
func pests_get_up() -> void:
	for node: Node in root.find_children("*", "PestSpawner", true, false):
		(node as PestSpawner).pest_came.connect(func(pest: Pest) -> void: pest.gets_up = true)
	for node: Node in get_nodes_in_group(&"pests"):
		if node is Pest:
			(node as Pest).gets_up = true


## Opens every bin the week shuts, for board tests that need an item of the other place too
## (lamps, with forced_place as it is). Call once the level is ready: its Run shuts them
## as it starts.
func open_every_bin() -> void:
	for node: Node in get_nodes_in_group(&"item_bins"):
		(node as ItemBin).shut = false


## [param v] with y zeroed: the flat (ground-plane) part of a vector.
func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## A bare world for tests that build their own scene: a Node3D under the
## root with a static floor (collision layer 1) whose top is at y=0, centred
## on the origin, [param size] across (y is its thickness). Returns the world;
## add the test's nodes to it.
func make_world(size := Vector3(100, 1, 60)) -> Node3D:
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3.DOWN * size.y * 0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	return world


## Instances the scene at [param path], sets its position to [param at]
## (in the parent's space) and adds it under [param parent] (the root when
## null), so its _ready already sees where it stands. Returns the instance.
func add_scene(path: String, at: Vector3, parent: Node = null) -> Node:
	var node := (load(path) as PackedScene).instantiate()
	if node is Node3D:
		(node as Node3D).position = at
	(parent if parent else root).add_child(node)
	return node


## A copy of the item at [param path] that packs into a big box, for tests of the
## big box's rules: none of the game's own items is big.
func make_big_item(path := "res://data/items/fishbowl.tres") -> DeliveryItem:
	var item := (load(path) as DeliveryItem).duplicate() as DeliveryItem
	item.big = true
	return item


## A pile of [param items] (Package.is_pile), the first one put down first, on a slot of its own
## (a bare ItemSlots, with nothing solid) at [param at], added under [param parent] (the root
## when null). To do without the slot, free the pile's parent.
func make_pile(items: Array[DeliveryItem], at: Vector3, parent: Node = null) -> Package:
	var slots := ItemSlots.new()
	slots.name = "Slot"
	slots.position = at
	(parent if parent else root).add_child(slots, true)
	put_on(slots, 0, items)
	return slots.thing_at(0)


## Puts [param items], one after the other, on slot [param i] of [param slots].
func put_on(slots: ItemSlots, i: int, items: Array[DeliveryItem]) -> void:
	for item in items:
		slots.put_item(ItemBin.make_item(item, slots.package_scene, 0.0), i)


## Throws a fresh package.tscn from [param from] so its arc comes down
## through [param target], leaving at [param angle_degrees] above level (keep
## [param from] no lower than the target). Added under [param parent] (the
## root when null). Returns the flying package.
func launch_package_at(target: Vector3, from: Vector3, angle_degrees := 45.0, parent: Node = null) -> Package:
	var package := add_scene("res://entities/package/package.tscn", from, parent) as Package
	var across := flat(target - from)
	var g := ThrowArc.default_gravity()
	package.launch(from, ThrowArc.launch_velocity(across, across.length(), angle_degrees,
			Vector3.ZERO, g, from.y - target.y))
	return package


## Waits until no elf's Grab ignores presses that would put something down
## (Elf.double_tap_time after it took something). For between two presses.
func after_grab() -> void:
	while get_nodes_in_group(&"players").any(func(node: Node) -> bool:
			return node is Elf and (node as Elf).grab().has_just_taken()):
		await wait_frames(1)


## Waits physics frame by physics frame until [param condition] returns
## true, at most [param timeout] seconds. Returns whether it became true.
func until(condition: Callable, timeout: float) -> bool:
	var frames := ceili(timeout * FPS)
	for i in frames:
		if condition.call():
			return true
		await physics_frame
	return condition.call()


## Records a check: prints PASS or FAIL with [param label] and [param detail].
func check(label: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + label + ("  (%s)" % detail if detail != "" else ""))
	if not ok:
		failures += 1


func wait_frames(count: int) -> void:
	for i in count:
		await process_frame


## Waits [param seconds] of simulated time (frames at FPS).
func wait_seconds(seconds: float) -> void:
	await wait_frames(ceili(seconds * FPS))


## Ends a frame-driven test (see completed).
func complete() -> void:
	completed.emit()


## Prints the result and quits, with exit code 1 on any failed check.
func finish() -> void:
	print("FAILURES: %d" % failures)
	_forget_shared_looks()
	quit(1 if failures > 0 else 0)


## Lets go of the meshes and materials the toy models share. Left to Godot's own clean-up
## as it quits, they sometimes crash it (about 1 run in 10 of some tests), which would fail
## a test whose checks all passed.
func _forget_shared_looks() -> void:
	ToyJoin._made.clear()
	ToyJoin._material = null
	ToyMesh._made.clear()
	ToyPart._materials.clear()
