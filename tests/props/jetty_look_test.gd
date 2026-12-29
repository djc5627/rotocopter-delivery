extends GameTest
## The rough wood by the water: a bridge's posts stand clear of where elves walk,
## and the net is either bundled on the jetty's frame or out in the water, on its rope, with
## as many fish in it as it has caught, which leap once it thrashes.

const BRIDGE_SCENE := "res://world/neighbourhood/bridge.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"

var world: Node3D


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _bridge()
	await _net()


func _bridge() -> void:
	var bridge := (load(BRIDGE_SCENE) as PackedScene).instantiate() as Bridge
	bridge.length = 3.0
	bridge.width = 2.0
	world.add_child(bridge)
	await wait_frames(2)
	var wood := bridge.get_child(0, true).get_node("Joined") as MeshInstance3D
	var bounds := wood.get_aabb()
	check("a bridge is as long and wide as it says", bounds.size.x >= bridge.length and bounds.size.x < bridge.length + 0.3
			and bounds.size.z >= bridge.width and bounds.size.z < bridge.width + 0.6, "%s" % bounds.size)
	var tallest_on_deck := 0.0
	var posts := 0
	for point: Vector3 in wood.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(point.z) < bridge.width * 0.5 - 0.1:
			tallest_on_deck = maxf(tallest_on_deck, point.y)
		elif point.y > 0.3:
			posts += 1
	check("nothing sticks up where elves walk", tallest_on_deck < 0.12, "%.2f m" % tallest_on_deck)
	check("it has posts beside the deck", posts > 0)
	bridge.free()


func _net() -> void:
	var elf := add_scene(ELF_SCENE, Vector3(0, 0, 1), world) as Elf
	var spot := add_scene(SPOT_SCENE, Vector3.ZERO, world) as FishingSpot
	# Turned, as on Wild.
	spot.rotation.y = -PI / 2.0
	spot.haul_time = 0.5
	spot.full_time = 2.0
	spot.thrash_time = 1.0
	elf.global_position = spot.global_position + Vector3(-0.8, 0, 0)
	await wait_frames(3)
	var bundle := spot.get_node(^"Jetty/Bundle") as Node3D
	var rope := spot.get_node(^"Jetty/Rope") as Node3D
	var model := spot.net().get_node(^"Model") as NetModel
	check("at first the net is on the jetty only", bundle.visible and not model.visible and not rope.visible)
	elf.touch_use = true
	var wrong := ""
	var seen: Array[int] = []
	var highest := {false: -INF, true: -INF}
	await until(func() -> bool: return spot.state() == FishingSpot.State.OUT, 0.5)
	var frames := 0
	while frames < 10 * FPS and spot.state() != FishingSpot.State.IDLE and spot.state() != FishingSpot.State.BIG_BITE:
		await wait_frames(2)
		await process_frame
		frames += 2
		# Hauled until it's full, then left to go off.
		if spot.is_full():
			elf.touch_use = false
		if bundle.visible == model.visible or rope.visible != model.visible:
			wrong += "bundle %s, net %s, rope %s; " % [bundle.visible, model.visible, rope.visible]
		if spot.state() == FishingSpot.State.IDLE:
			break
		if model.fish_shown() != spot.count():
			wrong += "%d fish shown of %d; " % [model.fish_shown(), spot.count()]
		if not seen.has(model.fish_shown()):
			seen.append(model.fish_shown())
		if rope.to_global(Vector3.ZERO).distance_to(model.tied_at()) > 0.05 \
				or rope.to_global(Vector3.UP).distance_to(rope.get_parent_node_3d().to_global(JettyModel.ROPE_AT)) > 0.01:
			wrong += "the rope isn't on the net; "
		for i in model.fish_shown():
			var fish := model.get_node("Fish%d" % (i + 1)) as Node3D
			highest[spot.is_thrashing()] = maxf(highest[spot.is_thrashing()], fish.position.y)
	check("out, it's only in the water, on its rope, with the fish it has", wrong == "", wrong.left(200))
	check("setup: it showed none to three", seen == ([0, 1, 2, 3] as Array[int]), str(seen))
	check("the fish leap once it thrashes, and not before", highest[true] > model.leap_height * 0.8
			and highest[false] < 0.05, str(highest))
	check("and it's back on the jetty after", bundle.visible and not model.visible and not rope.visible)
	check("it's clear of the jetty", (spot.to_local(model.global_position).z + NetModel.RING_RADIUS
			+ NetModel.FLOAT_RADIUS) < JettyModel.FIRST_PLANK.z - JettyModel.PLANK_PITCH * (JettyModel.PLANKS - 1))
