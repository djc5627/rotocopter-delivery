extends GameTest
## The back of the greybox board: the post office is a small kiosk on the
## board's back edge with the package shelf as its counter, a handcart waits
## parked beside it, LostPackages watches for stuck packages, and the old
## corner behind the shelf (once walled off) is open ground again.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## Well above any throw's arc.
const RAY_TOP := 30.0
## The board's back edge (z), from the ground's 24 x 18 board.
const BACK_EDGE := -9.0


func run() -> void:
	RunState.reset()
	var level := load_level(LEVEL)
	await wait_frames(3)
	var post_office := level.get_node_or_null("PostOffice") as GreyboxHome
	var shelf := level.get_node_or_null("PackageShelf") as PackageShelf
	check("the board has its post office and shelf", post_office != null and shelf != null)
	if post_office == null or shelf == null:
		return

	# The kiosk: 4.8 x 2 m, its back wall on the back edge.
	check("the post office is a 4.8 x 2 m kiosk",
			is_equal_approx(post_office.width, 4.8) and is_equal_approx(post_office.depth, 2.0),
			"%.2f x %.2f" % [post_office.width, post_office.depth])
	var back := post_office.to_global(Vector3(0, 0, -post_office.depth))
	check("its back wall is on the board's back edge", absf(back.z - BACK_EDGE) < 0.05, "z %.2f" % back.z)

	# The shelf is the counter: its back face against the kiosk's front wall,
	# centred on it.
	var front_z := post_office.global_position.z
	var shelf_back_z := shelf.global_position.z - shelf.shelf_depth * 0.5
	check("the shelf's back touches the kiosk's front wall", absf(shelf_back_z - front_z) < 0.05,
			"shelf back %.2f, wall %.2f" % [shelf_back_z, front_z])
	check("the shelf is centred on the kiosk",
			absf(shelf.global_position.x - post_office.global_position.x) < 0.05,
			"shelf x %.2f, kiosk x %.2f" % [shelf.global_position.x, post_office.global_position.x])

	check("no invisible wall behind the shelf", level.get_node_or_null("BehindShelf") == null)

	# One handcart, parked and empty beside the counter.
	var carts := level.find_children("*", "Handcart", true, false)
	check("one handcart on the board", carts.size() == 1, "found %d" % carts.size())
	var cart: Handcart = carts[0] if carts.size() == 1 else null
	if cart:
		check("it starts parked", cart.is_parked())
		var loaded := cart.packages().filter(func(p: Package) -> bool: return p != null)
		check("it starts empty", loaded.is_empty(), "%d packages" % loaded.size())
		var end_slot := shelf.slot_position(shelf.slot_count - 1)
		var gap := _flat(cart.global_position - end_slot).length()
		check("it's within 3 m of the shelf's end", gap < 3.0, "%.2f m" % gap)

	# Thieves can still reach the counter (and the cart beside it).
	var thieves := level.get_node_or_null("ThiefSpawner") as ThiefSpawner
	if thieves:
		var area := thieves.world_steal_area()
		var outside: Array[int] = []
		for i in shelf.slot_count:
			var at := shelf.slot_position(i)
			if not area.has_point(Vector2(at.x, at.z)):
				outside.append(i)
		check("every shelf slot is inside the thieves' steal area", outside.is_empty(),
				"outside %s, area %s" % [outside, area])
		if cart:
			check("so is the cart", area.has_point(Vector2(cart.global_position.x, cart.global_position.z)),
					"cart %s, area %s" % [cart.global_position, area])

	# LostPackages, wired to the board's shelf.
	var lost := level.find_children("*", "LostPackages", true, false)
	check("a LostPackages node, wired to the shelf",
			lost.size() == 1 and (lost[0] as LostPackages).shelf == shelf,
			"found %d" % lost.size())

	# The old corner behind the shelf and Home3's back fence is open ground:
	# a package falling there reaches the ground.
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as CollisionObject3D
	var mask := package.collision_mask
	package.free()
	for spot: Vector3 in [Vector3(2.9, 0, -8.0), Vector3(5.5, 0, -8.0), Vector3(7.4, 0, -6.4)]:
		var hit := _ray_down(level, spot, mask)
		check("a package lands on the ground at %s" % spot,
				not hit.is_empty() and hit.position.y < 0.1,
				"hit %s" % hit.get("position", "nothing"))
	RunState.reset()


func _ray_down(level: Node3D, spot: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
			Vector3(spot.x, RAY_TOP, spot.z), Vector3(spot.x, -1.0, spot.z), mask)
	return level.get_world_3d().direct_space_state.intersect_ray(query)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
