extends GameTest
## A box thrown straight at a beetle that's walking at the thrower hits it, wherever
## in its step the beetle is: it must not step over the box between two frames.

const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const THROWS := 12
## How much further off each beetle starts than the last (m), a fraction of a step.
const SHIFT := 0.013


func run() -> void:
	await wait_frames(1)
	var missed: Array[int] = []
	var walked := true
	for i in THROWS:
		var world := make_world()
		var elf := add_scene(ELF_SCENE, Vector3.BACK * 1.5, world) as Elf
		var pest := add_scene(PEST_SCENE, Vector3.FORWARD * (3.0 + i * SHIFT), world) as Pest
		pest.spot_range = 10.0
		pest.alert_time = 0.0
		pest.lunge_range = 0.1
		pest.start(PackedVector3Array([pest.position]), PackedVector3Array(), true)
		await wait_frames(6)
		elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate() as Package)
		Input.action_press("p1_use")
		await wait_frames(2)
		Input.action_release("p1_use")
		walked = walked and pest.state() == Pest.State.CHASING
		if not await until(func() -> bool: return pest.health() < pest.max_health, 0.7):
			missed.append(i)
		world.free()
		for node in get_nodes_in_group(&"packages"):
			node.free()
		await wait_frames(1)
	check("setup: each beetle was walking at the elf", walked)
	check("every throw hits the beetle walking into it", missed.is_empty(), "missed %s of %d" % [missed, THROWS])
