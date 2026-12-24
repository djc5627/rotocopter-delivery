extends GameTest
## Where OrderTickets sits on the real board: with every slot filled, each
## ticket (a recipe's, with its tab and its NEXT label) is on screen, clear of the HUD's clock bar and
## of the phone controls' debug buttons, on a 16:9, a 4:3 and a phone-shaped
## screen. Nothing of the orders is left standing on the post office.

const SHAPES := [Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1404, 648)]


func run() -> void:
	var level := load_level()
	await wait_frames(3)
	var row := level.find_children("*", "OrderTickets", true, false).front() as OrderTickets
	var hud := level.find_children("*", "Hud", true, false).front() as Hud
	var touch := level.find_children("*", "TouchControls", true, false).front() as TouchControls
	check("the board has order tickets", row != null)
	if row == null:
		return
	# Fill every slot with orders ahead.
	var spawner := level.find_children("*", "CustomerSpawner", true, false).front() as CustomerSpawner
	spawner.wave_times = PackedFloat32Array([60.0])
	spawner.wave_sizes = PackedInt32Array([row.max_tickets])
	# The orders ahead are already drawn.
	spawner._upcoming.fill(load("res://data/items/glowing_tank.tres"))
	var filled := await until(func() -> bool: return row.next_tickets().size() == row.max_tickets, 3.0)
	check("every slot is filled", filled, "%d next" % row.next_tickets().size())
	spawner._upcoming.fill(load("res://data/items/glowing_tank.tres"))
	await wait_frames(3)
	check("with a recipe each", row.next_tickets().all(func(ticket: Control) -> bool:
			return row.ticket_ingredients(ticket).size() == 2))
	var buttons: Array[StringName] = [TouchControls.SKIP, TouchControls.NEXT_MAP, TouchControls.PREVIOUS_MAP]
	for shape: Vector2i in SHAPES:
		root.size = shape
		await wait_frames(3)
		var screen := root.get_visible_rect()
		var bar := hud.bar_rect().grow(hud.bar_outline)
		var last_end := -INF
		for ticket in row.next_tickets():
			var rect := row.ticket_rect(ticket)
			check("%s: ticket on screen" % shape, screen.encloses(rect), "%s in %s" % [rect, screen])
			check("%s: ticket clear of the clock bar" % shape, not rect.intersects(bar), "%s, bar %s" % [rect, bar])
			check("%s: tickets don't overlap" % shape, rect.position.x >= last_end, "%s after %.1f" % [rect, last_end])
			last_end = rect.end.x
			for id in buttons:
				var spot := touch.button_center(id)
				check("%s: ticket above the %s button" % [shape, id],
						rect.end.y <= spot.y - touch.skip_radius, "%s, button %s" % [rect, spot])
