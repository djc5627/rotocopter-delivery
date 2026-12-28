class_name DepositZone
extends Node
## Puts the items lying in the post office, and those elves bring in, in its bins by itself.
##
## Every physics frame, a loose item lying inside its own zone (never another
## SafeZone, so not the village's or the pond's) goes in its bin, whether it was set
## down, thrown or spilled out of a broken package.
##
## So does every item in the arms of an elf standing in the zone that it gathered
## (Package.came_from GROUND). One it took out of a bin or off a slot stays there, also when
## it walks out and back in. But an elf can put a whole pile it lifted off a slot back with one
## Grab at any bin (put_back()).
##
## The bins are the active, stored ItemBins under this node's parent that aren't shut. An item
## none of them is for stays as it is, and so do packages, whatever stands on a slot
## (ItemSlots), and whatever is flying, spent or being eaten.
##
## The zone is in group "deposit_zones": what a package that breaks in one spills stays in
## it (Package.break_open). This node is in group "depositors".
##
## The bin counts it at once. A copy of the item then arcs over to the bin, only
## for show: it belongs to the bin, so it goes when the bin does.

## The post office's own rectangle.
@export var zone: SafeZone
## Seconds an item takes to arc over to its bin, for show (0: no arc).
@export_range(0.0, 2.0, 0.01) var hop_time := 0.3
## How high that arc goes, in m.
@export_range(0.0, 3.0, 0.05) var hop_height := 0.6
## Seconds between one item setting off and the next, when several go at once (a stack
## carried in).
@export_range(0.0, 1.0, 0.01) var hop_stagger := 0.06


func _ready() -> void:
	add_to_group(&"depositors")
	if zone:
		zone.add_to_group(&"deposit_zones")


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(zone):
		return
	var gone := 0
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		# A carried one stays in the group, with the loose_time it was picked up at.
		if package and package.loose_time() >= 0.0 and not package.in_arms \
				and zone.contains(package.global_position) and _deposit(package, gone * hop_stagger):
			gone += 1
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and zone.contains(elf.global_position):
			gone = _take_from(elf, false, gone)


## Everything in [param elf]'s arms goes back in the bins, each in its own, wherever it got it.
## What has no open bin stays there.
func put_back(elf: Elf) -> void:
	_take_from(elf, true, 0)


## The items in [param elf]'s arms go in their bins, the top one first: those it gathered, or
## with [param all] every one. [param gone] have set off already. Returns how many have now.
func _take_from(elf: Elf, all: bool, gone: int) -> int:
	var held := elf.carried_packages()
	held.reverse()
	for item in held:
		if item.is_item() and (all or item.came_from == Package.From.GROUND) and bin_for(item.item) \
				and _deposit(elf.give_up(item), gone * hop_stagger):
			gone += 1
	return gone


## The stored bin [param item] goes in, or null.
func bin_for(item: DeliveryItem) -> ItemBin:
	for bin in open_bins():
		if DeliveryRules.same_item(bin.item, item):
			return bin
	return null


## Every bin things go in now: stored, active and not shut.
func open_bins() -> Array[ItemBin]:
	var found: Array[ItemBin] = []
	for node in get_parent().find_children("*", "ItemBin", true, false):
		var bin := node as ItemBin
		if bin.stored and bin.active and not bin.shut:
			found.append(bin)
	return found


## Puts a loose item in its bin, setting off after [param delay] s. False, and
## nothing happens, for anything else and for one that has no bin.
func _deposit(package: Package, delay: float) -> bool:
	if not package.is_item() or package.is_queued_for_deletion() or package.is_being_eaten():
		return false
	var bin := bin_for(package.item)
	if bin == null:
		return false
	# Out of its group at once, so nothing else goes for it this frame.
	package.remove_from_group(&"packages")
	package.queue_free()
	bin.deposit()
	# From where it shows: one just spilled is still at the box.
	var from := (package.get_node(^"Mesh") as Node3D).global_position
	_hop(package.item, from, bin, delay, package.unpacked_scale)
	return true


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
