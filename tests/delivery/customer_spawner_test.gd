extends GameTest
## CustomerSpawner: starts with waiting_count customers on distinct free
## doorsteps, facing out, never at the post office, and fills each home's
## customer slot. Serving one clears its slot, mends its windows, and a new
## customer comes out after respawn_delay (not before) at another free home.
## One that's gone (freed) is replaced too. The same spawn_seed picks the
## same homes; another seed picks others. Builds its own worlds: a floor and
## a row of GreyboxHomes facing +Z, the third in group "post_office", with a
## spawner added after them.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 6
const POST_OFFICE := 2
const SEED := 1234
const OTHER_SEED := 777


func run() -> void:
	var a := _build_world(Vector3.ZERO, SEED)
	await wait_frames(3)
	var spawner: CustomerSpawner = a.spawner
	var homes: Array = a.homes
	var post_office: GreyboxHome = homes[POST_OFFICE]

	var waiting := _waiting(homes)
	check("starts with waiting_count customers", waiting.size() == spawner.waiting_count,
			"%d of %d" % [waiting.size(), spawner.waiting_count])
	check("never at the post office", post_office.customer == null)
	check("the post office isn't one of its homes", not spawner.get_homes().has(post_office)
			and spawner.get_homes().size() == HOME_COUNT - 1, "%d homes" % spawner.get_homes().size())
	var distinct := {}
	for home: GreyboxHome in waiting:
		distinct[home.customer] = true
	check("each on its own home", distinct.size() == waiting.size())
	for home: GreyboxHome in waiting:
		var c := home.customer
		var doorstep := home.get_doorstep().global_position
		var out := home.global_basis.z.normalized()
		var facing := -c.global_basis.z
		check("%s: a customer standing still" % home.name, c.is_customer and c.wants_package()
				and c.routine == Character.Routine.STAND)
		# The body settles about 0.1 m out from the marker, clear of the front wall.
		check("%s: on the doorstep" % home.name, _flat(c.global_position - doorstep).length() < 0.15,
				"%.2f m off" % _flat(c.global_position - doorstep).length())
		check("%s: facing out" % home.name, facing.dot(out) > 0.95, "dot %.2f" % facing.dot(out))
	await wait_seconds(1.0)
	check("they stay on the doorstep", waiting.all(func(h: GreyboxHome) -> bool:
			return _flat(h.customer.global_position - h.get_doorstep().global_position).length() < 0.15))

	# Serving one: slot cleared, windows mended, replaced after respawn_delay.
	var served_home: GreyboxHome = waiting[0]
	var served := served_home.customer
	served_home.break_window(0)
	check("a window is broken before serving", served_home.is_window_broken(0))
	served.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())
	await wait_frames(2)
	check("serving clears the home's customer slot", served_home.customer == null)
	check("serving mends the home's windows", not served_home.is_window_broken(0))
	await wait_seconds(spawner.respawn_delay - 0.25)
	var before := _waiting(homes)
	check("no new customer before respawn_delay", before.size() == spawner.waiting_count - 1,
			"%d waiting" % before.size())
	await wait_seconds(0.5)
	var after := _waiting(homes)
	check("a new customer after respawn_delay", after.size() == spawner.waiting_count,
			"%d waiting" % after.size())
	var fresh: Array = after.filter(func(h: GreyboxHome) -> bool: return not before.has(h))
	check("the new one is at another free home", fresh.size() == 1 and fresh[0] != served_home
			and fresh[0] != post_office, str(fresh.map(func(h: Node) -> String: return h.name)))
	check("its slot is set", fresh.size() == 1 and is_instance_valid(fresh[0].customer)
			and fresh[0].customer.wants_package())

	# One that's gone is replaced too.
	var gone_home: GreyboxHome = after[0]
	gone_home.customer.queue_free()
	await wait_frames(2)
	check("a gone customer clears the slot", gone_home.customer == null)
	await wait_seconds(spawner.respawn_delay + 0.25)
	check("a gone customer is replaced", _waiting(homes).size() == spawner.waiting_count,
			"%d waiting" % _waiting(homes).size())
	check("still never at the post office", post_office.customer == null)

	# Asking for more than there are homes: every home but the post office.
	var full := _build_world(Vector3(300, 0, 0), SEED, HOME_COUNT)
	await wait_frames(3)
	var full_waiting := _waiting(full.homes)
	check("with more wanted than homes, every free home fills", full_waiting.size() == HOME_COUNT - 1,
			"%d waiting" % full_waiting.size())
	check("with every home full, the post office stays empty", (full.homes[POST_OFFICE] as GreyboxHome).customer == null)

	# Seeds.
	var same := _build_world(Vector3(600, 0, 0), SEED)
	var other := _build_world(Vector3(900, 0, 0), OTHER_SEED)
	await wait_frames(3)
	var first := _indices(homes, waiting)
	check("the same spawn_seed picks the same homes", _indices(same.homes, _waiting(same.homes)) == first,
			"%s vs %s" % [_indices(same.homes, _waiting(same.homes)), first])
	check("another spawn_seed picks other homes", _indices(other.homes, _waiting(other.homes)) != first,
			"%s vs %s" % [_indices(other.homes, _waiting(other.homes)), first])

	# Inside a grouping node, it finds the homes through its owner (the scene root).
	var nested := _build_world(Vector3(1200, 0, 0), SEED, -1, true)
	await wait_frames(3)
	check("a spawner in a grouping node still fills its homes",
			_waiting(nested.homes).size() == (nested.spawner as CustomerSpawner).waiting_count,
			"%d waiting" % _waiting(nested.homes).size())


## The homes with a waiting customer in their slot.
func _waiting(homes: Array) -> Array:
	return homes.filter(func(h: GreyboxHome) -> bool:
		return is_instance_valid(h.customer) and h.customer.wants_package())


func _indices(homes: Array, picked: Array) -> Array:
	var indices := picked.map(func(h: GreyboxHome) -> int: return homes.find(h))
	indices.sort()
	return indices


## A world at [param offset]: a floor, HOME_COUNT homes in a row (the
## POST_OFFICE one in group "post_office") and a spawner with [param seed]
## ([param nested]: inside a "Systems" node, owned by the world).
func _build_world(offset: Vector3, seed: int, count: int = -1, nested: bool = false) -> Dictionary:
	var world := Node3D.new()
	world.position = offset
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	var homes: Array = []
	for i in HOME_COUNT:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 25.0, 0, 0)
		if i == POST_OFFICE:
			home.add_to_group(&"post_office")
		world.add_child(home)
		homes.append(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = seed
	if count >= 0:
		spawner.waiting_count = count
	if nested:
		var systems := Node.new()
		systems.name = "Systems"
		world.add_child(systems)
		systems.owner = world
		systems.add_child(spawner)
		spawner.owner = world
	else:
		world.add_child(spawner)
	return {world = world, homes = homes, spawner = spawner}


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
