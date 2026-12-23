class_name DepositZone
extends Node
## Puts what elves bring into the post office in its bins by itself.
##
## Every physics frame, inside its own zone (never another SafeZone, so not the
## village's or the pond's):
## - an open box with items in it, in an elf's arms or lying loose, is emptied
##   into the bin of its kind, and stays where it is;
## - a loose item in an elf's arms goes in its bin, unless the elf took it from
##   a bin or the packing table (Elf.carries_from_stock());
## - a loose item lying there goes in its bin, so setting one down puts it back.
##
## The bins are the active, stored ItemBins under this node's parent. Anything
## none of them is for stays as it is, and so do packages, whatever stands on a
## counter or table, and whatever is flying, spent or being eaten.
##
## The bin counts it at once. A copy of each item then arcs over to the bin, only
## for show: it belongs to the bin, so it goes when the bin does.

## The post office's own rectangle.
@export var zone: SafeZone
## Seconds an item takes to arc over to its bin, for show (0: no arc).
@export_range(0.0, 2.0, 0.01) var hop_time := 0.3
## How high that arc goes, in m.
@export_range(0.0, 3.0, 0.05) var hop_height := 0.6
## Seconds between one item leaving a box and the next.
@export_range(0.0, 1.0, 0.01) var hop_stagger := 0.06


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(zone):
		return
	var in_arms: Array[Package] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf == null or not elf.is_carrying():
			continue
		# It stays in group "packages", with the loose_time it was picked up at.
		in_arms.append(elf.carried_package())
		if zone.contains(elf.global_position):
			_deposit(elf.carried_package(), elf)
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and package.loose_time() >= 0.0 and not in_arms.has(package) \
				and zone.contains(package.global_position):
			_deposit(package)


## The stored bin [param item] goes in, or null.
func bin_for(item: DeliveryItem) -> ItemBin:
	for node in get_parent().find_children("*", "ItemBin", true, false):
		var bin := node as ItemBin
		if bin.stored and bin.active and DeliveryRules.same_item(bin.item, item):
			return bin
	return null


## Puts each thing in an open box, or a loose item, in its own bin. What has no
## bin stays where it is. [param elf] is who
## holds it, or null when it's lying on the ground.
func _deposit(package: Package, elf: Elf = null) -> void:
	if package.is_queued_for_deletion() or package.is_being_eaten():
		return
	var box := package.is_open_box() and package.count > 0
	if not box and not (package.is_item() and (elf == null or not elf.carries_from_stock())):
		return
	var items := package.contents()
	if not box:
		items.append(package.item)
	var going := items.filter(func(item: DeliveryItem) -> bool: return bin_for(item) != null)
	if going.is_empty():
		return
	var from := package.global_position
	if box:
		package.empty_out()
		for item in items:
			if not going.has(item):
				package.take_in(item)
	else:
		if elf:
			elf._let_go()
		# Out of its group at once, so nothing else goes for it this frame.
		package.remove_from_group(&"packages")
		package.queue_free()
	for i in going.size():
		var bin := bin_for(going[i])
		bin.deposit()
		_hop(going[i], from, bin, i * hop_stagger, package.unpacked_scale)


## Shows a copy of [param item], [param size] times its model's own size, arcing
## from [param from] (world) to [param bin] after [param delay] s.
func _hop(item: DeliveryItem, from: Vector3, bin: ItemBin, delay: float, size: float) -> void:
	# As it lands, even with no arc to see.
	bin.create_tween().tween_callback(Sfx.play.bind(&"item_moved")).set_delay(delay + hop_time)
	if hop_time <= 0.0 or item.model == null:
		return
	var copy := item.model.instantiate() as Node3D
	copy.name = "Depositing"
	copy.top_level = true
	bin.add_child(copy, true)
	copy.scale = Vector3.ONE * size
	copy.global_position = from
	var to := bin.top_position()
	var height := hop_height
	var hop := func(share: float) -> void:
		copy.global_position = from.lerp(to, share) + Vector3.UP * height * sin(share * PI)
	# The copy's own tween: it ends with the copy.
	var tween := copy.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_method(hop, 0.0, 1.0, hop_time)
	tween.tween_callback(copy.queue_free)
