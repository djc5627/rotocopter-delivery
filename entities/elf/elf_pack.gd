class_name ElfPack
extends Node
## The work an elf does by holding Use at a pile or the bell: boxing up a pile that makes
## something, on its slot (Package.work_seal), ringing the bell that calls the next
## customers or ends the day (DayBell.work), and honking the copter's horn (CopterHorn.work).
##
## A child of the Elf (node "Pack"). Elf._handle_use calls start() with
## ElfReach.use_target() when that's one of those, and Elf._physics_process
## calls update() each frame after it, so the press frame already counts.
##
## While Use stays held, the elf stays within pickup_range (flat; CopterHorn.horn_range of the
## copter for the horn), whatever is in its arms,
## and there's still the same thing to do there (seal_job()), it adds its
## share each frame. Two elves at one thing take half as long. A wound-up elf's
## share of a pile is bigger (ElfWound.work_scale()), but not of the bell or the horn. Once it's done,
## whoever finished it, holding on does nothing: a new press is needed for the next
## job. Letting go keeps the progress, which belongs to the pile. Only the
## bell and the horn lose it.
##
## With the copter's part "Pack anywhere" (Elf.packs_anywhere) it also boxes up the loose items
## in the elf's own arms, where it stands: start_load(), which ElfLob calls once Use has been
## held long enough not to be a throw. The elf stands still, with a ring over the load, for as
## long as it takes at the stump (ItemSlots.seal_time). Then the whole armful changes at once:
## into one package if together it makes a recipe, else each item into one of its own. If any
## of them would make nothing the load shakes instead, and the hold is over. Until it's done
## nothing has changed: letting go, a hit, Grab, the day ending, or anything coming into or
## leaving the arms ends it, with the progress lost (stop_load()).

## Seconds boxing up the load takes on a board with nowhere to box up a pile.
@export_range(0.1, 10.0, 0.05) var load_seal_time := 1.0
## How high over the top of the load the ring floats, in m.
@export_range(0.0, 3.0, 0.05) var load_ring_rise := 0.3

## What this elf is working at (a Package, a DayBell or a CopterHorn), or null. It may have
## been freed since.
var _target: Node3D
## The job there that the hold was started on.
var _job := 0
## The items in the arms being boxed up, by instance id, or empty while none are.
var _load: Array[int] = []
## How far that has got, 0 to 1, and the ring that shows it (built the first time).
var _load_progress := 0.0
var _load_ring: ProgressRing


## Starts work at [param target], a pile, a DayBell or a CopterHorn. A bell that can't
## be rung only says how many customers are left, and a horn that's recharging for how long.
func start(target: Node3D) -> void:
	if target is DayBell and not (target as DayBell).can_ring():
		stop()
		(target as DayBell).say_left()
		return
	if target is CopterHorn and not (target as CopterHorn).can_honk():
		stop()
		(target as CopterHorn).say_left()
		return
	_target = target
	_job = _job_at(target)


## Stops working: a new press is needed to go on.
func stop() -> void:
	_target = null
	stop_load()


## What this elf is working at, or null.
func target() -> Node3D:
	return _target if is_instance_valid(_target) else null


## Starts boxing up everything in the arms, all loose items, or shakes it if that can't be done.
func start_load() -> void:
	stop()
	var items := _elf().carried_packages()
	if _products_of(items).is_empty():
		for item in items:
			item.shake()
		return
	_load = _ids_of(items)


## Stops that, with every item as it was.
func stop_load() -> void:
	_load.clear()
	_load_progress = 0.0
	if _load_ring:
		_load_ring.set_progress(0.0)


## Whether the elf is boxing up what's in its arms.
func is_packing_load() -> bool:
	return not _load.is_empty()


## How far that has got, 0 to 1.
func load_progress() -> float:
	return _load_progress


## The ring over the load, or null before the first time.
func load_ring() -> ProgressRing:
	return _load_ring


## One frame of work, or the end of it if it can't go on.
func update(delta: float) -> void:
	if is_packing_load():
		_update_load(delta)
		return
	var at := target()
	if at == null or not _can_go_on(at):
		stop()
		return
	var done := false
	if at is DayBell:
		done = (at as DayBell).work(delta)
	elif at is CopterHorn:
		done = (at as CopterHorn).work(delta)
	else:
		var pile := at as Package
		done = pile.work_seal(delta * _elf().wound().work_scale(), _elf().reach().slots_of(pile).seal_time)
	if done:
		stop()


func _update_load(delta: float) -> void:
	var elf := _elf()
	var items := elf.carried_packages()
	if not elf.use_held() or not elf.can_pack_load() or _ids_of(items) != _load:
		stop_load()
		return
	_load_progress += delta * elf.wound().work_scale() / maxf(_load_time(), 0.001)
	if _load_progress < 1.0:
		_show_load_ring()
		return
	stop_load()
	_box_up(_products_of(items))


## The arms now hold a package of each of [param products], the first at the bottom, instead of
## the items.
func _box_up(products: Array[DeliveryItem]) -> void:
	var boxes: Array[Package] = []
	for product in products:
		var box := (load(Gathered.PACKAGE_SCENE) as PackedScene).instantiate() as Package
		# Never ages away, like one from the stump.
		box.lifetime = 0.0
		# It's packed already, so this seals it (fragile in a fragile week).
		box.item = product
		boxes.append(box)
	_elf().swap_load(boxes)
	for i in boxes.size():
		# Three of one thing have its name over them once.
		boxes[i].show_sealed(products.rfind(products[i]) == i)


## What [param items] are boxed up into: the one thing they make together, or what each makes
## by itself. Empty if any of them makes nothing.
static func _products_of(items: Array[Package]) -> Array[DeliveryItem]:
	var contents: Array[DeliveryItem] = []
	for each in items:
		contents.append(each.item)
	var together := RecipeBook.product_of(contents)
	if together:
		return [together]
	var products: Array[DeliveryItem] = []
	for item in contents:
		var alone := RecipeBook.product_of([item])
		if alone == null:
			return []
		products.append(alone)
	return products


static func _ids_of(items: Array[Package]) -> Array[int]:
	var ids: Array[int] = []
	for item in items:
		ids.append(item.get_instance_id())
	return ids


## Seconds it takes: what it does where this board has piles boxed up.
func _load_time() -> float:
	for node in get_tree().get_nodes_in_group(&"item_slots"):
		var slots := node as ItemSlots
		if slots and slots.packs():
			return slots.seal_time
	return load_seal_time


## Over the middle of the load, clear of its highest pile.
func _show_load_ring() -> void:
	if _load_ring == null:
		_load_ring = ProgressRing.new()
		_load_ring.name = "LoadRing"
		add_child(_load_ring)
	var tops := _elf().tops_of_load()
	var middle := Vector3.ZERO
	var top := -INF
	for each in tops:
		middle += each.global_position / tops.size()
		top = maxf(top, each.global_position.y + each.held_bounds().end.y)
	_load_ring.set_progress(_load_progress, _elf())
	_load_ring.global_position = Vector3(middle.x, top + load_ring_rise, middle.z)


func _can_go_on(at: Node3D) -> bool:
	var elf := _elf()
	if at is CopterHorn:
		var horn := at as CopterHorn
		return elf.use_held() and _job_at(at) == _job and horn.distance_to(elf.global_position) <= horn.horn_range
	var offset := at.global_position - elf.global_position
	return elf.use_held() and _job_at(at) == _job \
			and Vector2(offset.x, offset.z).length() <= elf.pickup_range \
			and not (at is Package and elf.reach().slots_of(at as Package) == null)


static func _job_at(at: Node3D) -> int:
	if at is DayBell:
		# Out of use, or no longer for what the hold was started on: another job.
		return int((at as DayBell).job())
	if at is CopterHorn:
		return int((at as CopterHorn).can_honk())
	return (at as Package).seal_job()


func _elf() -> Elf:
	return get_parent() as Elf
