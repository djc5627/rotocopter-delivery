extends GameTest
## Order tickets. OrderTickets finds the waiting customers of the spawners in
## group "customer_spawners" by itself and shows one ticket each, oldest on
## the left (rising x), in their home's roof colour with their wanted item's
## sticker (the same ItemPicture texture as the speech bubble) on paper in the
## item's colour, which follows a changed order.
## Serving the middle customer removes their ticket
## and the row closes up; a customer giving up removes theirs. With more than
## max_tickets waiting, only the oldest max_tickets show, and the next one
## comes on when one goes. A recipe's ticket has a tab under its card with its
## ingredients' stickers, above NEXT if it has that; a ticket gains and loses it
## as its order changes. Only the ticket of a customer who offers a copter part has a gold
## edge, on a card as big and as coloured as the others. With a patience each waiting ticket has a
## bar above its paper, clear of the gold edge, as long as the share its customer has left
## and in the colour of their bubble's ring; NEXT tickets have none, and nobody has with
## patience 0. Builds its own worlds: homes with distinct roof
## colours, a spawner with the three items and a long respawn
## delay so no new customer comes out mid-check.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const ITEMS := ["res://data/items/lamp.tres", "res://data/items/spore_jar.tres",
		"res://data/items/fishbowl.tres"]
const TANK := "res://data/items/glowing_tank.tres"
const SPAWN_SEED := 2468
const ROOFS := [Color(0.9, 0.2, 0.2), Color(0.2, 0.7, 0.3), Color(0.25, 0.4, 0.95),
		Color(0.95, 0.8, 0.2), Color(0.7, 0.3, 0.8), Color(0.2, 0.8, 0.85),
		Color(0.95, 0.5, 0.15), Color(0.5, 0.5, 0.5), Color(0.6, 0.35, 0.2), Color(0.1, 0.1, 0.4)]

var items: Array[DeliveryItem] = []


func run() -> void:
	for path in ITEMS:
		items.append(load(path) as DeliveryItem)
	await _three()
	await _too_many()
	await _recipe_tabs()
	await _gold_edge()
	await _patience()


## Three waiting customers: three tickets in spawn order, with roof colours
## and items; serving the middle one closes the row up; giving up removes one.
func _three() -> void:
	var w := _world(3, 3)
	var board: OrderTickets = w.board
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
				or picture != ItemPicture.sticker_for(customer.wanted_item.model):
			items_ok = false
			detail += "ticket %d picture %s; " % [i, picture]
	check("three: each ticket in its customer's roof colour", colours_ok, detail)
	check("three: each ticket shows its customer's item picture", items_ok, detail)

	await _papers(board, spawner)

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


## Each ticket's paper is its customer's item's colour. Changing the first one's
## order changes their paper, not their card, and no longer wanting anything in
## particular gives plain paper.
func _papers(board: OrderTickets, spawner: CustomerSpawner) -> void:
	for i in board.tickets().size():
		var wanted := board.ticket_customers()[i].wanted_item
		check("paper: ticket %d's is its item's colour" % i, wanted != null
				and board.ticket_paper(board.tickets()[i]) == wanted.color,
				str(board.ticket_paper(board.tickets()[i])))
	var customer := board.ticket_customers()[0]
	var ticket := board.tickets()[0]
	var first := customer.wanted_item
	var other := items[(items.find(first) + 1) % items.size()]
	for each: DeliveryItem in [other, null, first]:
		customer.wanted_item = each
		await wait_frames(2)
		var expected := each.color if each else board.paper_color
		check("paper: follows the order to %s" % (each.id if each else &"anything"),
				board.tickets()[0] == ticket and board.ticket_paper(ticket) == expected,
				"%s vs %s" % [board.ticket_paper(ticket), expected])
		check("paper: and the card stays the home's colour",
				board.ticket_color(ticket) == _home_of(spawner, customer).address_color(),
				str(board.ticket_color(ticket)))


## More than max_tickets waiting: only the oldest max_tickets show; when one
## is served, the next one comes on.
func _too_many() -> void:
	var probe := OrderTickets.new()
	var max_tickets := probe.max_tickets
	probe.free()
	var count := max_tickets + 2
	var w := _world(count, count)
	var board: OrderTickets = w.board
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


## Two waiting customers, and then the part customer.
func _gold_edge() -> void:
	var w := _world(4, 0)
	var board: OrderTickets = w.board
	var spawner: CustomerSpawner = w.spawner
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([2])
	spawner.set_part(CopterBook.book().parts[0], load(TANK) as DeliveryItem, 0.2)
	await until(func() -> bool: return spawner.part_customer() != null, 2.0)
	await wait_frames(3)
	var customers := board.ticket_customers()
	check("gold: setup: three tickets, one the part customer's", customers.size() == 3
			and customers.has(spawner.part_customer()), "%d" % customers.size())
	for i in customers.size():
		var offers := customers[i] == spawner.part_customer()
		var ticket := board.tickets()[i]
		check("gold: ticket %d %s" % [i, "has the edge" if offers else "has none"],
				board.has_gold_edge(ticket) == offers)
		check("gold: ticket %d is an ordinary card otherwise" % i, ticket.size == board.ticket_size
				and board.ticket_color(ticket) == _home_of(spawner, customers[i]).address_color())
	w.world.queue_free()
	await wait_frames(3)


## Two waiting customers, one of them the part customer, and a NEXT ticket, with a
## patience and then without.
func _patience() -> void:
	var w := _world(4, 0)
	var board: OrderTickets = w.board
	var spawner: CustomerSpawner = w.spawner
	# So long that hardly any goes while checking.
	spawner.patience = 10000.0
	spawner.wave_times = PackedFloat32Array([0.0, 60.0])
	spawner.wave_sizes = PackedInt32Array([1, 1])
	spawner.set_part(CopterBook.book().parts[0], load(TANK) as DeliveryItem, 0.0)
	await until(func() -> bool: return board.tickets().size() == 2, 2.0)
	check("bar: setup: two tickets and one next", board.tickets().size() == 2
			and board.next_tickets().size() == 1, "%d, %d next" % [board.tickets().size(), board.next_tickets().size()])
	if board.tickets().size() != 2 or board.next_tickets().size() != 1:
		w.world.queue_free()
		return
	var customers := board.ticket_customers()
	check("bar: full while they hop out", customers.all(func(c: Character) -> bool: return c.is_coming_out())
			and board.tickets().all(func(t: Control) -> bool:
				return board.has_patience_bar(t) and board.patience_shown(t) == 1.0))
	# The tail of the row has more left than the front, so the two can't be mixed up.
	for share: float in [1.0, 0.51, 0.49, 0.26, 0.24, 0.1]:
		for i in 2:
			var left := share if i == 0 else 1.0
			spawner._waited[_home_of(spawner, customers[i])] = spawner._patience_of(customers[i]) * (1.0 - left)
		await wait_frames(3)
		var ticket := board.tickets()[0]
		check("bar: %.2f left: as long" % share, absf(board.patience_shown(ticket) - share) < 0.005,
				"%.3f" % board.patience_shown(ticket))
		var color := PatienceColors.GREEN
		if share < 0.25:
			color = PatienceColors.RED
		elif share < 0.5:
			color = PatienceColors.YELLOW
		check("bar: %.2f left: its colour" % share, board.patience_color(ticket).is_equal_approx(color),
				str(board.patience_color(ticket)))
		check("bar: %.2f left: the other's is still full" % share, board.patience_shown(board.tickets()[1]) > 0.99
				and board.patience_color(board.tickets()[1]).is_equal_approx(PatienceColors.GREEN),
				"%.3f" % board.patience_shown(board.tickets()[1]))
	for ticket in board.tickets():
		var bar := board.patience_bar_rect(ticket)
		var gold := board.has_gold_edge(ticket)
		var clear := board.offer_edge_width + board.offer_line_width if gold else float(board.outline_width)
		var paper := (ticket.get_node(^"Paper") as Control).get_global_rect()
		check("bar: above the paper, inside the %s edge" % ("gold" if gold else "dark"),
				ticket.get_global_rect().grow(-clear).encloses(bar) and bar.end.y <= paper.position.y
				and bar.size.x >= paper.size.x, "%s, paper %s" % [bar, paper])
	check("bar: one of them had the gold edge", board.tickets().any(board.has_gold_edge)
			and not board.tickets().all(board.has_gold_edge))
	check("bar: none on a NEXT ticket", not board.has_patience_bar(board.next_tickets()[0])
			and not board.patience_bar_rect(board.next_tickets()[0]).has_area())
	spawner.patience = 0.0
	await wait_frames(3)
	check("bar: none with patience 0", board.tickets().size() == 2
			and not board.tickets().any(board.has_patience_bar))
	w.world.queue_free()
	await wait_frames(3)


## A waiting ticket and two NEXT ones, their orders changed to a recipe and back.
func _recipe_tabs() -> void:
	var tank := load(TANK) as DeliveryItem
	var w := _world(3, 1)
	var board: OrderTickets = w.board
	var spawner: CustomerSpawner = w.spawner
	spawner.order_preview = 2
	await wait_frames(3)
	check("tab: setup: one ticket and two next", board.tickets().size() == 1
			and board.next_tickets().size() == 2, "%d, %d next" % [board.tickets().size(), board.next_tickets().size()])
	if board.tickets().size() != 1 or board.next_tickets().size() != 2:
		w.world.queue_free()
		return
	var ticket := board.tickets()[0]
	var nexts := board.next_tickets()
	var customer := board.ticket_customers()[0]
	var single := customer.wanted_item
	var single_next := spawner._upcoming[0]
	var plain := board.ticket_rect(ticket)
	var plain_next := board.ticket_rect(nexts[0])
	var stickers := tank.ingredients.map(
			func(item: DeliveryItem) -> Texture2D: return ItemPicture.sticker_for(item.model))
	for each: Control in [ticket, nexts[0], nexts[1]]:
		check("tab: none on a single item's ticket", board.ticket_ingredients(each).is_empty()
				and not board.ticket_tab_rect(each).has_area())
	check("tab: a single item's ticket is just its card", plain == ticket.get_global_rect(), str(plain))

	customer.wanted_item = tank
	spawner._upcoming[0] = tank
	await wait_frames(2)
	check("tab: the same tickets are used", board.tickets()[0] == ticket and board.next_tickets() == nexts)
	for each: Control in [ticket, nexts[0]]:
		var label := "next" if each == nexts[0] else "waiting"
		var tab := board.ticket_tab_rect(each)
		var card := each.get_global_rect()
		check("tab: a %s recipe shows its two ingredients" % label, stickers.size() == 2
				and board.ticket_ingredients(each) == stickers, str(board.ticket_ingredients(each)))
		check("tab: with the recipe's own picture on the card: %s" % label,
				board.ticket_picture(each) == ItemPicture.sticker_for(tank.model))
		check("tab: it hangs under the card, no wider: %s" % label, tab.has_area()
				and is_equal_approx(tab.position.y, card.end.y)
				and tab.position.x >= card.position.x and tab.end.x <= card.end.x, "%s, card %s" % [tab, card])
		check("tab: it's in the ticket's rect: %s" % label, board.ticket_rect(each).encloses(tab),
				"%s, tab %s" % [board.ticket_rect(each), tab])
		var last_end := tab.position.x
		for sticker: Control in each.get_node(^"Tab").get_children():
			if not sticker.visible:
				continue
			var rect := sticker.get_global_rect()
			check("tab: %s in the tab, side by side: %s" % [sticker.name, label], tab.encloses(rect)
					and rect.position.x >= last_end, "%s in %s" % [rect, tab])
			last_end = rect.end.x
	var word := (nexts[0].get_node(^"Next") as Label).get_global_rect()
	check("tab: NEXT is under it", word.position.y >= board.ticket_tab_rect(nexts[0]).end.y,
			"%s, tab %s" % [word, board.ticket_tab_rect(nexts[0])])
	check("tab: NEXT is in the ticket's rect", board.ticket_rect(nexts[0]).encloses(word))
	check("tab: the single one beside it has none", board.ticket_ingredients(nexts[1]).is_empty()
			and board.ticket_rect(nexts[1]).size == plain_next.size, str(board.ticket_rect(nexts[1])))

	var pond := load("res://data/items/mushroom_pond.tres") as DeliveryItem
	customer.wanted_item = pond
	spawner._upcoming[0] = pond
	await wait_frames(2)
	for each: Control in [ticket, nexts[0]]:
		var tab := board.ticket_tab_rect(each)
		var rects: Array[Rect2] = []
		for sticker: Control in each.get_node(^"Tab").get_children():
			rects.append(sticker.get_global_rect())
		check("tab: three ingredients, in order", board.ticket_ingredients(each) == pond.ingredients.map(
				func(item: DeliveryItem) -> Texture2D: return ItemPicture.sticker_for(item.model)))
		check("tab: all three in it, none over another", rects.size() == 3
				and rects.all(func(rect: Rect2) -> bool: return tab.encloses(rect))
				and not rects[0].intersects(rects[1]) and not rects[0].intersects(rects[2])
				and not rects[1].intersects(rects[2]), "%s in %s" % [rects, tab])
	check("tab: NEXT is under the taller tab", (nexts[0].get_node(^"Next") as Label).get_global_rect().position.y
			>= board.ticket_tab_rect(nexts[0]).end.y)

	customer.wanted_item = single
	spawner._upcoming[0] = single_next
	await wait_frames(2)
	check("tab: gone when the orders are single items again", board.ticket_ingredients(ticket).is_empty()
			and board.ticket_ingredients(nexts[0]).is_empty())
	check("tab: and NEXT is back under the card", board.ticket_rect(ticket) == plain
			and board.ticket_rect(nexts[0]) == plain_next,
			"%s, was %s" % [board.ticket_rect(nexts[0]), plain_next])
	w.world.queue_free()
	await wait_frames(3)


## A world of [param home_count] homes (each its own roof colour) on a floor,
## an OrderTickets with no spawner set, and a spawner keeping [param waiting] waiting. Returns {world, board,
## spawner, order} (order fills as customers come out).
func _world(home_count: int, waiting: int) -> Dictionary:
	var w := Node3D.new()
	root.add_child(w)
	w.add_child(_floor())
	for i in home_count:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.roof_color = ROOFS[i % ROOFS.size()]
		home.position = Vector3((i % 5) * 9.0 - 18.0, 0, (i / 5) * 12.0)
		w.add_child(home)
	var board := OrderTickets.new()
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
	return {world = w, board = board, spawner = spawner, order = order}


func _home_of(spawner: CustomerSpawner, customer: Character) -> Home:
	for home in spawner.get_homes():
		if home.customer == customer:
			return home
	return null


## True if the tickets' x rises left to right.
func _rising(board: OrderTickets) -> bool:
	var tickets := board.tickets()
	for i in range(1, tickets.size()):
		if tickets[i].position.x <= tickets[i - 1].position.x:
			return false
	return true


func _xs(board: OrderTickets) -> String:
	return str(board.tickets().map(func(t: Control) -> float: return t.position.x))


## Live waiting-ticket nodes in the row ("next" tickets not counted).
func _live_children(board: OrderTickets) -> int:
	var count := 0
	var next := board.next_tickets()
	for child in board.get_node("Row").get_children():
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
