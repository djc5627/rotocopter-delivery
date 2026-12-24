extends GameTest
## The gold PartTicket. On the board it's there from the countdown with today's part,
## its order and the order's ingredients, even though Run gives the spawner its part
## later, and overlaps nothing of the HUD, the order tickets or the phone's buttons on
## three shapes of screen. Nor does the CopterStrip above it. In small worlds: it pops as the part customer comes out,
## keeps its pictures and gets a tick when the part is won, and fades but stays once
## they've given up or the day has stopped, with no tick. Nothing on a day with no
## part.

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
	await _test_seen_late()
	await _test_three_ingredients()
	world.free()
	RunState.reset()


func _test_board() -> void:
	RunState.reset()
	var level := load_level()
	var tickets := level.find_children("*", "PartTicket", true, false)
	if tickets.is_empty():
		ticket = PartTicket.new()
		level.add_child(ticket)
	else:
		ticket = tickets.front() as PartTicket
	await wait_frames(4)
	var day := level.find_children("*", "Day", true, false).front() as Day
	var board_spawner := level.find_children("*", "CustomerSpawner", true, false).front() as CustomerSpawner
	check("setup: the countdown is on", day.state == Day.State.COUNTDOWN)
	check("board: it shows in the countdown", ticket.is_shown() and ticket.alpha() == 1.0
			and not ticket.has_tick())
	check("board: today's part and its order", ticket.shown_part() == board_spawner.part_offer()
			and ticket.pictures() == _stickers(board_spawner.part_order(), board_spawner.part_offer()),
			"%s" % ticket.shown_part())

	var strip := level.find_children("*", "CopterStrip", true, false).front() as CopterStrip
	var hud := level.find_children("*", "Hud", true, false).front() as Hud
	var row := level.find_children("*", "OrderTickets", true, false).front() as OrderTickets
	var touch := level.find_children("*", "TouchControls", true, false).front() as TouchControls
	# The longest texts and a full row of tickets, each with its tab.
	RunState.day_index = 2
	hud.deliveries.score = 9999
	hud.deliveries.score_changed.emit(9999)
	board_spawner.wave_times = PackedFloat32Array([60.0])
	board_spawner.wave_sizes = PackedInt32Array([row.max_tickets])
	board_spawner.upcoming_orders()
	board_spawner._upcoming.fill(tank)
	await wait_frames(3)
	check("setup: a full row and long texts", row.next_tickets().size() == row.max_tickets
			and hud.score_text() == "$9999" and hud.day_text().begins_with("Wednesday"),
			"%d, %s, %s" % [row.next_tickets().size(), hud.score_text(), hud.day_text()])
	for shape: Vector2i in SHAPES:
		root.size = shape
		await wait_frames(3)
		var rect := ticket.ticket_rect()
		var screen := root.get_visible_rect()
		check("%s: on screen, on the left" % shape, screen.encloses(rect)
				and rect.end.x < screen.size.x * 0.25, "%s in %s" % [rect, screen])
		check("%s: big enough for a TV" % shape, rect.size.y >= 60.0, "%.0f px" % rect.size.y)
		var strip_rect := strip.strip_rect()
		check("%s: the copter strip is on screen, above it" % shape, screen.encloses(strip_rect)
				and strip_rect.end.y <= rect.position.y, "%s, ticket %s" % [strip_rect, rect])
		var others := {
			"the money": hud.score_label_rect(), "the day's name": hud.day_label_rect(),
			"the clock bar": hud.bar_rect().grow(hud.bar_outline), "the time": hud.time_rect(),
			"the customers left": hud.customers_rect(),
			"the joystick": _around(touch.joystick_center() if touch._right_edge > 0.0 else
					Vector2(touch.side_margin + touch.joystick_radius, touch._rest_y()), touch.joystick_radius),
		}
		for i in row.next_tickets().size():
			others["order ticket %d" % i] = row.ticket_rect(row.next_tickets()[i])
		for id: StringName in [TouchControls.SKIP, TouchControls.PAUSE, TouchControls.NEXT_MAP, TouchControls.PREVIOUS_MAP]:
			others["the %s button" % id] = _around(touch.button_center(id), touch.skip_radius)
		for each: Label in get_nodes_in_group(&"key_hints"):
			others["the key hints"] = each.get_global_rect()
		for label: String in others:
			var other: Rect2 = others[label]
			check("%s: clear of %s" % [shape, label], other.has_area() and not rect.intersects(other),
					"%s, it's at %s" % [rect, other])
			check("%s: the copter strip is clear of %s" % [shape, label], not strip_rect.intersects(other),
					"%s, it's at %s" % [strip_rect, other])
	check("board: it can't catch the mouse", ticket.find_children("*", "Control", true, false).all(
			func(each: Control) -> bool: return each.mouse_filter == Control.MOUSE_FILTER_IGNORE))
	level.free()
	RunState.reset()


func _test_won() -> void:
	await _build(part)
	var shown := ticket.pictures()
	check("before the start: it shows", ticket.is_shown() and shown == _stickers(tank, part)
			and shown.size() == 4, "%d pictures" % shown.size())
	spawner.start()
	await wait_seconds(PART_TIME * 0.5)
	check("no pop before they come out", ticket.pop() == 1.0, "%.2f" % ticket.pop())
	var biggest := await _biggest_pop()
	check("it pops as they come out", spawner.part_customer() != null and biggest > 1.05
			and biggest <= ticket.pop_scale + 0.05 and ticket.pop() == 1.0, "up to %.2f, then %.2f" % [biggest, ticket.pop()])
	check("no tick while they wait", ticket.is_shown() and not ticket.has_tick())
	_serve(spawner.part_customer())
	biggest = await _biggest_pop()
	check("won: a tick", spawner.part_state() == CustomerSpawner.PartState.WON and ticket.has_tick())
	check("won: it pops again", biggest > 1.05, "up to %.2f" % biggest)
	check("won: it stays, with the same pictures", ticket.alpha() == 1.0 and ticket.pictures() == shown)
	spawner.stop()
	await wait_seconds(ticket.fade_time + 0.2)
	check("won: still there after the day", ticket.has_tick() and ticket.alpha() == 1.0)


func _test_given_up() -> void:
	await _build(part)
	var shown := ticket.pictures()
	spawner.start()
	await until(func() -> bool: return spawner.part_state() == CustomerSpawner.PartState.WAITING, 2.0)
	await wait_frames(2)
	check("they wait: not faded", ticket.alpha() == 1.0)
	spawner.lose_customer(Home.of_customer(spawner.part_customer()))
	await wait_seconds(ticket.fade_time * 0.5)
	check("given up: it's fading", ticket.alpha() < 0.95 and ticket.alpha() > ticket.gone_alpha,
			"%.2f" % ticket.alpha())
	await wait_seconds(ticket.fade_time * 0.5 + 0.1)
	check("given up: then faint, but still there", ticket.is_shown() and ticket.gone_alpha < 0.5
			and is_equal_approx(ticket.alpha(), ticket.gone_alpha) and ticket.pictures() == shown,
			"%.2f" % ticket.alpha())
	check("given up: no tick", not ticket.has_tick())


func _test_day_stopped() -> void:
	await _build(part)
	spawner.start()
	spawner.stop()
	await wait_seconds(ticket.fade_time + 0.1)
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


## A ticket that comes after the customer has nothing to pop about.
func _test_seen_late() -> void:
	await _build(part)
	ticket.free()
	spawner.start()
	await until(func() -> bool: return spawner.part_customer() != null, 2.0)
	ticket = PartTicket.new()
	ticket.spawner = spawner
	world.add_child(ticket)
	var biggest := await _biggest_pop()
	check("first seen with them out: shown, no pop", ticket.is_shown() and biggest == 1.0, "%.2f" % biggest)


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


## The biggest the ticket gets over the next while.
func _biggest_pop() -> float:
	var biggest := 0.0
	for i in ceili((PART_TIME + ticket.pop_time + 0.2) * FPS):
		await wait_frames(1)
		biggest = maxf(biggest, ticket.pop())
	return biggest


func _stickers(order: DeliveryItem, offer: CopterPart) -> Array[Texture2D]:
	var found: Array[Texture2D] = []
	for each in order.ingredients:
		found.append(ItemPicture.sticker_for(each.model))
	found.append(ItemPicture.sticker_for(order.model))
	found.append(ItemPicture.sticker_for(offer.model))
	return found


func _around(middle: Vector2, radius: float) -> Rect2:
	return Rect2(middle, Vector2.ZERO).grow(radius)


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
