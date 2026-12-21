extends GameTest
## An open home (Home with has_mailbox = false and has_yard = false) builds no
## mailbox (no post, no collision shape, no mailbox zone), has no fence, isn't
## a yard, and its lawn zone is the house's width and yard_depth deep.
## customer_spot() stands customer_distance in front of the doorstep's front
## edge, facing out; a default home keeps its mailbox and the doorstep spot.
## Home.of_customer finds a customer's home by its slot, or by its customer
## spot. Builds its own scene: homes at their own spots, ground at y = 0.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"


func run() -> void:
	make_world()

	var open := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	open.has_mailbox = false
	open.has_yard = false
	open.yard_depth = 3.0
	open.customer_distance = 1.0
	open.position = Vector3(-10, 0, 0)
	open.rotation.y = 0.6  # turned, so the spot must follow the home's +Z
	root.add_child(open)

	var plain := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	plain.position = Vector3(10, 0, 0)
	root.add_child(plain)
	await wait_frames(3)

	# No mailbox at all.
	var mailbox_nodes := _named(open, "Mailbox")
	check("open home has no node named Mailbox", mailbox_nodes.is_empty(),
			"found %s" % [mailbox_nodes.map(func(n: Node) -> String: return n.get_class())])
	check("open home's get_mailbox() is null", open.get_mailbox() == null)
	check("open home's get_mailbox_zone() is null", open.get_mailbox_zone() == null)
	check("open home has no MailboxZone node", _named(open, "MailboxZone").is_empty())

	# No yard: no fence, not a safe zone.
	check("open home not in group yards", not open.is_in_group("yards"))
	check("open home has no fence", open.get_fence() == null)

	# The lawn: the house's width, reaching yard_depth out from the front wall.
	var lawn := open.get_lawn_zone()
	check("open home has a lawn zone", lawn != null)
	if lawn:
		var box := (lawn.get_node("Shape") as CollisionShape3D).shape as BoxShape3D
		check("lawn is the house's width", is_equal_approx(box.size.x, open.width),
				"lawn %.2f wide, house %.2f" % [box.size.x, open.width])
		var near := lawn.position.z - box.size.z * 0.5
		var far := lawn.position.z + box.size.z * 0.5
		check("lawn starts at the front wall", absf(near) < 0.01, "near edge z %.2f" % near)
		check("lawn reaches yard_depth", absf(far - open.yard_depth) < 0.01,
				"far edge z %.2f, yard_depth %.2f" % [far, open.yard_depth])

	# The customer spot: customer_distance beyond the doorstep's front edge,
	# along the home's +Z, on the ground, facing out.
	var spot := open.customer_spot()
	var local := open.to_local(spot.origin)
	var want_z := open.doorstep_depth + open.customer_distance
	check("customer spot is customer_distance past the doorstep's front edge",
			absf(local.z - want_z) < 0.01, "local z %.3f, want %.3f" % [local.z, want_z])
	check("customer spot on the door's line", absf(local.x) < 0.01, "local x %.3f" % local.x)
	check("customer spot on the ground", absf(spot.origin.y) < 0.01, "y %.3f" % spot.origin.y)
	var out := open.global_transform.basis.z.normalized()
	var forward := (-spot.basis.z).normalized()
	check("customer spot faces out of the home", forward.dot(out) > 0.99,
			"forward %s, home +Z %s" % [forward, out])

	# A default home: the mailbox is there, and the spot is the doorstep marker.
	check("default home has a mailbox", plain.get_mailbox() != null)
	check("default home has a mailbox zone", plain.get_mailbox_zone() != null)
	var marker := plain.get_doorstep()
	var plain_spot := plain.customer_spot()
	check("default home's spot is the doorstep marker",
			marker != null and plain_spot.origin.distance_to(marker.global_position) < 0.01,
			"spot %s, marker %s" % [plain_spot.origin, marker.global_position if marker else "none"])
	if marker:
		check("default home's spot faces like the marker",
				(-plain_spot.basis.z).dot(-marker.global_basis.z) > 0.99)

	await _of_customer()


## Home.of_customer: a home is found through its customer slot (wherever the
## customer stands), or else through its customer spot (not the doorstep
## marker, which stands too far back here to reach); a character near no
## home's spot and in no slot has none.
func _of_customer() -> void:
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.has_mailbox = false
	home.has_yard = false
	home.customer_distance = 2.0
	home.position = Vector3(0, 0, -15)
	root.add_child(home)
	var character := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	character.is_customer = true
	character.routine = Character.Routine.STAND
	character.position = Vector3(0, 0, 15)
	root.add_child(character)
	await wait_frames(3)

	check("of_customer: no home for a character away from every spot and slot",
			Home.of_customer(character) == null, "%s" % Home.of_customer(character))
	home.customer = character
	check("of_customer: the customer slot finds the home, wherever they stand",
			Home.of_customer(character) == home, "%s" % Home.of_customer(character))

	home.customer = null
	var spot := home.customer_spot().origin
	character.global_position = spot
	await wait_frames(2)
	var to_spot := flat(character.global_position - spot).length()
	var to_doorstep := flat(character.global_position - home.get_doorstep().global_position).length()
	check("setup: the customer stands on the spot, out of the doorstep marker's reach",
			to_spot < 0.1 and to_doorstep > Home.CUSTOMER_SPOT_REACH,
			"%.2f m from the spot, %.2f m from the doorstep (reach %.2f)"
			% [to_spot, to_doorstep, Home.CUSTOMER_SPOT_REACH])
	check("of_customer: with the slot empty, the customer spot finds the home",
			Home.of_customer(character) == home, "%s" % Home.of_customer(character))


## Every descendant of [param node] named [param node_name], internal ones too.
func _named(node: Node, node_name: String) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in node.get_children(true):
		if child.name == node_name:
			found.append(child)
		found.append_array(_named(child, node_name))
	return found
