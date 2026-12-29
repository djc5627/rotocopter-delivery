extends GameTest
## The post office's counter and item bins. An empty-handed elf pressing the
## button at a bin carries a new unpacked item of the bin's item, and the bin
## never runs out. Carrying an unpacked item, the button sets it down loose
## set_down_distance ahead (no throw); walking over it doesn't pick it back up,
## the button does. A box added to the counter is frozen, touching nothing and out of
## group "packages"; taking it puts it in the elf's arms and back in the group.
## With a bin and a counter box both in reach, the nearer is taken.
## return_package fills a free slot, or drops the box loose drop_offset in
## front of a full counter. Builds its own world: a floor, a counter, a lamp
## bin beside it and an elf (no camera, so it faces -Z and D walks toward +X).

const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
## The counter's middle, facing +Z (its front).
const COUNTER_AT := Vector3(0, 0, 0)
## The bin, off to the counter's left (the counter is about 4.2 m long).
const BIN_AT := Vector3(-3.2, 0, 0)

var _thrown := 0


func run() -> void:
	var lamp := load(LAMP) as DeliveryItem
	var bowl := load(FISHBOWL) as DeliveryItem
	var w := _build_world(lamp)
	await wait_frames(3)
	var counter: PackageCounter = w.counter
	var bin: ItemBin = w.bin
	var elf: Elf = w.elf
	elf.package_thrown.connect(func(_p: Package, _t: Dictionary) -> void: _thrown += 1)

	# The bin shows its item on top.
	var shown := bin.get_node("Model").get_children()
	check("the bin shows its item's model", shown.size() == 1
			and shown[0].scene_file_path == lamp.model.resource_path,
			str(shown.map(func(n: Node) -> String: return n.scene_file_path)))

	# Action at the bin: an unpacked lamp in the arms.
	elf.global_position = BIN_AT + Vector3(0, 0, 1.0)
	await wait_frames(2)
	await _press()
	var item := elf.carried_package()
	check("action at the bin carries an item", item != null and bin.taken == 1,
			"carrying %s, taken %d" % [item, bin.taken])
	check("it's the bin's item, unpacked", item != null and item.item == lamp and not item.packed
			and not item.shows_box(), "item %s, packed %s" % [item.item if item else null,
				item.packed if item else null])

	# Action with it (no table): set down loose about set_down_distance ahead, no throw.
	elf.global_position = Vector3(-4.0, 0, 6.0)
	elf.rotation.y = 0.0
	await wait_frames(2)
	var feet := elf.global_position
	await _press()
	await wait_seconds(0.3)
	var ahead := _flat(item.global_position - feet) if is_instance_valid(item) else Vector3.INF
	check("action with an unpacked item lets go of it", not elf.is_carrying(),
			"carrying %s" % elf.carried_package())
	check("it's not thrown or lobbed", _thrown == 0, "%d throws" % _thrown)
	check("it lies about set_down_distance ahead", is_instance_valid(item)
			and absf(ahead.length() - elf.set_down_distance) < 0.15 and ahead.z < 0.0,
			"%.2f m ahead (%s), want %.2f" % [ahead.length(), ahead, elf.set_down_distance])
	check("on the ground, loose", is_instance_valid(item) and item.is_in_group(&"packages")
			and not item.is_flying() and item.global_position.y < 0.5 and item.loose_time() >= 0.0,
			"y %.2f, loose %.2f" % [item.global_position.y if is_instance_valid(item) else INF,
				item.loose_time() if is_instance_valid(item) else -1.0])
	# Standing beside it for a while, the elf doesn't pick it back up.
	await wait_seconds(1.0)
	check("standing beside it, the elf doesn't pick it back up", not elf.is_carrying()
			and is_instance_valid(item) and item.loose_time() > 1.0,
			"carrying %s, loose %.2f" % [elf.is_carrying(), item.loose_time() if is_instance_valid(item) else -1.0])
	# Nor does stepping away and back onto it; the button does.
	elf.global_position = Vector3(-4.0, 0, 8.0)
	await wait_frames(3)
	elf.global_position = Vector3(item.global_position.x, 0, item.global_position.z + 0.4)
	await wait_seconds(0.5)
	check("stepping away and back onto it doesn't pick it up", not elf.is_carrying(),
			"carrying %s" % elf.carried_package())
	await _press()
	check("the button there does", elf.carried_package() == item,
			"carrying %s" % elf.carried_package())
	var held := elf._let_go()
	held.queue_free()
	await wait_frames(2)

	# The bin still offers more.
	elf.global_position = BIN_AT + Vector3(0, 0, 1.0)
	await wait_frames(2)
	await _press()
	check("the bin offers another", elf.is_carrying() and elf.carried_package() != item
			and elf.carried_package().item == lamp and bin.taken == 2, "taken %d" % bin.taken)
	held = elf._let_go()
	held.queue_free()
	elf.global_position = Vector3(0, 0, 6.0)
	await wait_frames(2)

	# A box added to the counter is shelved: frozen, touching nothing, out of "packages".
	var box := _packed_box(lamp)
	var plain_life := box.lifetime
	check("add_package takes it", counter.add_package(box))
	await wait_frames(2)
	check("the box is in slot 0", counter.packages()[0] == box and box.get_parent() == counter)
	check("counter boxes are out of group packages and touch nothing", _is_shelved(box),
			"group %s, layer %d, mask %d, frozen %s" % [box.is_in_group(&"packages"), box.collision_layer,
				box.collision_mask, box.freeze])
	check("it rests on the counter top", box.global_position.y > COUNTER_AT.y + counter.counter_height
			and absf(box.global_position.x - counter.slot_position(0).x) < 0.01,
			"at %s" % box.global_position)
	# Outlasts a plain package's lifetime on the counter.
	await wait_seconds(plain_life + 1.0)
	check("a box on the counter doesn't age away", is_instance_valid(box) and counter.packages()[0] == box,
			"package scene lifetime %.1f" % plain_life)

	# Taking it: in the elf's arms and back in the group.
	var slot0 := counter.slot_position(0)
	elf.global_position = Vector3(slot0.x, 0, COUNTER_AT.z + 0.8)
	await wait_frames(2)
	await _press()
	check("action at the counter carries its box", elf.carried_package() == box,
			"carrying %s" % elf.carried_package())
	check("the slot is free", counter.packages()[0] == null)
	check("the taken box is back in group packages", is_instance_valid(box) and box.is_in_group(&"packages"))
	held = elf._let_go()
	held.queue_free()
	await wait_frames(2)

	# The bin and a counter box both in reach: the nearer wins, either way.
	var near_box := _packed_box(lamp)
	counter.add_package(near_box)
	await wait_frames(1)
	var left_slot := near_box.global_position
	var between := Vector3((left_slot.x + BIN_AT.x) * 0.5, 0, 0.75)
	elf.global_position = between + Vector3(0.2, 0, 0)
	await wait_frames(2)
	var to_box := _flat(near_box.global_position - elf.global_position).length()
	var to_bin := _flat(bin.global_position - elf.global_position).length()
	check("bin and box both in pickup_range, the box nearer", to_box <= elf.pickup_range
			and to_bin <= elf.pickup_range and to_box < to_bin, "box %.2f m, bin %.2f m" % [to_box, to_bin])
	var taken_before := bin.taken
	await _press()
	check("with the counter box nearer, the box is taken", elf.carried_package() == near_box
			and bin.taken == taken_before, "carrying %s, bin taken %d" % [elf.carried_package(), bin.taken])
	held = elf._let_go()
	counter.add_package(held)
	await wait_frames(1)
	elf.global_position = between + Vector3(-0.2, 0, 0)
	await wait_frames(2)
	to_box = _flat(near_box.global_position - elf.global_position).length()
	to_bin = _flat(bin.global_position - elf.global_position).length()
	check("bin and box both in pickup_range, the bin nearer", to_box <= elf.pickup_range
			and to_bin <= elf.pickup_range and to_bin < to_box, "box %.2f m, bin %.2f m" % [to_box, to_bin])
	await _press()
	check("with the bin nearer, the bin's item is taken", elf.is_carrying()
			and elf.carried_package() != near_box and bin.taken == taken_before + 1
			and counter.packages().has(near_box), "carrying %s, bin taken %d" % [elf.carried_package(), bin.taken])
	held = elf._let_go()
	held.queue_free()
	elf.global_position = Vector3(0, 0, 6.0)
	await wait_frames(2)

	# return_package: into a free slot (near_box holds the first).
	var lost := _packed_box(lamp)
	(w.world as Node3D).add_child(lost)
	lost.global_position = Vector3(5, 0.3, 5)
	await wait_frames(3)
	counter.return_package(lost)
	await wait_frames(1)
	check("return_package with a free slot puts the box in it", counter.packages().has(lost)
			and lost.get_parent() == counter and _is_shelved(lost), "slots %s" % [counter.packages()])
	# Fill the rest, then one more drops loose in front (a big one, to check it's not wedged).
	while counter.has_room():
		counter.add_package(_packed_box(lamp))
	await wait_frames(1)
	var full := counter.packages().all(func(p: Package) -> bool: return p != null)
	check("the counter is full at slot_count boxes", full and counter.packages().size() == counter.slot_count,
			"%d slots" % counter.packages().size())
	var extra := _packed_box(make_big_item(FISHBOWL))
	(w.world as Node3D).add_child(extra)
	extra.global_position = Vector3(-5, 0.6, 5)
	await wait_frames(2)
	counter.return_package(extra)
	await wait_seconds(1.0)
	var front := counter.to_global(counter.drop_offset)
	var off := _flat(extra.global_position - front).length() if is_instance_valid(extra) else INF
	check("with all slots full, a returned box isn't on the counter", not counter.packages().has(extra))
	check("it lies loose about drop_offset in front", is_instance_valid(extra) and off < 0.3
			and extra.is_in_group(&"packages") and not extra.freeze and extra.global_position.y < 0.8,
			"%.2f m from %s, at %s" % [off, front, extra.global_position if is_instance_valid(extra) else Vector3.INF])
	check("still no throws", _thrown == 0, "%d" % _thrown)


func _press() -> void:
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	await after_grab()


## A packed box of [param item], not in the tree.
func _packed_box(item: DeliveryItem) -> Package:
	var box := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	box.item = item
	box.packed = true
	return box


## True for a box in its counter state: out of group packages, frozen, touching nothing.
func _is_shelved(p: Package) -> bool:
	return not p.is_in_group(&"packages") and p.collision_layer == 0 and p.collision_mask == 0 and p.freeze


## A floor, a counter at COUNTER_AT facing +Z, a bin of [param item] at
## BIN_AT and an elf in front.
func _build_world(item: DeliveryItem) -> Dictionary:
	var world := Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.position = COUNTER_AT
	world.add_child(counter)
	var bin: ItemBin = (load(BIN_SCENE) as PackedScene).instantiate()
	bin.item = item
	bin.position = BIN_AT
	world.add_child(bin)
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(0, 0, 6)
	world.add_child(elf)
	return {world = world, counter = counter, bin = bin, elf = elf}


func _key_now(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _key(code: Key, pressed: bool) -> void:
	_key_now(code, pressed)
	await wait_frames(2)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
