extends GameTest
## Item bins with a holder (crate, basket, barrel, rack) and its sign. Every
## holder with every item: one model per item in stock up to its number of
## places, all within its footprint, a rim in the item's colour, and a top and a
## harvest ring clear of what's in it. The sign's number follows the stock, is
## faded at 0 and hidden on a bottomless bin. Changing the item or the holder
## keeps the stock, and a bin without a holder is the plain crate.

const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const HOLDERS := ["crate", "basket", "barrel", "rack"]
const ITEMS := ["lamp", "spore_jar", "fishbowl", "log"]
## How far a model may stick out past its holder, in m.
const OVERHANG := 0.1

var world: Node3D


func run() -> void:
	world = make_world()
	for holder: String in HOLDERS:
		for item: String in ITEMS:
			await _holds(holder, item)
	await _sign()
	await _changes()
	await _no_holder()


## deposit(3) shows 3, take() leaves 2, and more than fits shows it full.
func _holds(holder: String, item: String) -> void:
	var label := "%s of %s" % [holder, item]
	var bin := _bin(holder, item)
	await wait_frames(2)
	var places := _holder(bin).find_children("*", "Marker3D", true, false).size()
	check("%s: empty, it shows none" % label, _shown(bin).is_empty(), "%d shown" % _shown(bin).size())
	bin.deposit(3)
	check("%s: deposit(3) shows 3" % label, _shown(bin).size() == 3, "%d shown" % _shown(bin).size())
	bin.take().free()
	check("%s: a take leaves 2" % label, _shown(bin).size() == 2, "%d shown" % _shown(bin).size())
	bin.deposit(18)
	check("%s: 20 fill its places" % label, bin.stock() == 20 and places >= 6 and _shown(bin).size() == places,
			"stock %d, %d shown, %d places" % [bin.stock(), _shown(bin).size(), places])

	var footprint := _holder(bin).bounds().grow(OVERHANG)
	var out := 0.0
	var highest := 0.0
	for point in _points(bin):
		out = maxf(out, maxf(maxf(footprint.position.x - point.x, point.x - footprint.end.x),
				maxf(footprint.position.z - point.z, point.z - footprint.end.z)))
		highest = maxf(highest, point.y)
	check("%s: the models are within its footprint" % label, highest > 0.0 and out <= 0.0,
			"%.2f m past %s" % [out, footprint])
	var top := bin.to_local(bin.top_position()).y
	check("%s: things go in at the top of the pile" % label,
			top >= highest - 0.01 and top >= _holder(bin).bounds().end.y, "%.2f m, pile %.2f m" % [top, highest])
	var ring := bin.harvest_ring()
	check("%s: the harvest ring is over the pile" % label, ring.height > highest,
			"ring %.2f m, pile %.2f m" % [ring.height, highest])

	# The joined mesh, which is what's drawn, not the parts' own colours.
	var color := bin.item.color
	var painted := false
	var joined := _holder(bin).get_node(NodePath(ToyJoin.JOINED)) as MeshInstance3D
	for each: Color in joined.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		painted = painted or Vector3(each.r - color.r, each.g - color.g, each.b - color.b).length() < 0.02
	check("%s: the rim is the item's colour" % label, painted, str(color))
	bin.free()


func _sign() -> void:
	var bin := _bin("crate", "lamp")
	await wait_frames(2)
	var number := _sign_of(bin).number()
	check("the plain crate and its count are hidden",
			not (bin.get_node("Crate") as Node3D).visible and not (bin.get_node("Count") as Node3D).visible)
	check("the bin shows no copy on top", bin.get_node("Model").get_child_count() == 0)
	check("the sign reads 0, faded", number.is_visible_in_tree() and number.text == "0" and number.modulate.a < 0.9
			and number.outline_modulate.a < 0.9, "'%s' %s" % [number.text, number.modulate])
	bin.deposit(9)
	check("it reads 9, solid", number.text == "9" and is_equal_approx(number.modulate.a, 1.0),
			"'%s' %s" % [number.text, number.modulate])
	bin.deposit(90)
	# The label's size catches up at the end of the frame.
	await wait_frames(2)
	var width := number.get_aabb().size.x
	check("99 still fits", number.text == "99" and width > 0.1 and width <= _sign_of(bin).number_room + 0.06,
			"'%s' %.2f m across" % [number.text, width])
	bin.take().free()
	check("a take lowers it", number.text == "98", "'%s'" % number.text)
	check("the sticker is the item's", (_sign_of(bin).sticker().material_override as StandardMaterial3D).albedo_texture
			== ItemPicture.sticker_for(bin.item.model))

	# The ring's far edge is over the sign, which leans back.
	var ring := bin.harvest_ring()
	var board := _sign_of(bin).get_node("Board") as Node3D
	var edge := bin.global_position + Vector3(0.0, ring.height, -ring.radius * 1.1)
	var over := (board.global_transform.affine_inverse() * edge).z
	check("the harvest ring is in front of the sign", over > _sign_of(bin).sticker_at.z, "%.2f m" % over)

	var outlined: Array[MeshInstance3D] = []
	var outline := ElfOutline.new()
	outline._collect(bin, outlined)
	outline.free()
	check("the holder and sign are outlined, the sticker isn't",
			outlined.has(_holder(bin).get_node(NodePath(ToyJoin.JOINED)))
			and outlined.has(_sign_of(bin).get_node(NodePath(ToyJoin.JOINED)))
			and not outlined.has(_sign_of(bin).sticker()), "%d meshes" % outlined.size())
	bin.free()

	bin = _bin("crate", "lamp", false)
	await wait_frames(2)
	check("a bottomless bin's sign has no number", not _sign_of(bin).number().visible)
	check("a bottomless bin is full", _shown(bin).size() == _holder(bin).models().size() and not _shown(bin).is_empty(),
			"%d shown" % _shown(bin).size())
	bin.max_stock = 3
	check("one that holds 3 says so", _sign_of(bin).number().visible and _sign_of(bin).number().text == "3"
			and _shown(bin).size() == 3, "'%s', %d shown" % [_sign_of(bin).number().text, _shown(bin).size()])
	bin.free()


## The item and the holder can change while it's in use.
func _changes() -> void:
	var bin := _bin("crate", "lamp")
	await wait_frames(2)
	bin.deposit(4)
	bin.item = _item("fishbowl")
	bin.holder = _scene("rack")
	await wait_frames(2)
	check("changed, there's one holder and one sign", bin.find_children("*", "ItemHolder", true, false).size() == 1
			and bin.find_children("*", "BinSign", true, false).size() == 1)
	check("it still shows its 4", _shown(bin).size() == 4 and _sign_of(bin).number().text == "4",
			"%d shown, '%s'" % [_shown(bin).size(), _sign_of(bin).number().text])
	check("they're the new item", _shown(bin).all(func(model: Node3D) -> bool:
			return model.scene_file_path == bin.item.model.resource_path))
	bin.holder = null
	await wait_frames(2)
	check("with the holder gone, the crate, copy and count are back", _is_plain(bin)
			and (bin.get_node("Count") as Label3D).visible and (bin.get_node("Count") as Label3D).text == "4")
	bin.free()


func _no_holder() -> void:
	var bin := _bin("", "lamp")
	await wait_frames(2)
	check("with no holder it's the plain crate with a copy on top", _is_plain(bin))
	check("things go in where the copy is",
			bin.top_position().is_equal_approx((bin.get_node("Model") as Node3D).global_position))
	check("its harvest ring is where it's set", is_equal_approx(bin.harvest_ring().height, bin.harvest_ring_height),
			"%.2f m" % bin.harvest_ring().height)
	bin.free()


func _is_plain(bin: ItemBin) -> bool:
	return bin.find_children("*", "ItemHolder", true, false).is_empty() \
			and bin.find_children("*", "BinSign", true, false).is_empty() \
			and (bin.get_node("Crate") as Node3D).is_visible_in_tree() \
			and (bin.get_node("Model") as Node3D).is_visible_in_tree() \
			and bin.get_node("Model").get_child_count() == 1


func _bin(holder: String, item: String, stored := true) -> ItemBin:
	var bin := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	bin.item = _item(item)
	bin.stored = stored
	if not holder.is_empty():
		bin.holder = _scene(holder)
	world.add_child(bin)
	return bin


func _item(id: String) -> DeliveryItem:
	return load("res://data/items/%s.tres" % id) as DeliveryItem


func _scene(holder: String) -> PackedScene:
	return load("res://entities/post_office/holders/%s.tscn" % holder) as PackedScene


func _holder(bin: ItemBin) -> ItemHolder:
	return bin.find_children("*", "ItemHolder", true, false)[0] as ItemHolder


func _sign_of(bin: ItemBin) -> BinSign:
	return bin.find_children("*", "BinSign", true, false)[0] as BinSign


func _shown(bin: ItemBin) -> Array[Node3D]:
	return _holder(bin).models().filter(func(model: Node3D) -> bool: return model.is_visible_in_tree())


## Every point of the models shown, in the bin's space.
func _points(bin: ItemBin) -> PackedVector3Array:
	var points := PackedVector3Array()
	for model in _shown(bin):
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh:
				points.append_array(bin.global_transform.affine_inverse() * mesh.global_transform
						* (mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	return points
