extends GameTest
## Orders ahead. A CustomerSpawner with items picks order_preview orders ahead
## of the customers who'll take them (upcoming_orders()), and the next
## customer to come out wants the first of them. The OrderBoard shows each
## upcoming order after the waiting tickets as a "next" ticket: grey, with the
## item's model, marked NEXT. With waves, no more are shown than customers
## left to come out, and none on the last customer. Builds its own world:
## homes, a board and a spawner keeping one customer waiting.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const BOARD_SCENE := "res://entities/post_office/order_board.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const ITEMS := ["res://data/items/lamp.tres", "res://data/items/spore_jar.tres",
		"res://data/items/fishbowl.tres"]


func run() -> void:
	var items: Array[DeliveryItem] = []
	for path in ITEMS:
		items.append(load(path) as DeliveryItem)
	var w := Node3D.new()
	root.add_child(w)
	for i in 4:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 9.0 - 13.5, 0, 0)
		w.add_child(home)
	var board := (load(BOARD_SCENE) as PackedScene).instantiate() as OrderBoard
	board.position = Vector3(0, 2, -10)
	w.add_child(board)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = 97
	spawner.items = items
	# Two customers in the day, in two waves of one.
	spawner.wave_times = PackedFloat32Array([0.0, 1.0])
	spawner.wave_sizes = PackedInt32Array([1, 1])
	w.add_child(spawner)
	var order: Array = []
	spawner.customer_spawned.connect(func(customer: Character, _home: Home) -> void:
		order.append(customer))
	await wait_frames(3)

	check("one customer came out", order.size() == 1, "%d" % order.size())
	var upcoming := spawner.upcoming_orders()
	check("one order is picked ahead", upcoming.size() == spawner.order_preview
			and spawner.order_preview == 1, "%d upcoming" % upcoming.size())
	check("the board shows one ticket and one next ticket", board.tickets().size() == 1
			and board.next_tickets().size() == 1,
			"%d tickets, %d next" % [board.tickets().size(), board.next_tickets().size()])
	if order.is_empty() or upcoming.is_empty() or board.next_tickets().is_empty():
		w.queue_free()
		return
	var next := board.next_tickets()[0]
	check("the next ticket shows the upcoming item", board.ticket_model(next) != null
			and board.ticket_model(next).scene_file_path == upcoming[0].model.resource_path,
			"%s vs %s" % [board.ticket_model(next).scene_file_path if board.ticket_model(next) else "none",
				upcoming[0].model.resource_path])
	check("it's grey and marked NEXT", board.ticket_color(next) == board.next_color
			and next.get_node_or_null("Next") is Label3D,
			"colour %s" % board.ticket_color(next))
	check("it's after the waiting ticket", next.position.x > board.tickets()[0].position.x,
			"%.2f vs %.2f" % [next.position.x, board.tickets()[0].position.x])

	# Serve the first: the second comes out wanting the order shown ahead.
	var expected := upcoming[0]
	var first: Character = order[0]
	var box := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	box.item = first.wanted_item
	first.serve_by_mailbox(box)
	await until(func() -> bool: return order.size() == 2, spawner.wave_times[1] + 1.0)
	# The board catches up on its next frames.
	await wait_seconds(0.3)
	check("the second customer came out", order.size() == 2, "%d" % order.size())
	if order.size() == 2:
		var second: Character = order[1]
		check("they want the order that was shown ahead", second.wanted_item == expected,
				"%s vs %s" % [second.wanted_item, expected])
	check("the last customer of the day: no order ahead", spawner.upcoming_orders().is_empty()
			and board.next_tickets().is_empty(),
			"%d upcoming, %d next" % [spawner.upcoming_orders().size(), board.next_tickets().size()])
	w.queue_free()
