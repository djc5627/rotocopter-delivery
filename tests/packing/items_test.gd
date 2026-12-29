extends GameTest
## Items and boxes: the three packable DeliveryItems load with distinct ids and
## none of them is big. The items' and the recipes' colours are easy to tell apart, and
## their models stand on y = 0 at a readable size. A Package with an unpacked item shows
## the item's model and no box; packed, it's a cardboard box (the address's
## colour if it has one) with flaps in the item's colour and its sticker on top,
## and boxes that look the same share a mesh. A packed big item's box
## (mesh and collision shape) is big_box_scale times a small one's. is_big()
## is only true for a packed big item. A Package with no item keeps its old
## box size, strings and paper colour. The sticker stays the right way up on
## screen while the box is upright, and turns with it in flight. Come to rest on
## any of its sides, a box has its sticker on the one that's up.
## Builds its own packages; no level.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
const LOG := "res://data/items/log.tres"
const GLOWING_TANK := "res://data/items/glowing_tank.tres"
const FIREWOOD := "res://data/items/firewood.tres"
const FISH_STUMP := "res://data/items/fish_stump.tres"
const MUSHROOM_LOG := "res://data/items/mushroom_log.tres"
## The least two items' colours may differ, as a distance in RGB.
const COLOR_GAP := 0.25
## The shortest and tallest an item's model may be, in m.
const MODEL_HEIGHTS := Vector2(0.2, 0.6)
## How far the box you see may be from its collision box, in m.
const LOOK_GAP := 0.05


func run() -> void:
	var lamp := load(LAMP) as DeliveryItem
	var jar := load(SPORE_JAR) as DeliveryItem
	var bowl := load(FISHBOWL) as DeliveryItem
	var wood := load(LOG) as DeliveryItem
	_check_items(lamp, jar, bowl)
	check("the log loads", wood != null and wood.model != null)
	if lamp == null or jar == null or bowl == null or wood == null:
		return
	var tank := load(GLOWING_TANK) as DeliveryItem
	var mushroom_log := load(MUSHROOM_LOG) as DeliveryItem
	_check_look([lamp, jar, bowl, wood, tank, mushroom_log, load(FIREWOOD), load(FISH_STUMP)])

	var plain := _add_package(Vector3(0, 1, 0))
	var lamp_box := _add_package(Vector3(2, 1, 0))
	var bowl_box := _add_package(Vector3(4, 1, 0))
	await wait_frames(2)
	var plain_size := plain.box_size()
	_check_recipe_models([tank, mushroom_log], [lamp, jar, bowl, wood], plain_size)
	var plain_shape := _shape_size(plain)
	var paper := _box_color(plain)

	# Unpacked lamp: the model, no box.
	lamp_box.item = lamp
	lamp_box.packed = false
	check("an unpacked lamp shows no box", not lamp_box.shows_box(), str(lamp_box.box_size()))
	check("an unpacked lamp shows the lamp model", _model_path(lamp_box, "Mesh/Item") == lamp.model.resource_path,
			_model_path(lamp_box, "Mesh/Item"))
	check("and no box mesh or sticker", _mesh(lamp_box) == null and not _has_sticker(lamp_box))

	# Packed: a cardboard box with flaps in the lamp's colour and its sticker.
	lamp_box.packed = true
	check("a packed lamp shows a box", lamp_box.shows_box(), str(lamp_box.box_size()))
	check("its flaps are in the lamp's colour", _look(lamp_box).flap_color == lamp.color
			and _is_painted(lamp_box, lamp.color), str(_look(lamp_box).flap_color))
	check("the lamp's sticker is on it", _has_sticker(lamp_box)
			and _look(lamp_box).sticker_texture == ItemPicture.sticker_for(lamp.model))
	check("and no strings", not (lamp_box.get_node("Mesh/StringA") as Node3D).visible)
	check("and the loose lamp model is gone", _model_path(lamp_box, "Mesh/Item") == "",
			_model_path(lamp_box, "Mesh/Item"))
	check("the box itself is cardboard coloured", _look(lamp_box).card_color == _look(lamp_box).cardboard
			and _is_painted(lamp_box, _look(lamp_box).cardboard), str(_look(lamp_box).card_color))
	check("a small packed box is the plain box size", lamp_box.box_size().is_equal_approx(plain_size),
			"%s vs %s" % [lamp_box.box_size(), plain_size])

	# A fishbowl's box is the same size as a lamp's.
	bowl_box.item = bowl
	bowl_box.packed = true
	check("a packed fishbowl's box is the size of a lamp's", not bowl_box.is_big()
			and bowl_box.box_size().is_equal_approx(lamp_box.box_size())
			and _shape_size(bowl_box).is_equal_approx(_shape_size(lamp_box)), str(bowl_box.box_size()))
	_check_fits(bowl_box, "fishbowl")

	# Big: a big item's box is big_box_scale times the lamp's.
	bowl_box.item = make_big_item(FISHBOWL)
	bowl_box.packed = false
	check("an unpacked big item is not big", not bowl_box.is_big())
	bowl_box.packed = true
	var want := lamp_box.box_size() * bowl_box.big_box_scale
	check("a packed big item's box is big_box_scale times a lamp's", bowl_box.box_size().is_equal_approx(want),
			"%s vs %s (scale %.2f)" % [bowl_box.box_size(), want, bowl_box.big_box_scale])
	var want_shape := _shape_size(lamp_box) * bowl_box.big_box_scale
	check("and so is its collision shape", _shape_size(bowl_box).is_equal_approx(want_shape),
			"%s vs %s" % [_shape_size(bowl_box), want_shape])
	check("its flaps are in the fishbowl's colour", _is_painted(bowl_box, bowl.color)
			and not _is_painted(bowl_box, lamp.color), str(_look(bowl_box).flap_color))
	_check_fits(lamp_box, "small")
	_check_fits(bowl_box, "big")
	check("the plain package's shared box isn't resized", plain.box_size().is_equal_approx(plain_size)
			and _shape_size(plain).is_equal_approx(plain_shape),
			"%s, shape %s" % [plain.box_size(), _shape_size(plain)])

	# is_big().
	check("is_big is true for a packed big item", bowl_box.is_big())
	check("is_big is false for a packed lamp", not lamp_box.is_big())
	check("is_big is false for a plain package", not plain.is_big())

	# No item: as before.
	check("a package with no item shows the plain box", plain.shows_box() and not _has_sticker(plain)
			and (plain.get_node("Mesh/StringA") as Node3D).visible, str(plain.box_size()))
	# The scene's authored box size: 1.4 times a loose item's, as is the sticker.
	var size := Vector3(0.84, 0.59, 0.67)
	check("with its box size", plain_size.is_equal_approx(size), "%s vs %s" % [plain_size, size])
	check("and the cream card", paper.is_equal_approx(Color(0.97, 0.89, 0.73)), str(paper))
	check("the sticker is 0.7 m", is_equal_approx(_look(lamp_box).sticker_size, 0.7))
	var loose := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	loose.item = lamp
	loose.packed = false
	check("a loose item's collision is the old, small size, before it's in the tree too",
			loose.body_size() == Vector3(0.6, 0.42, 0.48))
	root.add_child(loose)
	check("and once it is", _shape_size(loose) == loose.body_size(), str(_shape_size(loose)))
	loose.packed = true
	check("packed, it's the box's", _shape_size(loose) == plain_shape and loose.body_size() == plain_shape, str(_shape_size(loose)))
	loose.free()

	# Back to no item: the box looks plain again.
	bowl_box.item = null
	check("clearing the item restores the plain box", bowl_box.box_size().is_equal_approx(plain_size)
			and not _has_sticker(bowl_box) and _mesh(bowl_box) == _mesh(plain) and _box_color(bowl_box) == paper
			and (bowl_box.get_node("Mesh/StringA") as Node3D).visible, str(bowl_box.box_size()))

	# Set before entering the tree: applied once it's ready.
	var early := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	early.item = jar
	early.packed = false
	early.position = Vector3(6, 1, 0)
	root.add_child(early)
	await wait_frames(1)
	check("an item set before _ready shows too", not early.shows_box()
			and _model_path(early, "Mesh/Item") == jar.model.resource_path, _model_path(early, "Mesh/Item"))

	_check_shared(lamp, jar)
	_check_address(lamp)
	await _check_sticker_turn(lamp, bowl)


## The box you see fills [param package]'s collision box, give or take LOOK_GAP.
func _check_fits(package: Package, label: String) -> void:
	var seen := _mesh(package).get_aabb()
	var half := _shape_size(package) * 0.5
	var low := (seen.position + half).abs()
	var high := (seen.end - half).abs()
	check("the %s box looks as big as its collision shape" % label, low[low.max_axis_index()] <= LOOK_GAP
			and high[high.max_axis_index()] <= LOOK_GAP and package.box_size().is_equal_approx(half * 2.0),
			"%s, shape %s" % [seen, half * 2.0])


func _check_shared(lamp: DeliveryItem, jar: DeliveryItem) -> void:
	var a := _add_package(Vector3(0, 1, 5))
	var b := _add_package(Vector3(2, 1, 5))
	a.item = lamp
	b.item = lamp
	check("two boxes of lamps share a mesh", _mesh(a) == _mesh(b))
	var before := _mesh(a)
	b.item = jar
	check("a box changed to spore jars is painted for them", _is_painted(b, jar.color)
			and not _is_painted(b, lamp.color)
			and _look(b).sticker_texture == ItemPicture.sticker_for(jar.model))
	check("and the other isn't", _mesh(a) == before and _is_painted(a, lamp.color))
	a.free()
	b.free()


func _check_address(lamp: DeliveryItem) -> void:
	var home := Home.new()
	home.roof_color = Color(0.15, 0.6, 0.6)
	var package := _add_package(Vector3(0, 1, 5))
	package.item = lamp
	package.address = home
	check("an addressed box's cardboard is its home's colour, and its flaps the item's",
			_is_painted(package, home.address_color()) and _is_painted(package, lamp.color)
			and not _is_painted(package, _look(package).cardboard), str(_look(package).card_color))
	package.address = null
	check("with no address it's cardboard again", _is_painted(package, _look(package).cardboard)
			and not _is_painted(package, home.address_color()), str(_look(package).card_color))
	package.free()
	home.free()


## With no camera, up on screen is -Z.
func _check_sticker_turn(lamp: DeliveryItem, bowl: DeliveryItem) -> void:
	var world := make_world()
	world.position.x = 50.0
	for item: DeliveryItem in [lamp, bowl]:
		var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
		package.item = item
		package.lifetime = 0.0
		world.add_child(package)
		package.position = Vector3(0, package.box_size().y * 0.5, 0)
		package.release()
		await wait_frames(3)
		package.rotation.y = PI * 0.5
		await wait_seconds(_look(package).turn_time + 0.1)
		check("turned on the ground, the %s sticker faces up the screen" % item.id,
				package.global_basis.z.x > 0.99 and _sticker_up(package).z < -0.99,
				"box %s, sticker up %s" % [package.global_basis.z, _sticker_up(package)])
		package.free()

	var camera := Camera3D.new()
	world.add_child(camera)
	camera.rotation_degrees = Vector3(-65, 90, 0)
	camera.make_current()
	var elf := add_scene("res://entities/elf/elf.tscn", Vector3(5, 0, 0), world) as Elf
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = lamp
	package.lifetime = 0.0
	elf._pick_up(package)
	var worst := 1.0
	for i in 20:
		elf.rotation.y += 0.4
		await wait_frames(2)
		worst = minf(worst, _sticker_up(package).dot(Vector3.LEFT))
	check("in the arms of a turning elf it faces up the camera's screen, without trailing", worst > 0.99,
			"%.3f at worst" % worst)

	package = elf._let_go()
	var before := _sticker_up_in_box(package)
	var turned := package.global_basis.y
	package.launch(Vector3(55, 1, 0), Vector3(1, 6, 0))
	await wait_seconds(0.3)
	var mesh := package.get_node("Mesh") as Node3D
	check("setup: the box spins in flight", package.is_flying() and mesh.global_basis.y.dot(turned) < 0.7,
			"%.2f" % mesh.global_basis.y.dot(turned))
	check("in flight the sticker turns with the box", _sticker_up_in_box(package).dot(before) > 0.999,
			"%s, was %s" % [_sticker_up_in_box(package), before])
	package.get_node("Mesh").scale = Vector3.ONE * 0.5
	check("and shrinks with it", is_equal_approx(_sticker(package).global_basis.get_scale().x, 0.5))

	# Set down turned after tumbling, it comes round and isn't there at once.
	package._flying = false
	mesh.transform = Transform3D.IDENTITY
	package.freeze = true
	package.global_transform = Transform3D(Basis(Vector3.UP, 0.0), world.position + Vector3(0, 0.21, 5))
	await wait_frames(2)
	var part_way := _sticker_up(package).dot(Vector3.LEFT)
	await wait_seconds(_look(package).turn_time + 0.05)
	check("once settled it eases the right way up", part_way < 0.95 and _sticker_up(package).dot(Vector3.LEFT) > 0.99,
			"%.2f, then %.2f" % [part_way, _sticker_up(package).dot(Vector3.LEFT)])

	for item: DeliveryItem in [lamp, bowl]:
		await _check_sides(item, world)
	world.free()
	await wait_frames(1)


## Rolls a box of [param item] onto each of its six sides, and lets it lie. The
## camera's screen has up at -X.
func _check_sides(item: DeliveryItem, world: Node3D) -> void:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.lifetime = 0.0
	world.add_child(package)
	package.position = Vector3(0, 1, 0)
	package.freeze = true
	var half := package.box_size() * 0.5
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.DOWN, Vector3.UP]:
		var roll := Basis(Vector3.RIGHT, PI) if side == Vector3.DOWN else Basis(Quaternion(side, Vector3.UP))
		package.basis = Basis(Vector3.UP, 0.7) * roll
		await wait_seconds(_look(package).turn_time + 0.1)
		var sticker := _sticker(package)
		var at := package.to_local(sticker.global_position)
		var beyond := at.dot(side) - (half * side).abs().length()
		# A quad's front is +Z.
		check("%s box with %s up: its sticker is on that side, the right way up" % [item.id, side],
				sticker.global_basis.z.normalized().y > 0.99 and _sticker_up(package).dot(Vector3.LEFT) > 0.99
				and beyond > 0.0 and beyond < 0.05, "facing %s, up %s, %.3f m out"
				% [sticker.global_basis.z.normalized(), _sticker_up(package), beyond])
		var width := (sticker.mesh as QuadMesh).size.x * sticker.global_basis.get_scale().x
		var room := INF
		for axis in 3:
			if is_zero_approx(side[axis]):
				room = minf(room, half[axis] * 2.0)
		check("%s box with %s up: it fits there, full-grown" % [item.id, side],
				width <= room * 1.05 and width > room * 0.8, "%.2f m on %.2f m" % [width, room])

	# Thrown again before the sticker has grown on its new side.
	var full := _sticker(package).scale.x
	package.basis = Basis(Vector3.RIGHT, PI)
	await until(func() -> bool: return _sticker(package).scale.x < full * 0.9, 0.5)
	var part_way := _sticker(package).scale.x
	package.launch(world.position + Vector3(0, 1, 0), Vector3(1, 6, 0))
	await wait_frames(3)
	check("%s box thrown while its sticker grows: it's full-size" % item.id, package.is_flying()
			and part_way < full * 0.9 and is_equal_approx(_sticker(package).scale.x, full),
			"%.2f part way, then %.2f of %.2f" % [part_way, _sticker(package).scale.x, full])
	package.free()


func _check_items(lamp: DeliveryItem, jar: DeliveryItem, bowl: DeliveryItem) -> void:
	check("the three items load", lamp != null and jar != null and bowl != null)
	if lamp == null or jar == null or bowl == null:
		return
	var ids := {lamp.id: true, jar.id: true, bowl.id: true}
	check("their ids are distinct", ids.size() == 3 and not ids.has(&""), str(ids.keys()))
	check("none is big", not bowl.big and not lamp.big and not jar.big,
			"lamp %s, jar %s, bowl %s" % [lamp.big, jar.big, bowl.big])
	check("each has a model", lamp.model != null and jar.model != null and bowl.model != null)


## Each pair's colours, and each model's bounds, measured before it has ever been
## in the tree (as ItemPicture and a pile do).
func _check_look(items: Array[DeliveryItem]) -> void:
	for i in items.size():
		var item := items[i]
		for other: DeliveryItem in items.slice(i + 1):
			var gap := Vector3(item.color.r, item.color.g, item.color.b).distance_to(
					Vector3(other.color.r, other.color.g, other.color.b))
			check("the %s and %s colours are easy to tell apart" % [item.id, other.id], gap >= COLOR_GAP,
					"%.2f apart" % gap)
		if item.model == null:
			continue
		var model := item.model.instantiate() as Node3D
		var bounds := ItemPicture._bounds(model, Transform3D.IDENTITY)
		model.free()
		check("the %s model stands on y = 0" % item.id, absf(bounds.position.y) <= 0.01, str(bounds))
		check("the %s model is a readable size" % item.id,
				bounds.size.y >= MODEL_HEIGHTS.x and bounds.size.y <= MODEL_HEIGHTS.y, str(bounds))


## Each recipe has a model of its own, no wider than the box it's packed in.
func _check_recipe_models(recipes: Array[DeliveryItem], singles: Array[DeliveryItem], box: Vector3) -> void:
	for recipe in recipes:
		check("the %s has its own model" % recipe.id, singles.all(func(single: DeliveryItem) -> bool:
				return single.model.resource_path != recipe.model.resource_path), recipe.model.resource_path)
		var model := recipe.model.instantiate() as Node3D
		var bounds := ItemPicture._bounds(model, Transform3D.IDENTITY)
		model.free()
		check("the %s fits in a box" % recipe.id, bounds.size.x <= box.x and bounds.size.z <= box.z,
				"%s in %s" % [bounds.size, box])


func _add_package(pos: Vector3) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.position = pos
	package.lifetime = 0.0
	root.add_child(package)
	return package


func _look(package: Package) -> PackageLook:
	return package.get_node("Mesh/Look") as PackageLook


func _mesh(package: Package) -> Mesh:
	return (package.get_node("Mesh") as MeshInstance3D).mesh


## The sticker's quad: an internal child, so it gets no outline.
func _sticker(package: Package) -> MeshInstance3D:
	for child in _look(package).get_children(true):
		if child is MeshInstance3D:
			return child
	return null


## Whether it shows a sticker with the picture its look says.
func _has_sticker(package: Package) -> bool:
	var sticker := _sticker(package)
	return sticker != null and sticker.is_visible_in_tree() and _look(package).sticker_texture != null \
			and (sticker.material_override as StandardMaterial3D).albedo_texture == _look(package).sticker_texture


## Which way the top of its sticker's picture points.
func _sticker_up(package: Package) -> Vector3:
	return _sticker(package).global_basis.y.normalized()


func _sticker_up_in_box(package: Package) -> Vector3:
	return _look(package).basis * _sticker(package).basis.y.normalized()


## Whether any of its box is drawn in [param color] (a mesh keeps 8 bits of it).
func _is_painted(package: Package, color: Color) -> bool:
	var mesh := _mesh(package) as ArrayMesh
	if mesh == null:
		return false
	for painted: Color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray:
		if absf(painted.r - color.r) + absf(painted.g - color.g) + absf(painted.b - color.b) < 0.02:
			return true
	return false


func _box_color(package: Package) -> Color:
	var box := package.get_node("Mesh") as MeshInstance3D
	return (box.get_active_material(0) as StandardMaterial3D).albedo_color


func _shape_size(package: Package) -> Vector3:
	return ((package.get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size


## The scene path of the model under [param holder_path], or "" if none.
func _model_path(package: Package, holder_path: String) -> String:
	var holder := package.get_node(holder_path)
	for child in holder.get_children():
		if not child.is_queued_for_deletion():
			return child.scene_file_path
	return ""
