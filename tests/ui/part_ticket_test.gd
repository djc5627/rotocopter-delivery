extends GameTest
## The gold PartTicket, in the pause menu. On the board it's hidden in play, and shows while
## it's paused with today's part, its order and the order's ingredients, even though Run gives
## the spawner its part later. It's left of the menu's rows and touches none of them, nor the
## title, on three shapes of screen, with an order of three ingredients too. Nor does the
## CopterStrip above it. The camera's keys show only then too, and never on a phone.
##
## In small worlds: it keeps its pictures and gets a tick when the part is won, and is faint
## once they've given up or the day has stopped, with no tick. Nothing on a day with no part.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SHAPES := [Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1404, 648)]
## When the part customer comes out in the small worlds (s after the start).
const PART_TIME := 0.3

## Not preloaded: with that, Godot itself often crashed on quitting, after every check
## had passed (10 runs in 128; now about 1).
var tank: DeliveryItem = load("res://data/items/glowing_tank.tres")
var lamp: DeliveryItem = load("res://data/items/lamp.tres")
var world: Node3D
var spawner: CustomerSpawner
var ticket: PartTicket
var part: CopterPart


func run() -> void:
	part = CopterBook.book().parts[0]
	await _test_board()
	await _test_won()
	await _test_given_up()
	await _test_day_stopped()
	await _test_no_part()
	await _test_three_ingredients()
	world.free()
	RunState.reset()


func _test_board() -> void:
	RunState.reset()
	var level := load_level()
	disable_pests()
	ticket = level.find_children("*", "PartTicket", true, false).front() as PartTicket
	var strip := level.find_children("*", "CopterStrip", true, false).front() as CopterStrip
	var menu := level.get_node(^"PauseMenu") as PauseMenu
	var board_spawner := level.find_children("*", "CustomerSpawner", true, false).front() as CustomerSpawner
	await wait_frames(4)
	var keys := (level.find_children("*", "CameraRig", true, false).front() as CameraRig).label
	check("board: hidden in play, with something to show", not ticket.visible and not strip.visible
			and not keys.is_visible_in_tree() and ticket.is_shown())
	menu.set_paused(true)
	await wait_frames(1)
	check("board: paused, they all show", ticket.visible and strip.visible and keys.is_visible_in_tree())
	check("board: over the menu's dimming", ticket.layer > menu.layer and strip.layer > menu.layer)
	check("board: today's part and its order", ticket.shown_part() == board_spawner.part_offer()
			and ticket.pictures() == _stickers(board_spawner.part_order(), board_spawner.part_offer())
			and not ticket.has_tick(), "%s" % ticket.shown_part())
	_check_place("two ingredients", strip, menu)
	menu.set_paused(false)
	await wait_frames(1)
	check("board: hidden again", not ticket.visible and not strip.visible and not keys.is_visible_in_tree())

	board_spawner._part_order = load("res://data/items/mushroom_pond.tres")
	await wait_frames(2)
	menu.set_paused(true)
	for shape: Vector2i in SHAPES:
		root.size = shape
		await wait_frames(3)
		_check_place("three, %s" % shape, strip, menu)
	check("setup: three ingredients", ticket.pictures().size() == 5, "%d" % ticket.pictures().size())
	menu.set_paused(false)
	var touch := level.find_children("*", "TouchControls", true, false).front() as TouchControls
	touch._phone = true
	touch._refresh()
	menu.set_paused(true)
	await wait_frames(1)
	check("on a phone: no keys, but the ticket", not keys.is_visible_in_tree() and ticket.visible)
	menu.set_paused(false)
	check("board: it can't catch the mouse", ticket.find_children("*", "Control", true, false).all(
			func(each: Control) -> bool: return each.mouse_filter == Control.MOUSE_FILTER_IGNORE))
	level.free()
	RunState.reset()


## Both on screen, the ticket under the strip, and neither touching the menu.
func _check_place(label: String, strip: CopterStrip, menu: PauseMenu) -> void:
	var rect := ticket.ticket_rect()
	var strip_rect := strip.strip_rect()
	var screen := root.get_visible_rect()
	check("%s: both on screen, one above the other" % label, screen.encloses(rect) and screen.encloses(strip_rect)
			and strip_rect.end.y <= rect.position.y and strip_rect.has_area(), "%s, %s" % [strip_rect, rect])
	var rows := menu.find_children("*", "Button", true, false)
	check("%s: setup: the menu has rows" % label, rows.size() >= 3, "%d" % rows.size())
	for row: Button in rows:
		check("%s: left of the %s row" % [label, row.name], rect.end.x < row.get_global_rect().position.x
				and strip_rect.end.x < row.get_global_rect().position.x, "%s, %s, %s" % [strip_rect, rect, row.get_global_rect()])


func _test_won() -> void:
	await _build(part)
	var shown := ticket.pictures()
	check("before the start: it shows", ticket.is_shown() and shown == _stickers(tank, part)
			and shown.size() == 4, "%d pictures" % shown.size())
	spawner.start()
	await until(func() -> bool: return spawner.part_customer() != null, 2.0)
	await wait_frames(2)
	check("no tick while they wait", ticket.is_shown() and not ticket.has_tick())
	_serve(spawner.part_customer())
	await wait_frames(2)
	check("won: a tick", spawner.part_state() == CustomerSpawner.PartState.WON and ticket.has_tick())
	check("won: it stays, with the same pictures", ticket.alpha() == 1.0 and ticket.pictures() == shown)
	spawner.stop()
	await wait_frames(2)
	check("won: still there after the day", ticket.has_tick() and ticket.alpha() == 1.0)


func _test_given_up() -> void:
	await _build(part)
	var shown := ticket.pictures()
	spawner.start()
	await until(func() -> bool: return spawner.part_state() == CustomerSpawner.PartState.WAITING, 2.0)
	await wait_frames(2)
	check("they wait: not faint", ticket.alpha() == 1.0)
	spawner.lose_customer(Home.of_customer(spawner.part_customer()))
	await wait_frames(2)
	check("given up: faint, but still there", ticket.is_shown() and ticket.gone_alpha < 0.5
			and is_equal_approx(ticket.alpha(), ticket.gone_alpha) and ticket.pictures() == shown,
			"%.2f" % ticket.alpha())
	check("given up: no tick", not ticket.has_tick())


func _test_day_stopped() -> void:
	await _build(part)
	spawner.start()
	spawner.stop()
	await wait_frames(2)
	check("the day over before they came: faint, no tick", ticket.is_shown() and not ticket.has_tick()
			and is_equal_approx(ticket.alpha(), ticket.gone_alpha), "%.2f" % ticket.alpha())


func _test_no_part() -> void:
	await _build(null)
	check("no part today: hidden", not ticket.is_shown() and ticket.pictures().is_empty()
			and ticket.shown_part() == null)
	spawner.start()
	await wait_seconds(PART_TIME + 0.3)
	check("no part today: hidden all day", not ticket.is_shown())
	spawner.set_part(part, tank, 60.0)
	await wait_frames(2)
	check("a part set later shows", ticket.is_shown() and ticket.shown_part() == part)


## An order of three ingredients makes it wider, and it's narrow again for one of two.
func _test_three_ingredients() -> void:
	await _build(part)
	await wait_frames(2)
	var pond: DeliveryItem = load("res://data/items/mushroom_pond.tres")
	var narrow := ticket.ticket_rect()
	spawner._part_order = pond
	await wait_frames(2)
	check("three ingredients: all shown, in order", ticket.pictures() == _stickers(pond, part),
			"%d" % ticket.pictures().size())
	check("three ingredients: wider, as tall", ticket.ticket_rect().size.x > narrow.size.x
			and is_equal_approx(ticket.ticket_rect().size.y, narrow.size.y), str(ticket.ticket_rect()))
	spawner._part_order = tank
	await wait_frames(2)
	check("two again: as before", ticket.ticket_rect() == narrow and ticket.pictures() == _stickers(tank, part))


func _stickers(order: DeliveryItem, offer: CopterPart) -> Array[Texture2D]:
	var found: Array[Texture2D] = []
	for each in order.ingredients:
		found.append(ItemPicture.sticker_for(each.model))
	found.append(ItemPicture.sticker_for(order.model))
	found.append(ItemPicture.sticker_for(offer.model))
	return found


func _serve(customer: Character) -> void:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = customer.wanted_item
	customer.serve_by_mailbox(package)


## A fresh world with one home and a spawner, not started, whose only customer is the
## part customer, offering [param offer] for a Glowing Tank.
func _build(offer: CopterPart) -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	world.add_child((load(HOME_SCENE) as PackedScene).instantiate())
	ticket = PartTicket.new()
	world.add_child(ticket)
	await wait_frames(2)
	check("no spawner: hidden", not ticket.is_shown())
	spawner = CustomerSpawner.new()
	spawner.auto_start = false
	spawner.spawn_seed = 5
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([0])
	spawner.items = [lamp] as Array[DeliveryItem]
	world.add_child(spawner)
	spawner.set_part(offer, tank if offer else null, PART_TIME)
	await wait_frames(3)
