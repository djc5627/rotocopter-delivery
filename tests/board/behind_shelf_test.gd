extends GameTest
## The corner behind the package shelf (and Home3's back fence) is walled off
## from the elves, so a package that lands there is lost for good. An
## invisible wall fills it: a package falling there (a ray with the
## package's collision mask) stops high above the ground, while in front of
## the shelf it still reaches the ground.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## Well above any throw's arc.
const RAY_TOP := 30.0


func run() -> void:
	RunState.reset()
	var level := load_level(LEVEL)
	await wait_frames(3)
	var shelf := level.get_node_or_null("PackageShelf") as Node3D
	check("the board has its shelf", shelf != null)
	if shelf == null:
		return
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as CollisionObject3D
	var mask := package.collision_mask
	package.free()

	var at := shelf.global_position
	# Just behind the shelf, further back, and behind Home3's back fence.
	for spot: Vector3 in [at + Vector3(0.8, 0, -1.0), at + Vector3(1.5, 0, -3.5), at + Vector3(5.0, 0, -2.0)]:
		var hit := _ray_down(level, spot, mask)
		check("a package can't land behind the shelf at %s" % spot,
				not hit.is_empty() and hit.position.y > 3.0,
				"hit %s" % (hit.get("position", "nothing")))
	# In front of the shelf, where the elves stand, packages still land.
	var front := _ray_down(level, at + Vector3(0.0, 0, 1.2), mask)
	check("a package still lands in front of the shelf",
			not front.is_empty() and front.position.y < 0.1,
			"hit %s" % (front.get("position", "nothing")))
	RunState.reset()


func _ray_down(level: Node3D, spot: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
			Vector3(spot.x, RAY_TOP, spot.z), Vector3(spot.x, -1.0, spot.z), mask)
	return level.get_world_3d().direct_space_state.intersect_ray(query)
