extends GameTest
## The Wild layout (the gather prototype): the post office has no spore bin
## (spores grow in a patch across the creek), the whole village side behind
## the creek is a safe zone so beetles stay in the wild, every beat and pest
## edge is out in the wild, and four homes stand two on each side of the
## creek, with none where Split's Home5 was. Lamps come from beetles: Wild's
## post office has no lamp bin and its pests drop lamps, while Split and Open
## keep all three bins and no pest drop.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const LAMP := "res://data/items/lamp.tres"
const OTHER_LAYOUTS := ["res://levels/greybox_board/layouts/split.tscn",
		"res://levels/greybox_board/layouts/open.tscn"]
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
	_check_spores()
	_check_safe_village(loader)
	_check_homes()
	_check_lamps(loader)
	_check_other_layouts()
	await _check_beetle_stays_out()


func _check_spores() -> void:
	var jar := load(SPORE_JAR) as DeliveryItem
	var spore_bins: Array[ItemBin] = []
	for node in get_nodes_in_group(&"item_bins"):
		var bin := node as ItemBin
		if bin and bin.active and bin.item == jar:
			spore_bins.append(bin)
	var patch := layout.get_node_or_null(^"SporePatch") as ItemBin
	check("the only active spore bin is the patch", spore_bins.size() == 1 and spore_bins[0] == patch,
			"%s" % [spore_bins.map(func(b: ItemBin) -> String: return str(b.get_path()))])
	check("the patch is in the wild, across the creek", patch != null
			and patch.global_position.z > CREEK_Z + 1.0,
			"at %s" % (patch.global_position if patch else Vector3.ZERO))
	check("the patch holds 3 and regrows", patch != null and patch.max_stock == 3 and patch.stock() == 3)
	var office_spores := layout.get_node_or_null(^"PostOffice/SporeJarBin") as ItemBin
	check("the post office's spore bin is off", office_spores != null and not office_spores.active
			and not office_spores.is_in_group(&"item_bins"))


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
	check("four homes, two on each side of the creek", homes.size() == 4 and village == 2 and wild == 2,
			"%d homes, %d village, %d wild" % [homes.size(), village, wild])
	check("no home where Home5 was", not at_home5)


func _check_lamps(loader: LayoutLoader) -> void:
	var lamp := load(LAMP) as DeliveryItem
	var lamp_bins: Array[ItemBin] = []
	for node in get_nodes_in_group(&"item_bins"):
		var bin := node as ItemBin
		if bin and bin.active and bin.item == lamp:
			lamp_bins.append(bin)
	check("no active lamp bin in Wild", lamp_bins.is_empty(), "%d" % lamp_bins.size())
	var office_lamps := layout.get_node_or_null(^"PostOffice/LampBin") as ItemBin
	check("the post office's lamp bin is off", office_lamps != null and not office_lamps.active)
	var spawner_drop: DeliveryItem = loader.pest_spawner.drop_item if loader.pest_spawner else null
	check("Wild's beetles drop lamps", layout.pest_drop == lamp and spawner_drop == lamp,
			"pest_drop %s, spawner %s" % [layout.pest_drop, spawner_drop])


## Split and Open are untouched: three active bins in the post office, no
## pest drop.
func _check_other_layouts() -> void:
	for path: String in OTHER_LAYOUTS:
		var other := (load(path) as PackedScene).instantiate() as BoardLayout
		var active := 0
		for node in other.find_children("*", "ItemBin", true, false):
			if (node as ItemBin).active:
				active += 1
		check("%s: three active bins, no pest drop" % other.id, active == 3 and other.pest_drop == null,
				"%d active bins, drop %s" % [active, other.pest_drop])
		other.free()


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
