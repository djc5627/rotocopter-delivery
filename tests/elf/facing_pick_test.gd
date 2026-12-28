extends GameTest
## The action picks by facing. With an item bin right behind the elf (nearer)
## and another in front of it (farther), both in pickup_range, the target
## marker shows over the one in front and a press takes from it. With only the
## one behind in reach, it's still taken (the fallback), and the marker shows
## over it. Carrying an item, the bin in front is still marked, for one more. Builds its own world: a
## floor, two bins and an elf (no camera, so it faces -Z).

const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const ELF_AT := Vector3(0, 0, 0)


func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(_floor())
	var lamp := load(LAMP) as DeliveryItem
	var jar := load(SPORE_JAR) as DeliveryItem
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = ELF_AT
	world.add_child(elf)
	var reach := elf.pickup_range
	# Behind (+Z) and nearer; in front (-Z) and farther, both in reach.
	var behind := _bin(world, lamp, ELF_AT + Vector3(0, 0, reach * 0.5))
	var ahead := _bin(world, jar, ELF_AT + Vector3(0, 0, -reach * 0.9))
	await wait_frames(3)
	elf.global_position = ELF_AT
	elf.rotation.y = 0.0
	await wait_frames(2)

	check("the marker shows over the bin in front, not the nearer one behind",
			elf.shown_grab_target() == ahead,
			"marker over %s" % elf.shown_grab_target())
	await _press()
	var carried := elf.carried_package()
	check("a press takes from the bin in front", carried != null and carried.item == jar,
			"carrying %s" % (carried.item.resource_path if carried and carried.item else "nothing"))
	check("carrying an item, it still shows over the bin in front, for one more",
			elf.shown_grab_target() == ahead, "marker over %s" % elf.shown_grab_target())

	# Set it down to the side (facing +X), clear it away, and take the front
	# bin away: only the one behind is in reach.
	elf.rotation.y = -PI * 0.5
	await wait_frames(1)
	await _press()
	if is_instance_valid(carried):
		carried.get_parent().remove_child(carried)
		carried.queue_free()
	world.remove_child(ahead)
	ahead.queue_free()
	await wait_frames(3)
	elf.global_position = ELF_AT
	elf.rotation.y = 0.0
	await wait_frames(2)
	check("with only the bin behind in reach, the marker falls back to it",
			elf.shown_grab_target() == behind, "marker over %s" % elf.shown_grab_target())
	if elf.is_carrying():
		check("setup: the elf let go of the first item", false)
		world.queue_free()
		return
	await _press()
	carried = elf.carried_package()
	check("a press then takes from the bin behind", carried != null and carried.item == lamp,
			"carrying %s" % (carried.item.resource_path if carried and carried.item else "nothing"))
	world.queue_free()


func _bin(world: Node3D, item: DeliveryItem, at: Vector3) -> ItemBin:
	var bin: ItemBin = (load(BIN_SCENE) as PackedScene).instantiate()
	bin.item = item
	bin.position = at
	world.add_child(bin)
	return bin


func _floor() -> StaticBody3D:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	return floor


func _press() -> void:
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
