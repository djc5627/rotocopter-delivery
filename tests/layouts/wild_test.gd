extends GameTest
## The Wild layout: spores grow in a patch across the creek, harvested by
## holding (ItemBin.harvest), the whole village side behind
## the creek is a safe zone so beetles stay in the wild, every beat and pest
## edge is out in the wild, and four homes stand two on each side of the
## creek, with none where Split's Home5 was. The cottages are open: no
## yard, fence or mailbox, and customers wait 1 m out from the doorstep. Lamps come from beetles: its
## pests drop lamps. All three post office bins are stored (they hold only
## what's deposited) and hold 0 at the start of a day. Fishbowls are fished:
## one FishingSpot of fishbowls on the village bank, inside the safe zone,
## with its bobber out over the creek. Its week is wild_week.tres: five days,
## waves at 30, 90, 150 and 210 s, sizes as in WEEK_SIZES.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const LAMP := "res://data/items/lamp.tres"
const WEEK := "res://data/run/layouts/wild_week.tres"
const WAVE_TIMES := [30.0, 90.0, 150.0, 210.0]
## Each day's wave sizes, Monday to Friday.
const WEEK_SIZES := [[2, 3, 3, 2], [2, 3, 3, 3], [3, 3, 3, 3], [3, 4, 3, 3], [3, 4, 4, 3]]
## The creek's middle line (z), from Split.
const CREEK_Z := 0.8
## How far beat points and edges keep from the safe village (m).
const MARGIN := 0.5
## Where Split's Home5 stood.
const HOME5_AT := Vector3(0, 0, 4.8)
## The village side's grid, inside the board (x from, x to, z from, z to).
const VILLAGE := Rect2(-11.5, -8.5, 23, 9.2)
## A carrier just across the bridge (x = -4) on the village side, and a
## beetle on the wild side facing it.
const ELF_AT := Vector3(-4, 0, 0.2)
const PEST_AT := Vector3(-4, 0, 2.0)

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
	_check_safe_village(loader)
	_check_homes()
	_check_lamps(loader)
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
		check("%s's waves at 30, 90, 150, 210 s" % day.day_name,
				Array(day.wave_times) == WAVE_TIMES, "%s" % day.wave_times)
		check("%s's wave sizes" % day.day_name,
				Array(day.wave_sizes) == WEEK_SIZES[i], "%s" % day.wave_sizes)
		check("%s is 5 minutes" % day.day_name, is_equal_approx(day.day_length, 300.0),
				"%.0f s" % day.day_length)


func _check_spores() -> void:
	var jar := load(SPORE_JAR) as DeliveryItem
	var patch := layout.get_node_or_null(^"SporePatch") as ItemBin
	check("the patch is a harvest bin of spore jars", patch != null and patch.active
			and patch.harvest and patch.item == jar and not patch.stored)
	check("the patch is in the wild, across the creek", patch != null
			and patch.global_position.z > CREEK_Z + 1.0,
			"at %s" % (patch.global_position if patch else Vector3.ZERO))
	check("the patch holds 3 and regrows", patch != null and patch.max_stock == 3 and patch.stock() == 3)
	var office_spores := layout.get_node_or_null(^"PostOffice/SporeJarBin") as ItemBin
	_check_stored(office_spores, "spore jar")
	_check_stored(layout.get_node_or_null(^"PostOffice/FishbowlBin") as ItemBin, "fishbowl")
	_check_fishing()


## One FishingSpot of fishbowls, inside the village safe zone, its bobber
## over the creek's water.
func _check_fishing() -> void:
	var spots := get_nodes_in_group(&"fishing_spots")
	check("one fishing spot", spots.size() == 1, "%d" % spots.size())
	if spots.size() != 1:
		return
	var spot := spots[0] as FishingSpot
	check("the spot fishes fishbowls", spot.item != null and spot.item.id == &"fishbowl",
			str(spot.item.id) if spot.item else "none")
	var zone := layout.get_node_or_null(^"VillageSafeZone") as SafeZone
	check("the spot is inside the village safe zone", zone != null and zone.contains(spot.global_position),
			"at %s" % spot.global_position)
	var bobber := (spot.get_node(^"Bobber") as Node3D).global_position
	var in_water := false
	for creek in layout.find_children("*", "Creek", true, false):
		if (creek as Creek).contains(bobber + Vector3.UP * 0.05):
			in_water = true
	check("its bobber is over the creek", in_water, "bobber at %s" % bobber)


## [param bin] is an active, stored post office bin at 0, not harvested.
func _check_stored(bin: ItemBin, what: String) -> void:
	check("the post office's %s bin is active and stored, at 0" % what, bin != null and bin.active
			and bin.stored and not bin.harvest and bin.start_stock == 0 and bin.stock() == 0
			and bin.is_in_group(&"item_bins"),
			"stored %s, stock %d" % [bin.stored, bin.stock()] if bin else "missing")


func _check_safe_village(loader: LayoutLoader) -> void:
	var unsafe: Array[Vector3] = []
	var x := VILLAGE.position.x
	while x <= VILLAGE.end.x:
		var z := VILLAGE.position.y
		while z <= VILLAGE.end.y:
			var p := Vector3(x, 0, z)
			if not SafeZones.contains(self, p):
				unsafe.append(p)
			z += 0.5
		x += 0.5
	check("the whole village side is safe", unsafe.is_empty(), "unsafe %s" % [unsafe.slice(0, 5)])
	var safe_points: Array[Vector3] = []
	for route in layout.pest_routes():
		for point in route:
			if SafeZones.contains(self, point, MARGIN) or point.z <= CREEK_Z + MARGIN:
				safe_points.append(point)
	for edge in layout.pest_edges:
		if SafeZones.contains(self, edge, MARGIN):
			safe_points.append(edge)
	check("every beat point and pest edge is in the wild", safe_points.is_empty(),
			"%s" % [safe_points])
	check("three beats", layout.pest_routes().size() == 3, "%d" % layout.pest_routes().size())
	var patch := layout.get_node(^"SporePatch") as Node3D
	var guarded := false
	for route in layout.pest_routes():
		if route.size() == 2:
			var a := Vector2(route[0].x, route[0].z)
			var b := Vector2(route[1].x, route[1].z)
			var p := Vector2(patch.global_position.x, patch.global_position.z)
			var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
			# In front of it: on the village side of the patch, within 2 m.
			if closest.distance_to(p) <= 2.0 and closest.y < p.y:
				guarded = true
	check("a beat passes in front of the patch", guarded)
	check("the loader gave the spawner Wild's routes",
			loader.pest_spawner != null and loader.pest_spawner.routes == layout.pest_routes())


func _check_homes() -> void:
	var homes := layout.find_children("*", "Home", true, false)
	var village := 0
	var wild := 0
	var at_home5 := false
	for node in homes:
		var home := node as Home
		if home.global_position.z < CREEK_Z:
			village += 1
		else:
			wild += 1
		if flat(home.global_position).distance_to(HOME5_AT) < 2.0:
			at_home5 = true
		# Open cottages: no fence, gate or mailbox; customers a step out.
		check("%s is open (no yard, no mailbox)" % home.name,
				not home.has_yard and not home.is_in_group("yards") and home.get_mailbox() == null
				and home.get_mailbox_zone() == null and home.get_fence() == null,
				"has_yard %s, mailbox %s" % [home.has_yard, home.get_mailbox()])
		check("%s's customers stand 1 m out from the doorstep" % home.name,
				is_equal_approx(home.customer_distance, 1.0), "%.2f m" % home.customer_distance)
	check("four homes, two on each side of the creek", homes.size() == 4 and village == 2 and wild == 2,
			"%d homes, %d village, %d wild" % [homes.size(), village, wild])
	check("no home where Home5 was", not at_home5)


func _check_lamps(loader: LayoutLoader) -> void:
	var lamp := load(LAMP) as DeliveryItem
	_check_stored(layout.get_node_or_null(^"PostOffice/LampBin") as ItemBin, "lamp")
	var spawner_drop: DeliveryItem = loader.pest_spawner.drop_item if loader.pest_spawner else null
	check("Wild's beetles drop lamps", layout.pest_drop == lamp and spawner_drop == lamp,
			"pest_drop %s, spawner %s" % [layout.pest_drop, spawner_drop])


## A carrier just across the bridge on the village side, a beetle facing it
## from the wild: over 5 s the beetle never ends a frame on the village side.
func _check_beetle_stays_out() -> void:
	var elf := get_first_node_in_group(&"players") as Elf
	elf.global_position = ELF_AT
	elf.velocity = Vector3.ZERO
	elf.set_physics_process(false)
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	level.add_child(package)
	elf._pick_up(package)
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	level.add_child(pest)
	pest.start(PackedVector3Array([PEST_AT, PEST_AT + Vector3.RIGHT * 4.0]), PackedVector3Array())
	# Facing -z, towards the elf (so it's in the beetle's cone).
	pest.global_rotation = Vector3.ZERO
	var deepest := PEST_AT.z
	for i in 5 * FPS:
		await wait_frames(1)
		if not is_instance_valid(pest):
			break
		deepest = minf(deepest, pest.global_position.z)
	check("a beetle never steps onto the village side", deepest >= CREEK_Z,
			"reached z %.2f" % deepest)
	check("and the carrier keeps the box", elf.is_carrying())


func _id_of(scene: PackedScene) -> String:
	var node := scene.instantiate()
	var id := (node as BoardLayout).id if node is BoardLayout else ""
	node.free()
	return id
