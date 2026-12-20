class_name ElfBag
extends Node
## The elf's bag: gathered items (DeliveryItems, one slot each), up to the
## Elf's bag_size. An elf walking over a loose gathered package (Package.gathered)
## puts its item in here, whether its hands are full or not; with no free slot
## the package stays on the ground. Nothing empties it but a deposit or the day
## ending (Day clears it at day_started); a box knocked out of the elf's arms
## leaves it alone, and beetles ignore it.
##
## A child of the Elf (node "Bag"). Its icon row (the "Icons" child, a Node3D
## with no Node3D parent, so it's placed in world space) floats icon_height over
## the elf with bag_size slots icon_spacing apart, turned to the camera's yaw so
## the row reads left to right on screen. A full slot shows a copy of its item's
## model at icon_scale, an empty one a faint disc. The row hides while the bag
## is empty.

## The bag's contents changed (added to or cleared): [param items] is a copy.
signal bag_changed(items: Array[DeliveryItem])

## Height of the icon row over the elf's origin, in m.
@export_range(0.0, 5.0, 0.05) var icon_height := 2.3
## Distance between slot centres along the row, in m.
@export_range(0.05, 2.0, 0.01) var icon_spacing := 0.35
## Scale of an item model's copy in a full slot.
@export_range(0.05, 2.0, 0.01) var icon_scale := 0.4
## Radius of the disc an empty slot shows, in m.
@export_range(0.01, 0.5, 0.01) var empty_disc_radius := 0.1
## Colour of the empty-slot disc (keep it faint).
@export var empty_disc_color := Color(1, 1, 1, 0.3)

var _items: Array[DeliveryItem] = []

@onready var _icons: Node3D = $Icons


func _ready() -> void:
	_refresh_icons()


## After the Elf has moved this frame (children process after their parent).
func _physics_process(_delta: float) -> void:
	if _icons.visible:
		_place_icons()


## The bag's size: the Elf's bag_size.
func size() -> int:
	var elf := _elf()
	return elf.bag_size if elf else 0


## True while there's a free slot.
func has_room() -> bool:
	return _items.size() < size()


## A copy of what's in the bag, in the order it went in.
func items() -> Array[DeliveryItem]:
	return _items.duplicate()


## Puts [param item] in the next free slot. False, and nothing happens, when
## it's null or the bag is full.
func add(item: DeliveryItem) -> bool:
	if item == null or not has_room():
		return false
	_items.append(item)
	_changed()
	return true


## Empties the bag.
func clear() -> void:
	if _items.is_empty():
		return
	_items.clear()
	_changed()


func _changed() -> void:
	_refresh_icons()
	bag_changed.emit(items())


## Rebuilds the slots to match the contents: bag_size slots, each a disc or a
## copy of its item's model (named "Item", its scene_file_path that model's).
func _refresh_icons() -> void:
	if _icons == null:
		return
	for child in _icons.get_children():
		_icons.remove_child(child)
		child.queue_free()
	var count := size()
	for i in count:
		var slot := Node3D.new()
		slot.name = "Slot%d" % i
		slot.position = Vector3.RIGHT * (i - (count - 1) * 0.5) * icon_spacing
		_icons.add_child(slot)
		var item: DeliveryItem = _items[i] if i < _items.size() else null
		if item and item.model:
			var copy := item.model.instantiate() as Node3D
			copy.name = "Item"
			copy.scale = Vector3.ONE * icon_scale
			slot.add_child(copy)
		else:
			slot.add_child(_make_disc())
	_icons.visible = not _items.is_empty()
	if _icons.visible:
		_place_icons()


## Puts the row over the elf, turned to the camera's yaw (no turn without a
## camera).
func _place_icons() -> void:
	var elf := _elf()
	if elf == null:
		return
	var basis := Basis.IDENTITY
	var camera := elf.get_viewport().get_camera_3d() if elf.is_inside_tree() else null
	if camera:
		var back := camera.global_basis.z
		if Vector2(back.x, back.z).length_squared() > 0.0001:
			basis = Basis(Vector3.UP, atan2(back.x, back.z))
	_icons.global_transform = Transform3D(basis, elf.global_position + Vector3.UP * icon_height)


## A faint upright disc facing the row's front (+Z), unshaded and shadowless.
func _make_disc() -> MeshInstance3D:
	var disc := MeshInstance3D.new()
	disc.name = "Disc"
	var mesh := CylinderMesh.new()
	mesh.top_radius = empty_disc_radius
	mesh.bottom_radius = empty_disc_radius
	mesh.height = 0.01
	mesh.radial_segments = 16
	mesh.rings = 1
	disc.mesh = mesh
	disc.rotation.x = PI * 0.5
	disc.position.y = empty_disc_radius
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = empty_disc_color
	disc.material_override = material
	return disc


func _elf() -> Elf:
	return get_parent() as Elf
