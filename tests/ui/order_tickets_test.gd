extends GameTest
## What OrderTickets shows: a card for each order still to come, in its item's colour, greyed, with the
## item's sticker, in the spawners' order, those held over first, and NEXT to the left of them
## all. A household's cards don't touch, but are joined, and stand further from the next one's. Customers who are out have nothing.
## The cards follow as households come out and the orders change, and there's nothing, not
## even NEXT, after the last wave. A recipe of two or more has a tab with its ingredients
## under its own square, firewood none; tabs side by side don't overlap, nor do the
## stickers on them, with a + between two. Without a Hud the row keeps to the right half of the screen: it's full
## size while it fits, and drawn smaller, all alike, when it doesn't. (order_tickets_place_test
## checks it beside the Hud.) Builds its own worlds.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const ITEMS := ["lamp", "spore_jar", "fishbowl"]


func run() -> void:
	await _waves()
	await _cards()
	await _tabs()
	await _fits()


## One home, and two waves of three: two at most in a home, so some are held over.
func _waves() -> void:
	var world := make_world()
	var home := add_scene(HOME_SCENE, Vector3.ZERO, world) as Home
	var row := OrderTickets.new()
	world.add_child(row)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = 5
	spawner.items.assign(ITEMS.map(_item))
	spawner.wave_times = PackedFloat32Array([0.0, 2.0])
	spawner.wave_sizes = PackedInt32Array([3, 3])
	spawner.household_max = 2
	world.add_child(spawner)
	await wait_seconds(1.0)
	var to_come := spawner.upcoming_households()
	check("setup: some are out, some held over, and a wave is to come", not spawner.waiting_customers().is_empty()
			and spawner.held_over() > 0 and to_come.size() >= 3, "%d out, %d held, %s" % [
			spawner.waiting_customers().size(), spawner.held_over(), to_come.map(func(h: Array) -> int: return h.size())])
	check("a card for each household to come, and none for those out", _shows(row, to_come),
			"%d cards" % row.cards().size())
	check("those held over first", row.orders_on(row.cards()[0]).size() == spawner.held_over()
			and row.order_picture(row.orders()[0]) == ItemPicture.sticker_for(spawner.upcoming_orders()[0].model))
	var guard := 0
	while not spawner.upcoming_orders().is_empty() and guard < 10:
		guard += 1
		var before := row.cards().size()
		var second: Array = spawner.upcoming_households()[0]
		for customer in home.customers.duplicate():
			(customer as Character).queue_free()
		await until(func() -> bool: return row.cards().size() != before, 5.0)
		check("one comes out: its card goes and the rest follow", _shows(row, spawner.upcoming_households())
				and row.cards().size() == before - 1, "%d cards, were %d with %d first" % [row.cards().size(), before,
				second.size()])
	check("setup: the last are out", not spawner.waiting_customers().is_empty() and guard >= 3, "%d" % guard)
	check("nobody to come: nothing, not even NEXT", row.cards().is_empty() and not row.next_rect().has_area())
	world.free()


func _cards() -> void:
	var stub := _stub([["spore_jar", "fishbowl", "firewood"], ["surprise"]])
	var row := stub.row
	await wait_frames(2)
	check("a card for each household, in order", _shows(row, stub.households))
	var three := row.orders_on(row.cards()[0])
	var link := row.cards()[0].get_node(^"Link") as Control
	for i in 2:
		var gap := three[i + 1].get_global_rect().position.x - three[i].get_global_rect().end.x
		check("a household's %d and %d: apart, and joined" % [i, i + 1], gap > 0.0
				and link.get_global_rect().position.x < three[i].get_global_rect().end.x
				and link.get_global_rect().end.x > three[i + 1].get_global_rect().position.x, "%.1f px apart" % gap)
		check("the next household is further off", row.orders()[3].get_global_rect().position.x
				- three[2].get_global_rect().end.x > gap * 2.0)
	check("one alone has nothing to join", row.cards()[1].get_node_or_null(^"Link") == null)
	for order in row.orders():
		var on_card := (order.get_parent() as Control).get_global_rect()
		check("%s is on its card" % order.name, on_card.encloses(order.get_global_rect()))
	var jar := _item("spore_jar").color
	var paper := row.order_paper(row.orders()[0])
	check("a square is its item's colour, greyed", paper.is_equal_approx(jar.lerp(row.paper_color, row.paper_mix))
			and not paper.is_equal_approx(jar) and not paper.is_equal_approx(row.paper_color), str(paper))
	var next := row.next_rect()
	check("NEXT is left of them all", next.has_area() and next.end.x <= row.cards()[0].get_global_rect().position.x
			and next.position.y >= 0.0, str(next))
	stub.households = [[_item("lamp")]] as Array[Array]
	await wait_frames(2)
	check("it follows a change", _shows(row, stub.households))
	stub.free()


func _tabs() -> void:
	var stub := _stub([["mushroom_pond", "moonlit_pond", "glowing_tank"], ["firewood"], ["fishbowl"]])
	var row := stub.row
	await wait_frames(2)
	var orders := row.orders()
	var last_end := -INF
	for i in 3:
		var item: DeliveryItem = stub.households[0][i]
		var order := orders[i]
		var tab := row.tab_rect(order)
		check("%s: its ingredients on a tab" % item.id, row.order_ingredients(order) == item.ingredients.map(
				func(each: DeliveryItem) -> Texture2D: return ItemPicture.sticker_for(each.model)))
		var square := order.get_global_rect()
		check("%s: under its own square, no wider" % item.id, tab.has_area() and tab.position.x >= square.position.x - 0.01
				and tab.end.x <= square.end.x + 0.01 and tab.position.y >= square.end.y, "%s under %s" % [tab, square])
		check("%s: clear of the tab before" % item.id, tab.position.x > last_end, "%.1f after %.1f" % [tab.position.x, last_end])
		last_end = tab.end.x
		var stickers: Array[Rect2] = []
		var pluses: Array[Rect2] = []
		for each: Control in row._tab_of(order).get_children():
			(stickers if each is TextureRect else pluses).append(each.get_global_rect())
		for j in stickers.size():
			check("%s: ingredient %d is all in it" % [item.id, j], tab.encloses(stickers[j]), "%s in %s" % [stickers[j], tab])
			for k in j:
				check("%s: %d and %d don't overlap" % [item.id, k, j], not stickers[j].grow(-0.01).intersects(stickers[k]))
		# Two arms each.
		check("%s: a + for each past the first, on no sticker" % item.id, pluses.size() == (stickers.size() - 1) * 2
				and pluses.all(func(arm: Rect2) -> bool: return tab.encloses(arm) and not stickers.any(
				func(sticker: Rect2) -> bool: return sticker.grow(-0.01).intersects(arm))), str(pluses))
		check("%s: the first between the first two" % item.id, absf(pluses[0].get_center().x
				- (stickers[0].get_center().x + stickers[1].get_center().x) * 0.5) < 0.1)
	for i in [3, 4]:
		check("order %d: firewood or a single item has none" % i, row.order_ingredients(orders[i]).is_empty()
				and not row.tab_rect(orders[i]).has_area())
	stub.free()


func _fits() -> void:
	var stub := _stub([["lamp"]])
	var row := stub.row
	await wait_frames(2)
	var small := row.cards()[0].get_global_rect()
	check("one card: full size, at the right edge", row.row_scale() == 1.0 and absf(small.end.x
			- (root.get_visible_rect().end.x - row.right_margin)) < 0.1, str(small))
	row.notch = 40.0
	await wait_frames(2)
	check("a notch: clear of it", absf(row.cards()[0].get_global_rect().end.x - (small.end.x - 40.0)) < 0.1)
	row.notch = 0.0
	stub.households.assign(range(5).map(func(_i: int) -> Array: return [_item("lamp"), _item("fishbowl"), _item("lamp")]))
	await wait_frames(2)
	var first := row.card_rect(row.cards()[0])
	check("too many: smaller, all alike", row.row_scale() < 0.9 and row.cards().all(func(card: Control) -> bool:
			return card.get_global_rect().size.is_equal_approx(first.size)), "%.2f" % row.row_scale())
	check("too many: still at the right edge, in the right half", absf(row.card_rect(row.cards()[-1]).end.x - small.end.x) < 0.1
			and row.next_rect().position.x >= root.get_visible_rect().size.x * 0.5 - 0.1, str(row.next_rect()))
	stub.free()


## Whether [param row]'s cards are for [param households], in order, left to right.
func _shows(row: OrderTickets, households: Array) -> bool:
	var cards := row.cards()
	if cards.size() != households.size():
		return false
	var end := -INF
	for i in cards.size():
		var orders := row.orders_on(cards[i])
		var rect := cards[i].get_global_rect()
		if rect.position.x < end or orders.size() != households[i].size():
			return false
		end = rect.position.x
		for j in orders.size():
			var square := orders[j].get_global_rect()
			if square.position.x < end or row.order_picture(orders[j]) != ItemPicture.sticker_for(households[i][j].model):
				return false
			end = square.end.x
	return true


func _item(id: String) -> DeliveryItem:
	return load("res://data/items/%s.tres" % id) as DeliveryItem


## A spawner that says [param households] (item ids) are to come, with a row for it.
func _stub(households: Array) -> Stub:
	var stub := Stub.new()
	stub.auto_start = false
	for household: Array in households:
		stub.households.append(household.map(_item))
	stub.row = OrderTickets.new()
	stub.row.spawner = stub
	root.add_child(stub)
	stub.add_child(stub.row)
	return stub


class Stub:
	extends CustomerSpawner
	var households: Array[Array] = []
	var row: OrderTickets

	func upcoming_households() -> Array[Array]:
		return households
