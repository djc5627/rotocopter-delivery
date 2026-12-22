extends GameTest
## Customers wear no cap by default (customer_wears_cap off: the Cap node is
## hidden, on the head and when knocked flying); bystanders wear theirs.
## The cap still takes their home's roof colour (Home.address_color(), the
## colour of their ticket in the OrderTickets), set by the CustomerSpawner as it
## puts them out. A bystander keeps its own colour. The cap keeps the colour
## when a knock flings it off and when the balloon lifts them away with it on
## (balloon_keeps_hat). Builds its own world: two Homes with different roofs,
## a bystander and a CustomerSpawner.

const CHARACTER := "res://entities/characters/character.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## Roofs well away from the default red customer cap.
const ROOFS: Array[Color] = [Color(0.2, 0.35, 0.85), Color(0.25, 0.7, 0.3)]


func run() -> void:
	var world := make_world()
	var homes: Array[Home] = []
	for i in ROOFS.size():
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.roof_color = ROOFS[i]
		home.position = Vector3(-10.0 + i * 20.0, 0, 0)
		world.add_child(home)
		homes.append(home)
	var bystander: Character = (load(CHARACTER) as PackedScene).instantiate()
	bystander.name = "Folk2"
	bystander.routine = Character.Routine.STAND
	bystander.position = Vector3(0, 0, 12)
	world.add_child(bystander)
	await wait_frames(2)
	var bystander_before := _cap_color(bystander)
	var fresh: Character = (load(CHARACTER) as PackedScene).instantiate()
	var default_cap := fresh.customer_cap_color
	fresh.free()

	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = 2468
	spawner.waiting_count = homes.size()
	world.add_child(spawner)
	await wait_frames(3)

	for home in homes:
		var customer := home.customer
		check("%s has a waiting customer" % home.name, is_instance_valid(customer) and customer.wants_package())
		if not is_instance_valid(customer):
			return
		check("%s's roof isn't the default cap colour" % home.name,
				not home.address_color().is_equal_approx(default_cap), "%s vs %s" % [home.address_color(), default_cap])
		check("%s's customer wears its roof colour" % home.name,
				_cap_color(customer).is_equal_approx(home.address_color()),
				"cap %s, roof %s" % [_cap_color(customer), home.address_color()])
		check("%s's customer wears no cap" % home.name, not customer.customer_wears_cap
				and not customer.wears_cap() and not _cap_shown(customer))
	check("the bystander wears its cap", bystander.wears_cap() and _cap_shown(bystander))
	check("the bystander keeps its own cap colour", _cap_color(bystander).is_equal_approx(bystander_before)
			and _cap_color(bystander).is_equal_approx(bystander.cap_color())
			and not ROOFS.any(func(c: Color) -> bool: return c.is_equal_approx(_cap_color(bystander))),
			"%s, was %s" % [_cap_color(bystander), bystander_before])

	# Knocked over: the cap flies off in the roof colour.
	var knocked := homes[0].customer
	knocked.bonk(null, knocked.global_position + Vector3.UP, Vector3(6, 0, 0))
	await wait_frames(10)
	check("knocked down, cap flying", knocked.state == Character.State.DOWN and knocked._ragdoll != null
			and knocked._ragdoll.has_loose_hat(), "state %d" % knocked.state)
	check("the flying cap keeps the roof colour", _cap_color(knocked).is_equal_approx(homes[0].address_color()),
			str(_cap_color(knocked)))
	check("the flying cap stays hidden", not _cap_shown(knocked))

	# Lifted by the balloon with the cap on: still the roof colour.
	var lifted := homes[1].customer
	lifted.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate() as Package)
	var lifting := await until(func() -> bool: return lifted.state == Character.State.LIFTING, 3.0)
	await wait_frames(10)
	check("the balloon lifts the customer", lifting, "state %d" % lifted.state)
	check("the cap rides along (balloon_keeps_hat)", lifted.balloon_keeps_hat and lifted._ragdoll != null
			and not lifted._ragdoll.has_loose_hat())
	check("the lifted cap keeps the roof colour", _cap_color(lifted).is_equal_approx(homes[1].address_color()),
			str(_cap_color(lifted)))


## Whether the Cap mesh is drawn, wherever it is (on the head or flying).
func _cap_shown(folk: Character) -> bool:
	var cap := folk.find_child("Cap", true, false) as MeshInstance3D
	return cap != null and cap.is_visible_in_tree()


## The colour the cap is drawn in, wherever it is (on the head, on the
## ragdoll's torso or flying loose).
func _cap_color(folk: Character) -> Color:
	var cap := folk.find_child("Cap", true, false) as MeshInstance3D
	if cap == null:
		return Color.BLACK
	return (cap.get_active_material(0) as StandardMaterial3D).albedo_color
