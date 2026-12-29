extends GameTest
## The Wild layout, a board in zones. The town: three open cottages (no yard,
## fence or mailbox, customers 1 m out from the doorstep) whose lawns don't
## overlap, with room for a household of three at each. Three choppable trees, each a walk from
## the packing stump, whose logs land where an elf can get them, and one saw, clear of them, off until it's bought. The danger zone (the beetle rocks
## corner, DangerGround's rect): two spore patches between two beetle beats, a third between them, behind a creek with two
## bridges, and the only part no safe zone covers, so beetles stay in it. The
## guard walks past the far patch, its leash covering that one and leaving the
## near one's bridge side free; its walk leaves some of the spots to harvest the far
## one from unseen for a while, and none for good. The
## pond: one FishingSpot of fishbowls on its bank, the net over the water,
## and the creek drains into it. The post office stand holds both elf spawns; its
## bins (lamp, spore jar, fishbowl, wood) are stored and start
## empty. Its week is wild_week.tres: five
## days, waves at MONDAY_TIMES and WAVE_TIMES, sizes as in WEEK_SIZES.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const GUARD_SCENE := "res://entities/hazards/pest/guard.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const WEEK := "res://data/run/layouts/wild_week.tres"
## Monday's waves, and the other days'.
const MONDAY_TIMES := [5.0, 90.0, 150.0, 210.0]
const WAVE_TIMES := [5.0, 70.0, 120.0, 170.0, 220.0]
## Each day's wave sizes, Monday to Friday.
const WEEK_SIZES := [[2, 2, 2, 2], [2, 3, 3, 2, 2], [3, 3, 3, 3, 2], [3, 3, 3, 4, 3], [3, 4, 3, 4, 3]]
## How far beat points and edges keep from the safe zones (m).
const MARGIN := 0.5
## The board's ground (x by z).
const BOARD := Rect2(-14, -9.9, 28, 16.5)
## Step of the grids sampled over zones and lawns (m).
const STEP := 0.25
## Step of the grid of spots to harvest from (m).
const SPOT_STEP := 0.2
## Room a beetle needs between its beat and a spore patch's collision (m).
const BEETLE_ROOM := 0.35
## Beetles out each day, Monday to Friday, besides the guard.
const BEETLES := [2, 2, 2, 2, 2]
## The share of the spots to harvest the far patch from that must go unseen by
## the guard for UNSEEN_TIME (s) or more at a time.
const UNSEEN_SHARE := 0.25
const UNSEEN_TIME := 3.0
## Least from the saw's block to the middle of a tree: room for an elf between (m).
const SAW_ROOM := 1.5
## The most people at a home, and the least from one to somebody at another home (m).
const HOUSEHOLD := 3
const HOMES_APART := 1.8
## The least walk from the packing stump to a tree (m).
const TREE_WALK := 8.0
## Step of the guard's walk in that check (s).
const WALK_STEP := 0.05

var level: Node
var layout: BoardLayout


func run() -> void:
	RunState.reset()
	LayoutLoader.start_id = "wild"
	level = load_level(LEVEL)
	await wait_frames(3)
	await physics_frame
	var loader := level.get_node("LayoutLoader") as LayoutLoader
	layout = loader.current()
	check("Wild is the board's first layout", loader.layouts.size() > 0
			and _id_of(loader.layouts[0]) == "wild")
	check("Wild is on the board", layout != null and layout.id == "wild")
	if layout == null:
		return
	disable_pests()
	_check_week()
	_check_spores()
	_check_zones(loader)
	_check_guard(loader)
	_check_guard_walk()
	_check_sneaking()
	_check_beats_out_of_safe_reach()
	_check_homes()
	_check_customer_spots()
	_check_between_bins()
	await _check_trees()
	_check_creek()
	_check_spawns()
	await _check_creek_carries()
	await _check_beetle_stays_out()


func _check_week() -> void:
	var plan := layout.plan
	check("Wild plays wild_week.tres", plan != null and plan.resource_path == WEEK,
			"%s" % (plan.resource_path if plan else "no plan"))
	if plan == null:
		return
	check("five days", plan.days.size() == 5, "%d" % plan.days.size())
	for i in mini(plan.days.size(), WEEK_SIZES.size()):
		var day := plan.days[i]
		check("%s's wave times" % day.day_name,
				Array(day.wave_times) == (MONDAY_TIMES if i == 0 else WAVE_TIMES), "%s" % day.wave_times)
		check("%s's wave sizes" % day.day_name,
				Array(day.wave_sizes) == WEEK_SIZES[i], "%s" % day.wave_sizes)
		check("%s is 5 minutes" % day.day_name, is_equal_approx(day.day_length, 300.0),
				"%.0f s" % day.day_length)


func _check_spores() -> void:
	var jar := load(SPORE_JAR) as DeliveryItem
	var patches := _patches()
	check("two spore patches", patches.size() == 2, "%d" % patches.size())
	for patch in patches:
		check("%s is a harvest bin of spore jars" % patch.name, patch.active and patch.harvest and patch.item == jar)
		check("%s is in the danger zone" % patch.name, _in_danger(patch.global_position), "at %s" % patch.global_position)
		check("%s holds 3 and regrows" % patch.name, patch.max_stock == 3 and patch.stock() == 3 and patch.regrow_time > 0.0)
	var others: Array[Node] = layout.find_children("*", "ItemBin", true, false).filter(
			func(bin: Node) -> bool: return not patches.has(bin))
	check("the only other bins are the post office's four", others.size() == 4 and others.all(
			func(bin: Node) -> bool: return bin.get_parent() == layout.get_node(^"PostOffice")), "%s" % [others])
	for bin_name: String in ["LampBin", "SporeJarBin", "FishbowlBin", "WoodBin"]:
		_check_stored(bin_name)
	_check_fishing()
	_check_saw()


## One saw, off, resting in the woods in nobody's way to a tree once it's on.
func _check_saw() -> void:
	var saws := get_nodes_in_group(&"tree_saws")
	check("one saw", saws.size() == 1, "%d" % saws.size())
	if saws.size() != 1:
		return
	var saw := saws[0] as TreeSaw
	check("it's off, and not to be seen", not saw.active and not saw.is_visible_in_tree())
	saw.active = true
	check("it's at rest, and safe", saw.tree() == null and SafeZones.contains(self, saw.global_position),
			"at %s" % saw.global_position)
	var model := saw.get_node(^"Model") as SawModel
	check("on, it shows, and keeps still", model.is_visible_in_tree() and model.saw_place().distance_to(saw.global_position) < 1.0 and not model.is_sliding(),
			"at %s" % model.saw_place())
	for tree: Node3D in get_nodes_in_group(&"choppable_trees"):
		var apart := saw.global_position.distance_to(tree.global_position)
		check("clear of %s" % tree.name, apart > SAW_ROOM, "%.2f m" % apart)


## One FishingSpot of fishbowls, in a safe zone on the pond's bank, its net
## over the water.
func _check_fishing() -> void:
	var spots := get_nodes_in_group(&"fishing_spots")
	check("one fishing spot", spots.size() == 1, "%d" % spots.size())
	var pond := _pond()
	check("one pond", pond != null)
	if spots.size() != 1 or pond == null:
		return
	var spot := spots[0] as FishingSpot
	check("the spot fishes fishbowls", spot.item != null and spot.item.id == &"fishbowl",
			str(spot.item.id) if spot.item else "none")
	check("the spot is safe, on the bank", SafeZones.contains(self, spot.global_position)
			and not pond.contains(spot.global_position), "at %s" % spot.global_position)
	var net := spot.net().global_position
	check("its net is over the pond", pond.contains(net), "net at %s" % net)


## The post office's [param bin_name] is an active, stored bin that starts the day
## empty, and Grab takes from it.
func _check_stored(bin_name: String) -> void:
	var bin := layout.get_node_or_null("PostOffice/" + bin_name) as ItemBin
	check("%s is active and stored, and empty" % bin_name, bin != null and bin.active and bin.stored
			and not bin.harvest and bin.hand_out and bin.start_stock == 0 and bin.stock() == 0
			and bin.is_in_group(&"item_bins"),
			"stored %s, hand_out %s, stock %d" % [bin.stored, bin.hand_out, bin.stock()] if bin else "missing")


## The danger zone is outside every safe zone, the rest of the board inside
## one, and the beetles' beats and edges keep clear.
func _check_zones(loader: LayoutLoader) -> void:
	var danger := _danger_rect()
	check("a danger zone", danger.has_area(), "%s" % danger)
	var safe: Array[Vector3] = []
	for p in _grid(danger):
		if SafeZones.contains(self, p):
			safe.append(p)
	check("no point of the danger zone is safe", safe.is_empty(), "safe %s" % [safe.slice(0, 5)])
	var unsafe: Array[Vector3] = []
	for p in _grid(BOARD):
		if not danger.has_point(Vector2(p.x, p.z)) and not SafeZones.contains(self, p) 				and p.x < danger.end.x and p.z > danger.position.y:
			unsafe.append(p)
	check("everywhere else is", unsafe.is_empty(), "unsafe %s" % [unsafe.slice(0, 5)])
	var outside: Array[Vector3] = []
	for route in layout.corner().pest_routes():
		for point in route:
			if SafeZones.contains(self, point, MARGIN) or not _in_danger(point):
				outside.append(point)
	for edge in layout.pest_edges:
		if SafeZones.contains(self, edge, MARGIN):
			outside.append(edge)
	check("every beat point and pest edge keeps to the danger zone's side", outside.is_empty()
			and layout.pest_edges.size() > 0, "%s" % [outside])
	var routes := layout.corner().pest_routes()
	check("three beats", routes.size() == 3, "%d" % routes.size())
	for patch in _patches():
		var cylinder := (patch.get_node(^"Body/Shape") as CollisionShape3D).shape as CylinderShape3D
		var room := cylinder.radius + BEETLE_ROOM
		check("one beat passes behind %s, one in front, clear of it" % patch.name, routes.size() == 3
				and Array(routes[0]).all(func(point: Vector3) -> bool: return point.z < patch.global_position.z - room)
				and Array(routes[1]).all(func(point: Vector3) -> bool: return point.z > patch.global_position.z + room),
				"at %s, %.2f m needed" % [patch.global_position, room])
	check("the loader gave the spawner Wild's routes",
			loader.pest_spawner != null and loader.pest_spawner.routes == routes)


## The guard's beat keeps to the danger zone, clear of the far patch.
## Wherever an elf harvests the far patch from, it's inside the leash; on
## the near patch's bridge side it's outside.
func _check_guard(loader: LayoutLoader) -> void:
	var spawner := loader.pest_spawner
	var beat := layout.corner().guard_route()
	check("a guard's beat of two points reaches the spawner", beat.size() == 2 and spawner.guard_route == beat, "%s" % beat)
	var patches := _patches()
	if beat.size() != 2 or patches.size() != 2:
		return
	patches.sort_custom(func(a: ItemBin, b: ItemBin) -> bool: return a.global_position.x < b.global_position.x)
	var near := patches[0].global_position
	var far := patches[1].global_position
	var outside: Array[Vector3] = []
	for point in beat:
		if SafeZones.contains(self, point, MARGIN) or not _in_danger(point):
			outside.append(point)
	check("the guard's beat is in the danger zone, clear of the safe zones", outside.is_empty(), "%s" % [outside])
	var closest := Geometry3D.get_closest_point_to_segment(far, beat[0], beat[1])
	var radius := ((patches[1].get_node(^"Body/Shape") as CollisionShape3D).shape as CylinderShape3D).radius
	check("clear of the far patch", closest.distance_to(far) > radius + BEETLE_ROOM, "%.2f m" % closest.distance_to(far))
	var guard := (load(GUARD_SCENE) as PackedScene).instantiate() as Pest
	var leash := guard.leash_range
	guard.free()
	var elf := get_first_node_in_group(&"players") as Elf
	var post := (beat[0] + beat[1]) * 0.5
	var free_at_far: Array[Vector3] = []
	var caught_at_near: Array[Vector3] = []
	for i in 24:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0)
		if (far + way * elf.pickup_range).distance_to(post) > leash:
			free_at_far.append(far + way * elf.pickup_range)
		# The bridges are to the west.
		if way.x <= 0.0 and (near + way * elf.pickup_range).distance_to(post) <= leash:
			caught_at_near.append(near + way * elf.pickup_range)
	check("the leash reaches everywhere the far patch is harvested from", free_at_far.is_empty(), "not %s" % [free_at_far])
	check("but not the near patch's bridge side", caught_at_near.is_empty(), "%s" % [caught_at_near])
	check("nobody can whack it on its beat from past the leash", beat[0].distance_to(post) + elf.whack_range < leash,
			"%.2f m to an end, leash %.2f m" % [beat[0].distance_to(post), leash])
	for i in BEETLES.size():
		spawner.set_day(i)
		check("%d beetles besides it on day %d" % [BEETLES[i], i + 1], spawner.max_for_day() == BEETLES[i],
				"%d" % spawner.max_for_day())
	spawner.set_day(0)


## Nowhere an elf can walk to in a safe zone is in whack reach of a beat: from there
## it could beat a pest that can't touch it.
func _check_beats_out_of_safe_reach() -> void:
	var elf := get_first_node_in_group(&"players") as Elf
	var beats := layout.corner().pest_routes()
	beats.append(layout.corner().guard_route())
	var bad: Array[Vector3] = []
	var nearest := INF
	for spot in _walkable(elf):
		if not SafeZones.contains(self, spot):
			continue
		for beat in beats:
			var gap := spot.distance_to(Geometry3D.get_closest_point_to_segment(spot, beat[0], beat[1]))
			nearest = minf(nearest, gap)
			if gap <= elf.whack_range:
				bad.append(spot)
	check("setup: an elf can walk to safe places not far past whack reach", nearest < elf.whack_range + 1.0,
			"nearest %.2f m" % nearest)
	check("no pest on its beat can be whacked from a safe zone", bad.is_empty(),
			"%.2f m at the nearest, from %s" % [nearest, bad.slice(0, 6)])


## Every spot of a SPOT_STEP grid [param elf] can walk to from where it is.
func _walkable(elf: Elf) -> Array[Vector3]:
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = 1.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = elf.collision_mask
	query.exclude = [elf.get_rid()]
	var space := elf.get_world_3d().direct_space_state
	var start := flat(elf.global_position)
	var found: Array[Vector3] = [start]
	var seen: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	while not open.is_empty():
		var at: Vector2i = open.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := at + step
			if seen.has(next) or absi(next.x) > 100 or absi(next.y) > 100:
				continue
			seen[next] = true
			var spot := start + Vector3(next.x, 0, next.y) * SPOT_STEP
			query.transform.origin = spot + Vector3.UP * 0.75
			if space.intersect_shape(query, 1).is_empty():
				found.append(spot)
				open.append(next)
	return found


## Steps the real guard through its whole beat (walk and pauses, by its own
## numbers, without waiting) with an elf on each spot it can harvest the far
## patch from: enough spots go unseen for a while, none all the time.
func _check_guard_walk() -> void:
	var elf := get_first_node_in_group(&"players") as Elf
	var home := elf.global_position
	var patches := _patches()
	patches.sort_custom(func(a: ItemBin, b: ItemBin) -> bool: return a.global_position.x < b.global_position.x)
	var far := patches[1]
	var spots := _harvest_spots(elf, far)
	var guard := (load(GUARD_SCENE) as PackedScene).instantiate() as Pest
	level.add_child(guard)
	guard.start(layout.corner().guard_route(), PackedVector3Array(), true)
	guard.set_physics_process(false)
	var walk := _walk_of(guard, layout.corner().guard_route())
	var long_enough := 0
	var always: Array[Vector3] = []
	var best := 0.0
	for spot in spots:
		elf.global_position = spot
		# The longest unseen stretch. Twice round, so one over the end of the walk
		# is whole.
		var unseen := 0
		var longest := 0
		for i in walk.size() * 2:
			guard.global_position = walk[i % walk.size()]
			unseen = 0 if guard._best_target() == elf else unseen + 1
			longest = maxi(longest, unseen)
		if longest >= walk.size():
			always.append(spot)
			continue
		best = maxf(best, longest * WALK_STEP)
		long_enough += int(longest * WALK_STEP >= UNSEEN_TIME)
	guard.free()
	elf.global_position = home
	var share := long_enough / maxf(spots.size(), 1.0)
	check("setup: there are spots to harvest the far patch from", spots.size() >= 40, "%d" % spots.size())
	check("enough of them go unseen by the guard for %.0f s or more" % UNSEEN_TIME, share >= UNSEEN_SHARE,
			"%.0f%% of %d, %.2f s at best" % [share * 100.0, spots.size(), best])
	check("none is always unseen", always.is_empty(), "%d, such as %s" % [always.size(), always.slice(0, 3)])


## With the middle beat's beetle at either end, some spots to harvest each patch
## from are out of its sight, so an elf can sneak by timing it.
func _check_sneaking() -> void:
	var elf := get_first_node_in_group(&"players") as Elf
	var home := elf.global_position
	var routes := layout.corner().pest_routes()
	if routes.size() < 3:
		return
	var pest := (load(PEST_SCENE) as PackedScene).instantiate() as Pest
	var sight := pest.spot_range
	pest.free()
	for patch in _patches():
		var spots := _harvest_spots(elf, patch)
		for end in routes[2]:
			var hidden := spots.filter(func(spot: Vector3) -> bool: return flat(spot).distance_to(flat(end)) > sight).size()
			check("%s has spots out of sight of the middle beat's end at %s" % [patch.name, end], hidden > 0,
					"%d of %d" % [hidden, spots.size()])
	elf.global_position = home


## Where [param guard] is every WALK_STEP s of once round [param beat], from
## arriving at its first point.
func _walk_of(guard: Pest, beat: PackedVector3Array) -> PackedVector3Array:
	var walk := PackedVector3Array()
	for i in beat.size():
		for step in roundi(guard.patrol_pause / WALK_STEP):
			walk.append(beat[i])
		var next := beat[(i + 1) % beat.size()]
		var steps := roundi(beat[i].distance_to(next) / guard.patrol_speed / WALK_STEP)
		for step in steps:
			walk.append(beat[i].lerp(next, step / float(steps)))
	return walk


## Every spot, SPOT_STEP apart, where [param elf] has room to stand and an
## empty-handed Use would harvest [param patch].
func _harvest_spots(elf: Elf, patch: ItemBin) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var body: CollisionShape3D = elf.find_children("*", "CollisionShape3D", false, false)[0]
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape
	query.collision_mask = elf.collision_mask
	query.exclude = [elf.get_rid()]
	var across := Vector2.ONE * elf.pickup_range
	var middle := Vector2(patch.global_position.x, patch.global_position.z)
	for spot in _grid(Rect2(middle - across, across * 2.0), SPOT_STEP):
		elf.global_position = spot
		# Just clear of the ground.
		query.transform = body.global_transform.translated(Vector3.UP * 0.05)
		if elf.reach().gather_target() == patch \
				and elf.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			spots.append(spot)
	return spots


func _check_homes() -> void:
	var homes: Array[Home] = []
	for node in layout.find_children("*", "Home", true, false):
		homes.append(node as Home)
	check("three homes", homes.size() == 3, "%d" % homes.size())
	for home in homes:
		# Open cottages: no fence, gate or mailbox; customers a step out.
		check("%s is open (no yard, no mailbox)" % home.name,
				not home.has_yard and not home.is_in_group("yards") and home.get_mailbox() == null
				and home.get_mailbox_zone() == null and home.get_fence() == null,
				"has_yard %s, mailbox %s" % [home.has_yard, home.get_mailbox()])
		check("%s's customers stand 1 m out from the doorstep" % home.name,
				is_equal_approx(home.customer_distance, 1.0), "%.2f m" % home.customer_distance)
		check("%s and its customers are safe" % home.name, SafeZones.contains(self, home.global_position)
				and SafeZones.contains(self, home.customer_spot().origin))
		# Its lawn, as its lawn zone grades it, against the others'.
		var shared: Array[String] = []
		for x in range(int(home.width / STEP) + 1):
			for z in range(int(home.yard_depth / STEP) + 1):
				var point := home.to_global(Vector3(x * STEP - home.width * 0.5, 0, z * STEP))
				for other in homes:
					if other != home and _on_lawn(other, point) and not shared.has(str(other.name)):
						shared.append(str(other.name))
		check("%s's lawn overlaps no other" % home.name, _on_lawn(home, home.to_global(Vector3.BACK))
				and shared.is_empty(), "overlaps %s" % [shared])


## Everyone in a household of HOUSEHOLD at each home stands on the board, safe, where an elf
## can walk to them, and in the camera's sight: no home between it and their chest. People at
## different homes keep apart.
func _check_customer_spots() -> void:
	var elf := get_first_node_in_group(&"players") as Elf
	var walkable := _walkable(elf)
	var rig := get_first_node_in_group(&"camera_rigs") as CameraRig
	var eye := rig.camera.global_position
	var homes := layout.find_children("*", "Home", true, false)
	var taken: Dictionary[Vector3, Home] = {}
	var nearest_other := INF
	for home: Home in homes:
		for i in HOUSEHOLD:
			var spot := home.customer_spot(i, HOUSEHOLD).origin
			var who := "%s's person %d" % [home.name, i + 1]
			check("%s stands on the board, safe" % who, BOARD.grow(-0.5).has_point(Vector2(spot.x, spot.z))
					and SafeZones.contains(self, spot), "at %s" % spot)
			var nearest := INF
			for at in walkable:
				nearest = minf(nearest, flat(at).distance_to(flat(spot)))
			check("%s can be walked up to" % who, nearest <= SPOT_STEP, "%.2f m at the nearest" % nearest)
			var hidden_by := _homes_between(spot + Vector3.UP * 0.7, eye, homes)
			check("%s is seen by the camera" % who, hidden_by.is_empty(), "behind %s" % [hidden_by])
			for other in taken:
				if taken[other] != home:
					nearest_other = minf(nearest_other, other.distance_to(spot))
			taken[spot] = home
		var behind := home.to_global(Vector3(0, 0.3, -home.depth - 0.3))
		check("setup: it wouldn't see someone behind %s" % home.name,
				_homes_between(behind, eye, homes).has(str(home.name)))
	check("people at different homes stand apart", nearest_other >= HOMES_APART, "%.2f m" % nearest_other)


## The homes with a part (its box) between [param from] and [param to].
func _homes_between(from: Vector3, to: Vector3, homes: Array[Node]) -> Array[String]:
	var found: Array[String] = []
	for home in homes:
		for mesh in _meshes(home):
			var into := mesh.global_transform.affine_inverse()
			if mesh.is_visible_in_tree() and mesh.get_aabb().intersects_segment(into * from, into * to):
				found.append(str(home.name))
				break
	return found


## Every mesh under [param node]. A home's parts are internal children, which
## find_children() skips.
func _meshes(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for child in node.get_children(true):
		if child is MeshInstance3D:
			found.append(child)
		found.append_array(_meshes(child))
	return found


## An elf fits between each two of the post office's bins.
func _check_between_bins() -> void:
	var elf := get_first_node_in_group(&"players") as Elf
	var bins: Array[Node] = layout.get_node(^"PostOffice").find_children("*", "ItemBin", false, false)
	bins.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.x < b.position.x)
	var query := PhysicsShapeQueryParameters3D.new()
	var body := elf.get_node(^"Shape") as CollisionShape3D
	query.shape = body.shape
	# Just clear of the ground.
	var up := Vector3.UP * (body.position.y + 0.05)
	query.collision_mask = elf.collision_mask
	query.exclude = [elf.get_rid()]
	var space := elf.get_world_3d().direct_space_state
	query.transform.origin = (bins[0] as Node3D).global_position + up
	check("setup: a bin is in an elf's way", not space.intersect_shape(query, 1).is_empty())
	for i in bins.size() - 1:
		var middle := ((bins[i] as Node3D).global_position + (bins[i + 1] as Node3D).global_position) * 0.5
		query.transform.origin = middle + up
		check("an elf fits between %s and %s" % [bins[i].name, bins[i + 1].name],
				space.intersect_shape(query, 1).is_empty(), "at %s" % middle)


## True if [param point] is on [param home]'s lawn: the house's width, out to
## yard_depth (an open cottage's lawn zone; yard_contains needs a fence).
func _on_lawn(home: Home, point: Vector3) -> bool:
	var local := home.to_local(point)
	return absf(local.x) <= home.width * 0.5 and local.z >= 0.0 and local.z <= home.yard_depth


## Three trees, safe, each a real walk from the packing stump. Whichever side one is chopped
## from, its logs land on the board and out of the water, on the tree's side of it, where an elf
## can pick them up. So do the old tree's.
func _check_trees() -> void:
	var elf := get_first_node_in_group(&"players") as Elf
	var trees := get_nodes_in_group(&"choppable_trees")
	check("three choppable trees, all safe", trees.size() == 3 and trees.all(func(tree: ChoppableTree) -> bool:
			return SafeZones.contains(self, tree.global_position)), "%d trees" % trees.size())
	var walkable := _walkable(elf)
	var table := layout.find_children("*", "PackingTable", true, false)[0] as Node3D
	var stump := flat(table.global_position) + Vector3.BACK
	for tree: ChoppableTree in trees:
		var beside := tree.global_position + flat(stump - tree.global_position).normalized() * 1.0
		var walk := WalkDistances.measure(elf.get_world_3d().direct_space_state, stump,
				PackedVector3Array([beside]), BOARD, 0.32)[0]
		check("%s is a walk from the packing stump" % tree.name, walk >= TREE_WALK, "%.1f m" % walk)
		var bad: Array[String] = []
		for i in 8:
			tree.reset()
			var from := tree.global_position + Vector3.BACK.rotated(Vector3.UP, TAU * i / 8.0) * 1.1
			var out: Package = null
			while out == null:
				out = tree.chop(from)
			if not _can_fetch(out, tree, walkable, elf):
				bad.append("from side %d at %s" % [i, out.global_position])
			out.free()
		check("%s's logs land where they can be fetched" % tree.name, bad.is_empty(), str(bad))
		await _check_old_tree_at(tree, walkable, elf)


func _check_old_tree_at(tree: ChoppableTree, walkable: Array[Vector3], elf: Elf) -> void:
	var run_seed := RunState.run_seed
	while OldTree.pick(self) != tree:
		RunState.run_seed += 1
	tree.set_todays_jobs([SideJob.OLD_TREE])
	RunState.run_seed = run_seed
	var there := get_nodes_in_group(&"packages")
	var old := tree.old_tree()
	while tree.is_choppable():
		tree.chop(tree.global_position + Vector3.BACK)
	await until(old.is_felled, 3.0)
	var logs := get_nodes_in_group(&"packages").filter(func(each: Node) -> bool: return not there.has(each))
	var bad := logs.filter(func(each: Package) -> bool: return not _can_fetch(each, tree, walkable, elf))
	check("%s as the old tree: all its logs can be fetched" % tree.name, logs.size() == old.logs and bad.is_empty(),
			"%d logs, not %s" % [logs.size(), bad.map(func(each: Package) -> Vector3: return each.global_position)])
	for each: Package in logs:
		each.free()
	tree.set_todays_jobs([])


## Whether [param elf] can stand within reach of [param out], and it's on the board and not over
## or in the water from [param tree].
func _can_fetch(out: Package, tree: ChoppableTree, walkable: Array[Vector3], elf: Elf) -> bool:
	var at := flat(out.global_position)
	if not BOARD.has_point(Vector2(at.x, at.z)):
		return false
	for i in 21:
		var point := flat(tree.global_position).lerp(at, i / 20.0)
		if _in_creek(point) or _pond().contains(point):
			return false
	return walkable.any(func(spot: Vector3) -> bool: return flat(spot).distance_to(at) < elf.pickup_range * 0.7)


## Two bridges over the creek, and its last piece drains into the pond.
func _check_creek() -> void:
	var bridges := layout.find_children("*", "Bridge", true, false)
	check("two bridges", bridges.size() == 2, "%d" % bridges.size())
	for node in bridges:
		var bridge := node as Bridge
		var half := bridge.length * 0.5
		check("%s crosses the creek, bank to bank" % bridge.name, _in_creek(bridge.global_position)
				and not _in_creek(bridge.to_global(Vector3(half, 0, 0)))
				and not _in_creek(bridge.to_global(Vector3(-half, 0, 0))))
	var drains := 0
	for creek: Creek in layout.find_children("*", "Creek", true, false):
		if creek.drain:
			drains += 1
			var end := creek.to_global(Vector3(0, 0, -creek.length * 0.5))
			check("the creek drains into the pond", _pond() != null and _pond().contains(end), "ends at %s" % end)
	check("one drain", drains == 1, "%d" % drains)


## A box dropped in at the creek's top end drifts round both corners to the
## pond and is back on the counter, never leaving the water on the way.
func _check_creek_carries() -> void:
	var top := layout.get_node(^"Obstacles/CreekSide1") as Creek
	var counter := layout.get_node(^"PostOffice/PackageCounter") as PackageCounter
	var box: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	box.item = load(SPORE_JAR) as DeliveryItem
	box.lifetime = 0.0
	level.add_child(box)
	box.global_position = top.to_global(Vector3(0, 0.3, top.length * 0.5 - 0.6))
	box.release()
	var length := 0.0
	for creek: Creek in layout.find_children("*", "Creek", true, false):
		length += creek.length
	var strayed := [Vector3.ZERO]
	var back := await until(func() -> bool:
		if counter.packages().has(box):
			return true
		if not _in_creek(box.global_position) and not _pond().contains(box.global_position):
			strayed[0] = box.global_position
		return false, length / top.push_speed + 2.0)
	check("a box dropped in the creek comes back to the counter", back, "at %s" % box.global_position)
	check("and stays in the water on the way", strayed[0] == Vector3.ZERO, "out at %s" % strayed[0])


func _check_spawns() -> void:
	var zone := layout.get_node_or_null(^"PostOffice/SafeZone") as SafeZone
	var spawns := layout.elf_spawns()
	check("two elf spawns, on the post office stand", spawns.size() == 2 and zone != null
			and spawns.all(func(spawn: Marker3D) -> bool: return zone.contains(spawn.global_position)))


## The corner's bins, not the post office's: the spore patches.
func _patches() -> Array[ItemBin]:
	var found: Array[ItemBin] = []
	for bin: ItemBin in layout.find_children("*", "ItemBin", true, false):
		if bin.get_parent() == layout.corner():
			found.append(bin)
	return found


func _pond() -> Pond:
	var ponds := layout.find_children("*", "Pond", true, false)
	return ponds[0] as Pond if ponds.size() == 1 else null


func _in_creek(point: Vector3) -> bool:
	return layout.find_children("*", "Creek", true, false).any(
			func(creek: Creek) -> bool: return creek.contains(point))


## The danger zone: its ground patch's rect (x by z).
func _danger_rect() -> Rect2:
	var ground := layout.corner().get_node_or_null(^"DangerGround") as GroundPatch
	if ground == null:
		return Rect2()
	return Rect2(Vector2(ground.global_position.x, ground.global_position.z) - ground.size * 0.5, ground.size)


func _in_danger(point: Vector3) -> bool:
	return _danger_rect().has_point(Vector2(point.x, point.z))


## Points [param step] apart over [param rect] (x by z), its edges included.
func _grid(rect: Rect2, step := STEP) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for col in int(rect.size.x / step) + 1:
		for row in int(rect.size.y / step) + 1:
			points.append(Vector3(rect.position.x + col * step, 0, rect.position.y + row * step))
	return points


## A carrier on the front bridge's post office end, a beetle near it at the
## other end: over 5 s the beetle never steps into a safe zone.
func _check_beetle_stays_out() -> void:
	var bridge := layout.get_node_or_null(^"Obstacles/FrontBridge") as Bridge
	check("a front bridge", bridge != null)
	if bridge == null:
		return
	var elf := get_first_node_in_group(&"players") as Elf
	elf.global_position = flat(bridge.global_position) + Vector3.BACK * 0.6
	elf.velocity = Vector3.ZERO
	elf.set_physics_process(false)
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	level.add_child(package)
	elf._pick_up(package)
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	level.add_child(pest)
	var at := flat(bridge.global_position) + Vector3.FORWARD * 1.2
	check("setup: the carrier is safe, the beetle isn't", SafeZones.contains(self, elf.global_position)
			and not SafeZones.contains(self, at))
	pest.start(PackedVector3Array([at, at + Vector3.RIGHT * 4.0]), PackedVector3Array())
	var stepped_in := false
	for i in 5 * FPS:
		await wait_frames(1)
		if not is_instance_valid(pest):
			break
		stepped_in = stepped_in or SafeZones.contains(self, pest.global_position, -0.05)
	check("a beetle never steps into a safe zone", not stepped_in)
	check("and the carrier keeps the box", elf.is_carrying())


func _id_of(scene: PackedScene) -> String:
	var node := scene.instantiate()
	var id := (node as BoardLayout).id if node is BoardLayout else ""
	node.free()
	return id
