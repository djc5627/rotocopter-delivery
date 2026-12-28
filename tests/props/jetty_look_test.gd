extends GameTest
## The rough wood by the water: a bridge's posts stand clear of where elves walk,
## and the fishing rod's line runs to the bobber, which hangs from the rod when
## there's no line out.

const BRIDGE_SCENE := "res://world/neighbourhood/bridge.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"

var world: Node3D


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _bridge()
	await _line()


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


func _line() -> void:
	var elf := add_scene(ELF_SCENE, Vector3(0, 0, 1), world) as Elf
	var spot := add_scene(SPOT_SCENE, Vector3.ZERO, world) as FishingSpot
	# Turned, as on Wild.
	spot.rotation.y = -PI / 2.0
	elf.global_position = spot.global_position + Vector3(-0.8, 0, 0)
	await wait_frames(3)
	var hanging := spot.get_node("Jetty/Hanging") as Node3D
	var line := spot.get_node("Jetty/Line") as Node3D
	var ball := spot.net().get_node("Ball") as Node3D
	check("with no line out, the bobber hangs from the rod", hanging.visible and not ball.visible
			and _runs(line, spot.get_node("Jetty"), hanging.global_position))
	check("setup: the elf can throw it in", spot.can_use(elf))
	spot.press(elf)
	await wait_frames(20)
	check("with it out, the line runs to the bobber on the water", not hanging.visible and ball.visible
			and _runs(line, spot.get_node("Jetty"), ball.global_position))
	spot._put_back()
	await wait_frames(2)
	check("reeled in, it hangs from the rod again", hanging.visible and not ball.visible
			and _runs(line, spot.get_node("Jetty"), hanging.global_position))


## True if the line runs from the top of the bobber at [param bobber] to the rod's tip.
func _runs(line: Node3D, jetty: Node3D, bobber: Vector3) -> bool:
	return line.to_global(Vector3.ZERO).distance_to(bobber + Vector3(0, JettyModel.BOBBER_TOP, 0)) < 0.01 \
			and line.to_global(Vector3.UP).distance_to(jetty.to_global(JettyModel.ROD_TIP)) < 0.01
