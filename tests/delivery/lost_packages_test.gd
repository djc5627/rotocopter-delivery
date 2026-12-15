extends GameTest
## Lost packages: a loose package resting more than max_height above the
## ground (on a 2 m block) or outside board_area for return_delay seconds
## vanishes, and its order goes back on the shelf if its customer is still
## waiting (into the queue when the shelf is full). One on the ground, or in
## an elf's arms, stays. One whose home has no waiting customer just vanishes.
## Builds its own worlds at the origin (LostPackages works in global
## coordinates), one at a time: a floor, a row of GreyboxHomes behind the
## board, a spawner (two waiting, patience off), a shelf, a 2 m block, an elf
## (off the board while it carries) and a LostPackages wired to the shelf.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const SHELF_SCENE := "res://entities/package_shelf/package_shelf.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 4
const SEED := 1234
const SHELF_AT := Vector3(0, 0, 5)
## The block's centre on the ground; it is BLOCK_SIZE on each side.
const BLOCK_AT := Vector3(5, 0, 0)
const BLOCK_SIZE := 2.0

var returned: Array = []


func run() -> void:
	var a := _build_world(-1)
	await wait_frames(3)
	var shelf: PackageShelf = a.shelf
	var lost: LostPackages = a.lost
	var elf: Elf = a.elf
	var world: Node3D = a.world
	lost.package_returned.connect(func(p: Package) -> void: returned.append(p))
	var waiting := _waiting_homes(a.homes)
	check("two customers waiting, both orders on the shelf", waiting.size() == 2
			and _on_shelf(shelf).size() == 2 and shelf.queued_count() == 0,
			"%d waiting, %d on the shelf, %d queued" % [waiting.size(), _on_shelf(shelf).size(),
				shelf.queued_count()])
	if waiting.size() < 2:
		return
	var home: GreyboxHome = waiting[0]
	var free_home: GreyboxHome = null
	for h: GreyboxHome in a.homes:
		if not is_instance_valid(h.customer):
			free_home = h
	check("a home has no customer", free_home != null)
	if free_home == null:
		return

	# On the block: one for a waiting customer (taken off the shelf), one for
	# a home with no customer. Outside the board, on the ground, and in arms.
	var mine := _take_for(shelf, home)
	check("the waiting home's package came off the shelf", mine != null
			and _count_for(shelf, home) == 0, "%d for it on the shelf" % _count_for(shelf, home))
	if mine == null:
		return
	_place(mine, world, BLOCK_AT + Vector3(-0.5, BLOCK_SIZE + 0.3, 0))
	var orphan := _new_package(world, free_home)
	_place(orphan, world, BLOCK_AT + Vector3(0.5, BLOCK_SIZE + 0.3, 0))
	var outside := _new_package(world, null)
	_place(outside, world, Vector3(lost.board_area.end.x + 2.0, 0.3, 0))
	var grounded := _new_package(world, null)
	_place(grounded, world, Vector3(-3, 0.3, 0))
	# The elf stands off the board, so only being in its arms keeps it.
	elf.global_position = Vector3(lost.board_area.end.x + 6.0, 0, 6)
	var carried := _new_package(world, null)
	elf._pick_up(carried)
	var on_shelf_before := _on_shelf(shelf).size()

	await wait_seconds(lost.return_delay - 0.2)
	check("on the block, it rests above max_height", mine.global_position.y > lost.max_height
			and orphan.global_position.y > lost.max_height,
			"at %.2f m and %.2f m" % [mine.global_position.y, orphan.global_position.y])
	check("the package outside the board is outside board_area", outside.global_position.x
			> lost.board_area.end.x, "x %.2f" % outside.global_position.x)
	check("the carried package is outside board_area", elf.carried_package() == carried
			and lost.is_out_of_reach(carried.global_position), "at %s" % carried.global_position)
	check("just before return_delay, the lost packages are still there", _live(mine)
			and _live(orphan) and _live(outside) and returned.is_empty(),
			"%d returned" % returned.size())

	await wait_seconds(0.5)
	check("after return_delay, the package on the block is gone", not _live(mine))
	check("package_returned was sent for each lost package", returned.size() == 3
			and returned.has(mine) and returned.has(orphan) and returned.has(outside),
			"%d returned" % returned.size())
	check("the shelf has a package for the same home again", _count_for(shelf, home) == 1,
			"%d for it" % _count_for(shelf, home))
	check("the package outside the board is gone", not _live(outside))
	check("one whose home has no waiting customer is gone", not _live(orphan))
	check("and nothing was re-queued for it", _count_for(shelf, free_home) == 0
			and shelf.queued_count() == 0 and _on_shelf(shelf).size() == on_shelf_before + 1,
			"%d for it, %d queued, %d on the shelf (was %d)" % [_count_for(shelf, free_home),
				shelf.queued_count(), _on_shelf(shelf).size(), on_shelf_before])
	check("a package resting on the ground stays", _live(grounded)
			and grounded.global_position.y < lost.max_height,
			"at %s" % (grounded.global_position if is_instance_valid(grounded) else Vector3.INF))
	check("a package in an elf's arms stays", _live(carried) and elf.carried_package() == carried)

	world.queue_free()
	await wait_frames(3)

	# One slot, two customers: one order on the shelf, one queued. Taking the
	# shelf's frees the slot for the queued one, so the shelf is full again
	# when the taken one comes back: its order is queued.
	var b := _build_world(1)
	await wait_frames(3)
	var small: PackageShelf = b.shelf
	var small_lost: LostPackages = b.lost
	check("a one-slot shelf: one on it, one queued", _on_shelf(small).size() == 1
			and small.queued_count() == 1,
			"%d on the shelf, %d queued" % [_on_shelf(small).size(), small.queued_count()])
	var first := small.packages()[0]
	var first_home := first.address if first else null
	var taken := small.take(first)
	check("taking it fills the slot from the queue", taken != null and small.packages()[0] != null
			and small.packages()[0] != taken and small.queued_count() == 0,
			"%d queued" % small.queued_count())
	if taken == null:
		return
	_place(taken, b.world, BLOCK_AT + Vector3(0, BLOCK_SIZE + 0.3, 0))
	await wait_seconds(small_lost.return_delay + 0.3)
	check("with the shelf full, the returned order goes into the queue", not _live(taken)
			and small.queued_count() == 1, "%d queued" % small.queued_count())
	# Taking the shelf's package again puts the returned order on the slot.
	var second := small.take(small.packages()[0])
	check("the queued order is for the lost package's home", second != null
			and small.packages()[0] != null and small.packages()[0].address == first_home,
			"slot 0 for %s, want %s" % [small.packages()[0].address.name if small.packages()[0] else "none",
				first_home.name if first_home else "none"])


## True while [param p] exists and is still a loose package (not vanishing).
func _live(p: Package) -> bool:
	return is_instance_valid(p) and p.is_in_group(&"packages")


## Takes [param home]'s package off [param shelf], or null.
func _take_for(shelf: PackageShelf, home: GreyboxHome) -> Package:
	for p in shelf.packages():
		if p and p.address == home:
			return shelf.take(p)
	return null


func _count_for(shelf: PackageShelf, home: GreyboxHome) -> int:
	return _on_shelf(shelf).filter(func(p: Package) -> bool: return p.address == home).size()


func _on_shelf(shelf: PackageShelf) -> Array:
	return shelf.packages().filter(func(p: Package) -> bool: return p != null)


func _waiting_homes(homes: Array) -> Array:
	return homes.filter(func(h: GreyboxHome) -> bool:
		return is_instance_valid(h.customer) and h.customer.wants_package())


func _new_package(world: Node3D, address: GreyboxHome) -> Package:
	var p := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	p.lifetime = 0.0
	p.address = address
	world.add_child(p)
	return p


## Puts [param p] loose at [param at] in [param world], falling and ageing.
func _place(p: Package, world: Node3D, at: Vector3) -> void:
	p.lifetime = 0.0
	if p.get_parent() != world:
		p.reparent(world)
	p.global_position = at
	p.release()


## A world at the origin: a floor, HOME_COUNT homes in a row behind the board,
## a spawner (two waiting, patience off), a shelf at SHELF_AT wired to it
## ([param slots] slots, or its default), a 2 m block at BLOCK_AT, an elf and
## a LostPackages wired to the shelf.
func _build_world(slots: int) -> Dictionary:
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(_box(Vector3(100, 1, 80), Vector3.DOWN * 0.5))
	world.add_child(_box(Vector3.ONE * BLOCK_SIZE, BLOCK_AT + Vector3.UP * BLOCK_SIZE * 0.5))
	var homes: Array = []
	for i in HOME_COUNT:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 15.0, 0, -25)
		world.add_child(home)
		homes.append(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.waiting_count = 2
	spawner.patience_enabled = false
	world.add_child(spawner)
	var shelf: PackageShelf = (load(SHELF_SCENE) as PackedScene).instantiate()
	if slots > 0:
		shelf.slot_count = slots
	shelf.spawner = spawner
	shelf.position = SHELF_AT
	world.add_child(shelf)
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(-8, 0, 6)
	world.add_child(elf)
	var lost := LostPackages.new()
	lost.shelf = shelf
	world.add_child(lost)
	return {world = world, homes = homes, spawner = spawner, shelf = shelf, elf = elf, lost = lost}


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body
