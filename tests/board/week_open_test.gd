extends GameTest
## Only what the week has is open on the board. A new week's Monday, started by the
## board's own Run, has the lamp and the spore jar bin shut under a lid, and two recipes
## on the board; a shut bin takes nothing and an item for it stays where it lies. The place
## picked that evening opens its bin the next morning, not before. The spore patches have
## no lid. With no run going every bin is open. Two logs from the wood bin seal into
## firewood, which shows in its customer's bubble and ticket and pays its bonus (sealed
## and delivered by the test, not by an elf).

const POST_OFFICE := "res://entities/post_office/post_office.tscn"
const PACKAGE := "res://entities/package/package.tscn"
const PLACE_BINS := ["LampBin", "SporeJarBin"]

var level: Node
var office: Node3D


func run() -> void:
	RunState.reset()
	# The place the cards pick, not the tests' own.
	RunState.forced_place = &""
	await _load()
	check("setup: the board started the run", RunState.running and RunState.day_index == 0)
	check("Monday: both places' bins are shut", _shut() == PLACE_BINS, str(_shut()))
	check("Monday: their lids are on, and no others", _lids() == PLACE_BINS, str(_lids()))
	check("Monday: a shut bin's sign has no number", not _bin("LampBin")._sign.number().visible
			and _bin("FishbowlBin")._sign.number().visible)
	check("Monday: two recipes on the board", _recipe_rows() == 2, "%d" % _recipe_rows())
	await _test_shut_takes_nothing()
	await _test_firewood()

	# Monday evening.
	var today := _run().todays_favourite()
	(level.get_node(^"Day") as Day).end_day(true)
	CardDeck.auto_pick()
	await wait_frames(3)
	check("Monday evening: a place is picked", RunState.place() == &"beetle_rocks", RunState.place())
	check("and its bin is still shut", _shut() == PLACE_BINS, str(_shut()))
	check("and today's favourite is still today's", today != null and _run().todays_favourite() == today)
	var tomorrow := _run().tomorrows_favourite()
	check("tomorrow's is the place's", tomorrow != null and tomorrow.id == &"spore_jar")
	level.free()
	RunState.advance()
	await _load()
	check("Tuesday: only the other place's bin is shut", _shut() == ["LampBin"] and _lids() == ["LampBin"],
			"%s, %s" % [_shut(), _lids()])
	check("Tuesday: the favourite is the one the evening said", _run().todays_favourite() == tomorrow)
	var patches := level.find_children("SporePatch*", "ItemBin", true, false)
	check("Tuesday: the spore patches have no lid", patches.size() == 2 and patches.all(func(patch: ItemBin) -> bool:
			return not patch.shut and patch.can_take()))
	check("Tuesday: three recipes on the board", _recipe_rows() == 3, "%d" % _recipe_rows())
	open_every_bin()
	_bin("LampBin").deposit()
	check("open_every_bin: the lamp bin takes one, and the lid's off", _bin("LampBin").stock() == 1
			and _shut().is_empty() and _lids().is_empty())
	level.free()

	RunState.reset()
	level = make_world()
	office = add_scene(POST_OFFICE, Vector3.ZERO, level) as Node3D
	await wait_frames(3)
	get_nodes_in_group(&"item_bins").map(func(bin: ItemBin) -> void: bin.shut_for_day())
	check("no run going: every bin is open", _shut().is_empty(), str(_shut()))
	check("no run going: every recipe is on the board", _recipe_rows() == RecipeBook.book().recipes.size(),
			"%d" % _recipe_rows())
	await _test_full_recipe_board()


## Four recipes, one of three ingredients: every sticker is on the planks, and the board
## is no taller than most_rows.
func _test_full_recipe_board() -> void:
	var recipes := RecipeBook.book().recipes
	var before := recipes.duplicate()
	recipes.clear()
	for id: String in ["firewood", "fish_stump", "mushroom_log", "mushroom_pond"]:
		recipes.append(load("res://data/items/%s.tres" % id))
	var board := add_scene("res://entities/post_office/recipe_board.tscn", Vector3(20.0, 0.0, 0.0)) as RecipeBoard
	await wait_frames(3)
	check("four recipes: a row each", board.rows().size() == 4, "%d" % board.rows().size())
	check("four recipes: three ingredients in the last", board.rows()[-1].size() == 4)
	var tall := board.row_height * board.most_rows
	var out: Array[String] = []
	for row in board.rows():
		for i in row.size():
			var sticker: MeshInstance3D = row[i]
			var half := (sticker.mesh as QuadMesh).size.x * 0.5
			var spill := board.row_height * 0.1
			if absf(sticker.position.x) + half > board.board_width * 0.5 + spill \
					or sticker.position.y - half < -spill or sticker.position.y + half > tall + spill:
				out.append("%s (%.2f)" % [sticker.position, half])
	check("four recipes: every sticker is on the board", out.is_empty(), str(out))
	recipes.assign(before)


## A loose lamp and a loose fishbowl in the post office: only the fishbowl goes in its bin.
func _test_shut_takes_nothing() -> void:
	var bin := _bin("LampBin")
	bin.deposit(2)
	check("a shut bin takes nothing", bin.stock() == 0 and bin.take() == null, "%d" % bin.stock())
	var lamp := _drop("lamp", Vector3(-1.0, 0.2, 1.3))
	var bowl := _drop("fishbowl", Vector3(0.0, 0.2, 1.3))
	await until(func() -> bool: return not is_instance_valid(bowl), 2.0)
	await wait_frames(5)
	check("setup: the fishbowl went in its bin", _bin("FishbowlBin").stock() == 1)
	check("the lamp stays where it lies", is_instance_valid(lamp) and not lamp.is_queued_for_deletion()
			and bin.stock() == 0)
	if is_instance_valid(lamp):
		lamp.free()


## A customer wants firewood, and gets it from a box the test fills and seals itself.
func _test_firewood() -> void:
	var firewood := load("res://data/items/firewood.tres") as DeliveryItem
	var spawner := level.find_children("*", "CustomerSpawner", true, false)[0] as CustomerSpawner
	var deliveries := level.find_children("*", "Deliveries", true, false)[0] as Deliveries
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([1])
	spawner._upcoming.fill(firewood)
	(level.get_node(^"Day") as Day).start_now()
	await until(func() -> bool: return not spawner.waiting_customers().is_empty(), 5.0)
	var customer := spawner.waiting_customers()[0]
	var icons := level.get_node(^"CustomerIcons") as CustomerIcons
	await until(func() -> bool: return icons.bubble_for(customer) != null, 3.0)
	check("a customer wants firewood, in their bubble", customer.wanted_item == firewood
			and icons.bubble_for(customer) != null
			and icons.bubble_for(customer).texture == ItemPicture.sticker_for(firewood.model))
	var tickets := level.get_node(^"OrderTickets") as OrderTickets
	var wood := ItemPicture.sticker_for((load("res://data/items/log.tres") as DeliveryItem).model)
	check("and on their ticket, with two logs", tickets.tickets().any(func(ticket: Control) -> bool:
			return tickets.ticket_ingredients(ticket) == ([wood, wood] as Array[Texture2D])))
	var bin := _bin("WoodBin")
	check("setup: the wood bin is open, with two logs", bin.stock() >= 2)
	var box := make_open_box(null, 0, Vector3(0, 0, 1.5), level)
	for i in 2:
		check("with %d logs there's nothing to seal" % i, not box.can_seal())
		var piece := bin.take()
		box.take_in(piece.item)
		piece.free()
	check("two logs seal into firewood", box.seal() and box.item == firewood)
	var before := deliveries.score
	box.global_position = customer.global_position + Vector3(0, 0.3, 0)
	deliveries._leave_with(box, customer, box.global_position)
	check("which pays its bonus on top", deliveries.score - before
			== int(deliveries.points.lawn) + firewood.pay_bonus, "$%d" % (deliveries.score - before))


func _load() -> void:
	level = load_level()
	await wait_frames(3)
	disable_pests()
	(level.get_node(^"ThiefSpawner") as ThiefSpawner).set_physics_process(false)
	office = get_first_node_in_group(&"post_office") as Node3D


func _run() -> Run:
	return level.get_node(^"Run") as Run


func _bin(bin_name: String) -> ItemBin:
	return office.get_node(bin_name) as ItemBin


func _drop(id: String, at: Vector3) -> Package:
	var item := load("res://data/items/%s.tres" % id) as DeliveryItem
	var package := ItemBin.make_item(item, load(PACKAGE), 0.0)
	package.position = office.position + at
	level.add_child(package)
	package.release()
	return package


## The post office's shut bins, left to right.
func _shut() -> Array:
	return _bins_where(func(bin: ItemBin) -> bool: return bin.shut)


func _lids() -> Array:
	return _bins_where(func(bin: ItemBin) -> bool:
		return bin._holder.get_children().any(func(part: Node) -> bool:
			return part.name == &"Lid" and not part.is_queued_for_deletion()))


func _bins_where(test: Callable) -> Array:
	var found := []
	for bin_name: String in ["LampBin", "SporeJarBin", "FishbowlBin", "WoodBin"]:
		if test.call(_bin(bin_name)):
			found.append(bin_name)
	return found


func _recipe_rows() -> int:
	return (office.get_node(^"RecipeBoard") as RecipeBoard).rows().size()
