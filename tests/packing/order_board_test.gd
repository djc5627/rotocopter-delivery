extends GameTest
## Order board. An OrderBoard finds the waiting customers of the spawners in
## group "customer_spawners" by itself and shows one ticket each, oldest on
## the left (local -X, rising x), in their home's roof colour with their
## wanted item's flat picture (the same ItemPicture texture as the speech
## bubble, no 3D copy of the model), and its face turns to face the camera.
## Serving the middle customer removes their ticket
## and the row closes up; a customer giving up removes theirs. With more than
## max_tickets waiting, only the oldest max_tickets show, and the next one
## comes on when one goes. Builds its own worlds: homes with distinct roof
## colours, a spawner with the three items and a long respawn
## delay so no new customer comes out mid-check.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const BOARD_SCENE := "res://entities/post_office/order_board.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const ITEMS := ["res://data/items/lamp.tres", "res://data/items/spore_jar.tres",
		"res://data/items/fishbowl.tres"]
const SPAWN_SEED := 2468
## The test camera's pitch, unlike the board's face_tilt_degrees default, so
## a face that follows the camera shows.
const CAMERA_PITCH := 52.0
const ROOFS := [Color(0.9, 0.2, 0.2), Color(0.2, 0.7, 0.3), Color(0.25, 0.4, 0.95),
		Color(0.95, 0.8, 0.2), Color(0.7, 0.3, 0.8), Color(0.2, 0.8, 0.85),
		Color(0.95, 0.5, 0.15), Color(0.5, 0.5, 0.5), Color(0.6, 0.35, 0.2), Color(0.1, 0.1, 0.4)]

var items: Array[DeliveryItem] = []


func run() -> void:
	for path in ITEMS:
		items.append(load(path) as DeliveryItem)
	await _three()
	await _too_many()


## Three waiting customers: three tickets in spawn order, with roof colours
## and items; serving the middle one closes the row up; giving up removes one.
func _three() -> void:
	var w := _world(3, 3)
	var board: OrderBoard = w.board
	var spawner: CustomerSpawner = w.spawner
	var order: Array = w.order
	await wait_frames(3)
	check("three: three customers came out", order.size() == 3, "%d" % order.size())
	if order.size() != 3:
		w.world.queue_free()
		return
	check("three: three tickets", board.tickets().size() == 3, "%d" % board.tickets().size())
	check("three: in the order they came out", board.ticket_customers() == order,
			"%s vs %s" % [board.ticket_customers(), order])
	check("three: oldest on the left, left to right", _rising(board), _xs(board))
	var colours_ok := true
	var items_ok := true
	var detail := ""
	for i in board.tickets().size():
		var ticket := board.tickets()[i]
		var customer: Character = board.ticket_customers()[i]
		var home := _home_of(spawner, customer)
		if home == null or board.ticket_color(ticket) != home.address_color():
			colours_ok = false
			detail += "ticket %d colour %s, roof %s; " % [i, board.ticket_color(ticket),
					home.address_color() if home else null]
		var picture := board.ticket_picture(ticket)
		if customer.wanted_item == null or picture == null \
				or picture != ItemPicture.texture_for(customer.wanted_item.model):
			items_ok = false
			detail += "ticket %d picture %s; " % [i, picture]
		var meshes := ticket.find_children("*", "MeshInstance3D", true, false)
		if meshes.size() != 1 or meshes[0].name != "Panel":
			items_ok = false
			detail += "ticket %d meshes %s; " % [i, meshes.map(func(n: Node) -> String: return n.name)]
	check("three: each ticket in its customer's roof colour", colours_ok, detail)
	check("three: each ticket shows its customer's item picture, no model copy", items_ok, detail)
	var camera: Camera3D = w.camera
	var facing := rad_to_deg(board.face_normal().angle_to(camera.global_basis.z))
	check("three: the board's face points at the camera", facing < 3.0,
			"%.1f degrees off, tilted %.1f, fixed tilt %.1f" % [facing, board.face_tilt(),
				board.face_tilt_degrees])

	# Serve the middle one through the mailbox serve.
	var slot_x: Array[float] = []
	for ticket in board.tickets():
		slot_x.append(ticket.position.x)
	var middle: Character = order[1]
	var fresh := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	fresh.item = middle.wanted_item
	middle.serve_by_mailbox(fresh)
	await wait_frames(3)
	check("served: the middle ticket goes", board.ticket_customers() == [order[0], order[2]],
			"%s" % [board.ticket_customers()])
	var tickets := board.tickets()
	check("served: the row closes up", tickets.size() == 2
			and is_equal_approx(tickets[0].position.x, slot_x[0])
			and is_equal_approx(tickets[1].position.x, slot_x[1]), _xs(board))
	check("served: only two ticket nodes left", _live_children(board) == 2,
			"%d" % _live_children(board))

	# The oldest gives up.
	check("give up: the oldest gives up", spawner.lose_customer(_home_of(spawner, order[0])))
	await wait_frames(3)
	check("give up: their ticket goes", board.ticket_customers() == [order[2]],
			"%s" % [board.ticket_customers()])
	check("give up: the last one moves to the left end", board.tickets().size() == 1
			and is_equal_approx(board.tickets()[0].position.x, slot_x[0]), _xs(board))
	w.world.queue_free()
	await wait_frames(3)


## More than max_tickets waiting: only the oldest max_tickets show; when one
## is served, the next one comes on.
func _too_many() -> void:
	var probe := (load(BOARD_SCENE) as PackedScene).instantiate() as OrderBoard
	var max_tickets := probe.max_tickets
	probe.free()
	var count := max_tickets + 2
	var w := _world(count, count)
	var board: OrderBoard = w.board
	var order: Array = w.order
	await wait_frames(3)
	check("too many: %d customers came out" % count, order.size() == count, "%d" % order.size())
	if order.size() != count:
		w.world.queue_free()
		return
	check("too many: only max_tickets tickets", board.tickets().size() == board.max_tickets
			and _live_children(board) == board.max_tickets,
			"%d tickets, %d nodes" % [board.tickets().size(), _live_children(board)])
	check("too many: the oldest are shown", board.ticket_customers() == order.slice(0, board.max_tickets),
			"%s vs %s" % [board.ticket_customers(), order.slice(0, board.max_tickets)])
	var first: Character = order[0]
	var fresh := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	fresh.item = first.wanted_item
	first.serve_by_mailbox(fresh)
	await wait_frames(3)
	check("too many: the next one comes on when one goes",
			board.ticket_customers() == order.slice(1, board.max_tickets + 1),
			"%s" % [board.ticket_customers()])
	w.world.queue_free()
	await wait_frames(3)


## A world of [param home_count] homes (each its own roof colour) on a floor,
## a camera looking down at CAMERA_PITCH, an OrderBoard with no spawner set,
## and a spawner keeping [param waiting] waiting. Returns {world, board,
## spawner, order, camera} (order fills as customers come out).
func _world(home_count: int, waiting: int) -> Dictionary:
	var w := Node3D.new()
	root.add_child(w)
	w.add_child(_floor())
	var camera := Camera3D.new()
	w.add_child(camera)
	camera.rotation_degrees = Vector3(-CAMERA_PITCH, 0, 0)
	camera.position = Vector3(0, 20, 5)
	camera.current = true
	for i in home_count:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.roof_color = ROOFS[i % ROOFS.size()]
		home.position = Vector3((i % 5) * 9.0 - 18.0, 0, (i / 5) * 12.0)
		w.add_child(home)
	var board := (load(BOARD_SCENE) as PackedScene).instantiate() as OrderBoard
	board.position = Vector3(0, 2, -10)
	w.add_child(board)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SPAWN_SEED
	spawner.waiting_count = waiting
	spawner.respawn_delay = 60.0
	spawner.items = items
	w.add_child(spawner)
	var order: Array = []
	spawner.customer_spawned.connect(func(customer: Character, _home: Home) -> void:
		order.append(customer))
	return {world = w, board = board, spawner = spawner, order = order, camera = camera}


func _home_of(spawner: CustomerSpawner, customer: Character) -> Home:
	for home in spawner.get_homes():
		if home.customer == customer:
			return home
	return null


## True if the tickets' x rises left to right.
func _rising(board: OrderBoard) -> bool:
	var tickets := board.tickets()
	for i in range(1, tickets.size()):
		if tickets[i].position.x <= tickets[i - 1].position.x:
			return false
	return true


func _xs(board: OrderBoard) -> String:
	return str(board.tickets().map(func(t: Node3D) -> float: return t.position.x))


## Ticket nodes under the board's Face/Tickets holder not queued for deletion.
## Live waiting-ticket nodes under the board ("next" tickets not counted).
func _live_children(board: OrderBoard) -> int:
	var count := 0
	var next := board.next_tickets()
	for child in board.get_node("Face/Tickets").get_children():
		if not child.is_queued_for_deletion() and not next.has(child):
			count += 1
	return count


func _floor() -> StaticBody3D:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	return floor
