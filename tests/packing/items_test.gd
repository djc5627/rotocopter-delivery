extends GameTest
## Items and boxes: the three packable DeliveryItems load with distinct ids and
## only the fishbowl is big. All four items' colours are easy to tell apart, and
## their models stand on y = 0 at a readable size. A Package with an unpacked item shows
## the item's model and no box; packed, it's a box banded in the item's
## colour with a small copy of the item on its lid. A packed big item's box
## (mesh and collision shape) is big_box_scale times a small one's. is_big()
## is only true for a packed big item. A Package with no item keeps its old
## box size and paper colour. Builds its own packages; no level.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
const LOG := "res://data/items/log.tres"
## The least two items' colours may differ, as a distance in RGB.
const COLOR_GAP := 0.25
## The shortest and tallest an item's model may be, in m.
const MODEL_HEIGHTS := Vector2(0.2, 0.6)


func run() -> void:
	var lamp := load(LAMP) as DeliveryItem
	var jar := load(SPORE_JAR) as DeliveryItem
	var bowl := load(FISHBOWL) as DeliveryItem
	var wood := load(LOG) as DeliveryItem
	_check_items(lamp, jar, bowl)
	check("the log loads", wood != null and wood.model != null)
	if lamp == null or jar == null or bowl == null or wood == null:
		return
	_check_look([lamp, jar, bowl, wood])

	var plain := _add_package(Vector3(0, 1, 0))
	var lamp_box := _add_package(Vector3(2, 1, 0))
	var bowl_box := _add_package(Vector3(4, 1, 0))
	await wait_frames(2)
	var plain_size := plain.box_size()
	var plain_shape := _shape_size(plain)
	var paper := _box_color(plain)

	# Unpacked lamp: the model, no box.
	lamp_box.item = lamp
	lamp_box.packed = false
	check("an unpacked lamp shows no box", not lamp_box.shows_box(), str(lamp_box.box_size()))
	check("an unpacked lamp shows the lamp model", _model_path(lamp_box, "Mesh/Item") == lamp.model.resource_path,
			_model_path(lamp_box, "Mesh/Item"))
	check("and no band or lid", not _band(lamp_box).visible and _model_path(lamp_box, "Mesh/Lid") == "",
			"band %s, lid %s" % [_band(lamp_box).visible, _model_path(lamp_box, "Mesh/Lid")])

	# Packed: the box, banded in the lamp's colour, the lamp on the lid.
	lamp_box.packed = true
	check("a packed lamp shows a box", lamp_box.shows_box(), str(lamp_box.box_size()))
	check("its band is in the lamp's colour", _band(lamp_box).visible and _band_color(lamp_box).is_equal_approx(lamp.color),
			"visible %s, %s vs %s" % [_band(lamp_box).visible, _band_color(lamp_box), lamp.color])
	check("the lamp sits on the lid", _model_path(lamp_box, "Mesh/Lid") == lamp.model.resource_path,
			_model_path(lamp_box, "Mesh/Lid"))
	check("and the loose lamp model is gone", _model_path(lamp_box, "Mesh/Item") == "",
			_model_path(lamp_box, "Mesh/Item"))
	check("the box itself stays paper coloured", _box_color(lamp_box) == paper,
			"%s vs %s" % [_box_color(lamp_box), paper])
	check("a small packed box is the plain box size", lamp_box.box_size().is_equal_approx(plain_size),
			"%s vs %s" % [lamp_box.box_size(), plain_size])

	# Big: the fishbowl's box is big_box_scale times the lamp's.
	bowl_box.item = bowl
	bowl_box.packed = false
	check("an unpacked fishbowl is not big", not bowl_box.is_big())
	bowl_box.packed = true
	var want := lamp_box.box_size() * bowl_box.big_box_scale
	check("a packed fishbowl's box is big_box_scale times a lamp's", bowl_box.box_size().is_equal_approx(want),
			"%s vs %s (scale %.2f)" % [bowl_box.box_size(), want, bowl_box.big_box_scale])
	var want_shape := _shape_size(lamp_box) * bowl_box.big_box_scale
	check("and so is its collision shape", _shape_size(bowl_box).is_equal_approx(want_shape),
			"%s vs %s" % [_shape_size(bowl_box), want_shape])
	check("its band is in the fishbowl's colour", _band_color(bowl_box).is_equal_approx(bowl.color),
			str(_band_color(bowl_box)))
	check("the plain package's shared box isn't resized", plain.box_size().is_equal_approx(plain_size)
			and _shape_size(plain).is_equal_approx(plain_shape),
			"%s, shape %s" % [plain.box_size(), _shape_size(plain)])

	# is_big().
	check("is_big is true for a packed fishbowl", bowl_box.is_big())
	check("is_big is false for a packed lamp", not lamp_box.is_big())
	check("is_big is false for a plain package", not plain.is_big())

	# No item: as before.
	check("a package with no item shows the plain box", plain.shows_box() and _band(plain).visible == false
			and (plain.get_node("Mesh/StringA") as Node3D).visible, str(plain.box_size()))
	# The scene's authored box size, as before items.
	var old_size := Vector3(0.6, 0.42, 0.48)
	check("with its old box size", plain_size.is_equal_approx(old_size), "%s vs %s" % [plain_size, old_size])
	check("and the paper colour", paper.is_equal_approx(Color(0.85, 0.68, 0.45)), str(paper))

	# Back to no item: the box looks plain again.
	bowl_box.item = null
	check("clearing the item restores the plain box", bowl_box.box_size().is_equal_approx(plain_size)
			and not _band(bowl_box).visible and _model_path(bowl_box, "Mesh/Lid") == "",
			"%s, band %s" % [bowl_box.box_size(), _band(bowl_box).visible])

	# Set before entering the tree: applied once it's ready.
	var early := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	early.item = jar
	early.packed = false
	early.position = Vector3(6, 1, 0)
	root.add_child(early)
	await wait_frames(1)
	check("an item set before _ready shows too", not early.shows_box()
			and _model_path(early, "Mesh/Item") == jar.model.resource_path, _model_path(early, "Mesh/Item"))


func _check_items(lamp: DeliveryItem, jar: DeliveryItem, bowl: DeliveryItem) -> void:
	check("the three items load", lamp != null and jar != null and bowl != null)
	if lamp == null or jar == null or bowl == null:
		return
	var ids := {lamp.id: true, jar.id: true, bowl.id: true}
	check("their ids are distinct", ids.size() == 3 and not ids.has(&""), str(ids.keys()))
	check("only the fishbowl is big", bowl.big and not lamp.big and not jar.big,
			"lamp %s, jar %s, bowl %s" % [lamp.big, jar.big, bowl.big])
	check("each has a model", lamp.model != null and jar.model != null and bowl.model != null)


## Each pair's colours, and each model's bounds, measured before it has ever been
## in the tree (as ItemPicture and the open box do).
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


func _add_package(pos: Vector3) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.position = pos
	package.lifetime = 0.0
	root.add_child(package)
	return package


func _band(package: Package) -> MeshInstance3D:
	return package.get_node("Mesh/Band") as MeshInstance3D


func _band_color(package: Package) -> Color:
	return (_band(package).get_active_material(0) as StandardMaterial3D).albedo_color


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
