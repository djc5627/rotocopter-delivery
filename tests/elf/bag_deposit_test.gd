extends GameTest
## Depositing the bag (ElfBag): on the greybox board (pests, the day's clock
## and the thief off), with the lamp and spore jar bins made stored (from
## bottomless_bins()) and the fishbowl bin left bottomless. Standing just
## outside the post office room deposits nothing; walking in puts the bagged
## lamp and spore jar into their bins (each up by 1), empties the bag, and pops
## a "+1" FloatingText per item type in its colour. A bagged fishbowl, with no
## stored bin of its own, stays in the bag inside the room.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
## Frames to stand still before reading the bins and the bag.
const SETTLE := 5

var level: Node
var elf: Elf
var bag: ElfBag
var zone: SafeZone
var lamp: DeliveryItem
var spore_jar: DeliveryItem
var fishbowl: DeliveryItem
var lamp_bin: ItemBin
var spore_bin: ItemBin
var fishbowl_bin: ItemBin


func run() -> void:
	RunState.reset()
	level = load_level(LEVEL)
	await wait_frames(3)
	disable_pests()
	for node in level.find_children("*", "Day", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node in level.find_children("*", "ThiefSpawner", true, false):
		(node as ThiefSpawner).enabled = false
	lamp = load(LAMP) as DeliveryItem
	spore_jar = load(SPORE_JAR) as DeliveryItem
	fishbowl = load(FISHBOWL) as DeliveryItem

	var office := get_first_node_in_group(&"post_office")
	zone = office.get_node_or_null(^"SafeZone") as SafeZone if office else null
	check("the board has a post office with a SafeZone", zone != null)
	if zone == null:
		return
	bottomless_bins()
	for node: Node in office.find_children("*", "ItemBin", true, false):
		var bin := node as ItemBin
		if bin.item == lamp:
			lamp_bin = bin
		elif bin.item == spore_jar:
			spore_bin = bin
		elif bin.item == fishbowl:
			fishbowl_bin = bin
	check("the post office has lamp, spore jar and fishbowl bins",
			lamp_bin != null and spore_bin != null and fishbowl_bin != null)
	if lamp_bin == null or spore_bin == null or fishbowl_bin == null:
		return
	lamp_bin.stored = true
	spore_bin.stored = true

	var elves: Array[Elf] = []
	for node in get_nodes_in_group(&"players"):
		if node is Elf:
			elves.append(node)
	elves.sort_custom(func(a: Elf, b: Elf) -> bool: return a.player_index < b.player_index)
	check("the board has an elf", not elves.is_empty(), "found %d" % elves.size())
	if elves.is_empty():
		return
	elf = elves[0]
	bag = elf.bag()
	# The other elves wait inside, at the far side of the room, bags empty.
	for i in range(1, elves.size()):
		elves[i].global_position = _room_point(Vector2(3.0, -0.5 + i * 0.8))
		elves[i].bag().clear()

	await _outside_deposits_nothing()
	await _walk_in()
	await _no_stored_bin_stays()


## Just outside the room's front edge, a bagged lamp and spore jar stay put.
func _outside_deposits_nothing() -> void:
	var outside := _room_point(Vector2(-3.0, zone.size.y * 0.5 + 0.4))
	elf.global_position = outside
	bag.clear()
	await wait_frames(2)
	bag.add(lamp)
	bag.add(spore_jar)
	await wait_frames(SETTLE)
	check("setup: the elf stands just outside the room", not zone.contains(elf.global_position),
			"at %s" % elf.global_position)
	check("setup: the lamp and spore bins start at 0", lamp_bin.stock() == 0 and spore_bin.stock() == 0,
			"lamp %d, spore %d" % [lamp_bin.stock(), spore_bin.stock()])
	check("just outside the room, nothing is deposited", bag.items().size() == 2
			and lamp_bin.stock() == 0 and spore_bin.stock() == 0,
			"bag %d, lamp %d, spore %d" % [bag.items().size(), lamp_bin.stock(), spore_bin.stock()])
	check("and no popup shows", _popups().is_empty(), "%d popups" % _popups().size())


## Inside the room: each bin goes up by 1, the bag empties, and a "+1" in each
## item's colour pops over the elf.
func _walk_in() -> void:
	elf.global_position = _room_point(Vector2(-3.0, 0.0))
	await wait_frames(SETTLE)
	check("setup: the elf stands inside the room", zone.contains(elf.global_position),
			"at %s" % elf.global_position)
	check("the lamp bin goes up by 1", lamp_bin.stock() == 1, "stock %d" % lamp_bin.stock())
	check("the spore bin goes up by 1", spore_bin.stock() == 1, "stock %d" % spore_bin.stock())
	check("the bag is empty", bag.items().is_empty(), "bag %s" % [bag.items()])
	var popups := _popups()
	var colors: Array[Color] = []
	var texts: Array[String] = []
	for label in popups:
		texts.append(label.text)
		colors.append(Color(label.modulate, 1.0))
	check("a FloatingText per item type deposited", popups.size() == 2, "texts %s" % [texts])
	check("each reads +1", texts == (["+1", "+1"] as Array[String]), "texts %s" % [texts])
	check("in each item's colour", colors.has(Color(lamp.color, 1.0))
			and colors.has(Color(spore_jar.color, 1.0)), "colours %s" % [colors])
	if popups.size() == 2:
		var gap := absf(popups[0].global_position.y - popups[1].global_position.y)
		check("several popups are stacked deposit_text_spacing apart",
				absf(gap - bag.deposit_text_spacing) < 0.05, "gap %.2f" % gap)


## Inside the room, a bagged fishbowl (its bin bottomless, not stored) stays
## in the bag.
func _no_stored_bin_stays() -> void:
	check("setup: the fishbowl bin is bottomless", not fishbowl_bin.stored and fishbowl_bin.stock() < 0,
			"stored %s, stock %d" % [fishbowl_bin.stored, fishbowl_bin.stock()])
	bag.add(fishbowl)
	await wait_frames(SETTLE)
	check("setup: the elf is still inside the room", zone.contains(elf.global_position),
			"at %s" % elf.global_position)
	check("a fishbowl with no stored bin stays in the bag", bag.items().size() == 1
			and bag.items()[0] == fishbowl, "bag %s" % [bag.items()])
	check("and the other bins are unchanged", lamp_bin.stock() == 1 and spore_bin.stock() == 1,
			"lamp %d, spore %d" % [lamp_bin.stock(), spore_bin.stock()])


## A point on the ground at [param local] (x, z) from the zone's rect centre,
## in world space.
func _room_point(local: Vector2) -> Vector3:
	return flat(zone.to_global(Vector3(zone.center.x + local.x, 0.0, zone.center.y + local.y)))


## The "+N" deposit popups (FloatingText labels) over the elf.
func _popups() -> Array[Label3D]:
	var found: Array[Label3D] = []
	for child in elf.get_children():
		var label := child as Label3D
		if label and label.top_level and label.text.begins_with("+"):
			found.append(label)
	return found
