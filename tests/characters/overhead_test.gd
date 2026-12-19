extends GameTest
## Packages passing over a character's head (above the 1.8 m body, inside
## the bonk zone) bonk them; the aim trace sees it too; well above the zone
## passes over; the zone is off while they're down.

const CHARACTER := "res://entities/characters/character.tscn"
const PACKAGE := "res://entities/package/package.tscn"

var world: Node3D


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Launches a package that crosses [param folk] at [param height] above its
## feet, flying sideways at 20 m/s from 6 m away (level as it passes, so the
## height is exact). Returns the package.
func _throw_over(folk: Character, height: float) -> Package:
	var g := ThrowArc.default_gravity()
	var flight := 0.3
	var across := folk.global_basis.x
	var target := folk.global_position + Vector3.UP * height
	var origin := target - across * 6.0 + Vector3.UP * (0.5 * g * flight * flight)
	var p := add_scene(PACKAGE, origin, world) as Package
	p.launch(origin, across * (6.0 / flight))
	return p


func run() -> void:
	world = make_world()
	var folk: Character = (load(CHARACTER) as PackedScene).instantiate()
	folk.name = "Folk2"
	folk.routine = Character.Routine.STAND
	world.add_child(folk)
	await _frames(5)

	# Aim trace through the zone above the head.
	var g := ThrowArc.default_gravity()
	var across := folk.global_basis.x
	var target := folk.global_position + Vector3.UP * 2.6
	var origin := target - across * 6.0 + Vector3.UP * (0.5 * g * 0.09)
	var hit := ThrowArc.trace(root.get_world_3d().direct_space_state, origin, across * 20.0, g, 1 | 8 | 16)
	check("aim trace hits the character at 2.6 m (body is 1.8 m)", not hit.is_empty() and Character.from_collider(hit.collider) == folk)

	# Well above the zone: passes over.
	var bonks := [0]
	folk.bonked.connect(func(_p, _pt, _v) -> void: bonks[0] += 1)
	_throw_over(folk, 4.5)
	await _frames(30)
	check("4.5 m up: sails over", bonks[0] == 0)

	# Over the head but inside the zone: bonk.
	_throw_over(folk, 2.6)
	await _frames(30)
	check("2.6 m up: bonks", bonks[0] == 1 and folk.state == Character.State.DOWN)
	var zone := folk.get_node("BonkZone") as Area3D
	check("zone off while down", zone.collision_layer == 0)
